package com.disastermesh.c.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.IBinder
import com.disastermesh.c.channel.ChannelKeyDerivation
import com.disastermesh.c.channel.ChannelMessageCodec
import com.disastermesh.c.crypto.CryptoPrimitives
import com.disastermesh.c.crypto.PeerSessionManager
import com.disastermesh.c.mesh.MeshRouter
import com.disastermesh.c.mesh.MessageStore
import com.disastermesh.c.protocol.MessageEnvelope
import com.disastermesh.c.protocol.MessageType
import com.disastermesh.c.receipts.DeliveryReceiptTracker
import com.disastermesh.c.sos.SosBeacon
import com.disastermesh.c.transport.ble.BleTransport
import java.io.File
import java.security.SecureRandom

/**
 * Wires the BLE transport, mesh router, message store, SOS beacon and
 * delivery receipts together (BLE-only per this app's Global Constraints —
 * no Wi-Fi Direct/Aware, no LoRa bridge), and persists the message store to
 * disk on every mutation.
 *
 * Encryption wired in from the start (same approach as OffGrid Pulse's
 * post-review fix and OffGrid Reach's Task 12): PeerSessionManager drives a
 * Noise_XX handshake per direct neighbor and encrypts DATA after that;
 * ChannelMessageCodec encrypts channel broadcasts with the channel's key.
 *
 * NOT RUNNABLE OR INSTRUMENTED-TESTABLE in this environment (no Android
 * emulator/device) — see the SDD ledger for Task 12.
 */
class MeshForegroundService : Service() {

    companion object {
        private const val NOTIFICATION_CHANNEL_ID = "offgridwave_mesh"
        private const val NOTIFICATION_ID = 1
        private const val PENDING_STORE_FILENAME = "pending_messages.bin"
        private const val RELAY_HOP_CAP = 7
    }

    private lateinit var identity: com.disastermesh.c.crypto.X25519KeyPair
    private lateinit var router: MeshRouter
    private lateinit var store: MessageStore
    private lateinit var receiptTracker: DeliveryReceiptTracker
    private lateinit var sosBeacon: SosBeacon
    private lateinit var sessionManager: PeerSessionManager
    private lateinit var bleTransport: BleTransport

    private val joinedChannelKeys = mutableMapOf<String, ByteArray>()

    var onDecryptedMessage: (senderId: ByteArray, plaintext: ByteArray) -> Unit = { _, _ -> }
    var onSosReceived: (senderId: ByteArray, payload: ByteArray) -> Unit = { _, _ -> }

    /** The id of the last DATA envelope sent, so a caller can poll [deliveryStatus] on it. */
    var lastSentDataEnvelopeId: ByteArray? = null
        private set

    /** This node's own Noise identity public key, to be shared with peers so they can
     * address a [sendDirectMessage] call's `recipientStaticKey` back to it. */
    val localPublicKey: ByteArray get() = identity.publicKey

    override fun onCreate() {
        super.onCreate()
        identity = CryptoPrimitives.generateX25519KeyPair()
        sessionManager = PeerSessionManager(identity)
        store = MessageStore()
        loadPersistedStore()
        receiptTracker = DeliveryReceiptTracker(store)
        router = MeshRouter(
            localSenderId = identity.publicKey,
            onDeliverLocally = { envelope -> handleDelivered(envelope) },
            onRelay = { envelope -> bleTransport.send(peerIdHex(envelope.senderId), envelope) },
        )
        sosBeacon = SosBeacon(router, clock = { System.currentTimeMillis() })

        bleTransport = BleTransport(this).also { it.onEnvelopeReceived = { env -> handleReceivedEnvelope(env, it) } }
        bleTransport.start()

        startForeground(NOTIFICATION_ID, buildNotification())
    }

    override fun onDestroy() {
        bleTransport.stop()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /** [peerId] is the transport-level connection to write to (whatever the BLE transport
     * reported via peer discovery). [recipientStaticKey] is the recipient's Noise identity
     * key. The Noise session is keyed by that identity (`peerIdHex(recipientStaticKey)`), not
     * by [peerId], because that's the only key a reply can be classified under on the way back
     * in — [handleReceivedEnvelope] always keys by `peerIdHex(envelope.senderId)`, and
     * `envelope.senderId` on a reply is the sender's own static key. */
    fun sendDirectMessage(peerId: String, recipientStaticKey: ByteArray, plaintext: ByteArray) {
        val sessionKey = peerIdHex(recipientStaticKey)
        if (!sessionManager.isEstablished(sessionKey)) {
            val handshakeMsg = sessionManager.initiateHandshake(sessionKey)
            bleTransport.send(peerId, MessageEnvelope(randomId(), MessageType.HANDSHAKE, 0, identity.publicKey, handshakeMsg))
            return // caller retries the send once the handshake completes.
        }
        val ciphertext = sessionManager.encryptData(sessionKey, plaintext) ?: return
        val envelope = MessageEnvelope(randomId(), MessageType.DATA, RELAY_HOP_CAP, identity.publicKey, ciphertext, recipientStaticKey)
        lastSentDataEnvelopeId = envelope.id
        receiptTracker.onSent(envelope.id)
        router.send(envelope)
    }

    fun sendChannelMessage(channelName: String, plaintext: ByteArray) {
        val key = joinedChannelKeys.getOrPut(channelName) { ChannelKeyDerivation.deriveKey(channelName) }
        router.send(MessageEnvelope(randomId(), MessageType.CHANNEL, RELAY_HOP_CAP, identity.publicKey, ChannelMessageCodec.encrypt(key, plaintext)))
    }

    fun joinChannel(channelName: String) {
        joinedChannelKeys[channelName] = ChannelKeyDerivation.deriveKey(channelName)
    }

    /** Starts the SOS beacon's capped-exponential-backoff rebroadcast. The hosting app is
     * responsible for calling [onSosTick] periodically (e.g. from a repeating Handler/Timer)
     * so the beacon can rebroadcast or stop. */
    fun sendSos(location: Pair<Double, Double>?) {
        sosBeacon.start(location)
    }

    fun onSosTick() {
        sosBeacon.onTick()
    }

    fun acknowledgeSos() {
        sosBeacon.acknowledge()
    }

    fun deliveryStatus(envelopeId: ByteArray) = receiptTracker.statusOf(envelopeId)

    private fun handleReceivedEnvelope(envelope: MessageEnvelope, transport: com.disastermesh.c.transport.Transport) {
        if (envelope.type == MessageType.HANDSHAKE) {
            val peerId = peerIdHex(envelope.senderId)
            val reply = sessionManager.onHandshakeMessage(peerId, envelope.payload)
            if (reply != null) {
                transport.send(peerId, MessageEnvelope(randomId(), MessageType.HANDSHAKE, 0, identity.publicKey, reply))
            }
            return
        }
        router.handleIncoming(envelope)
    }

    private fun handleDelivered(envelope: MessageEnvelope) {
        when (envelope.type) {
            MessageType.DATA -> sessionManager.decryptData(peerIdHex(envelope.senderId), envelope.payload)?.let {
                onDecryptedMessage(envelope.senderId, it)
                sendAck(envelope)
            }
            MessageType.CHANNEL -> joinedChannelKeys.values.firstNotNullOfOrNull { key -> ChannelMessageCodec.decrypt(key, envelope.payload) }
                ?.let { onDecryptedMessage(envelope.senderId, it) }
            MessageType.ACK -> receiptTracker.onAckReceived(envelope.payload)
            MessageType.SOS -> onSosReceived(envelope.senderId, envelope.payload)
            MessageType.HANDSHAKE -> {}
        }
        store.hold(envelope)
        persistStore()
    }

    /** Sends a receipt back to the DATA envelope's sender, carrying the original envelope's id
     * as the ack's payload, so the sender's [DeliveryReceiptTracker] can mark it delivered.
     * Routed through the mesh ([router].send, addressed via recipientId) rather than a direct
     * transport write, since the original sender may be more than one hop away. */
    private fun sendAck(dataEnvelope: MessageEnvelope) {
        val ack = MessageEnvelope(randomId(), MessageType.ACK, RELAY_HOP_CAP, identity.publicKey, dataEnvelope.id, dataEnvelope.senderId)
        router.send(ack)
    }

    private fun persistStore() {
        val pending = store.pendingFor(ByteArray(32))
        File(filesDir, PENDING_STORE_FILENAME).writeBytes(com.disastermesh.c.mesh.PendingStoreSerializer.serialize(pending))
    }

    private fun loadPersistedStore() {
        val file = File(filesDir, PENDING_STORE_FILENAME)
        if (!file.exists()) return
        com.disastermesh.c.mesh.PendingStoreSerializer.deserialize(file.readBytes()).forEach { store.hold(it) }
    }

    private fun peerIdHex(id: ByteArray): String = id.joinToString("") { "%02x".format(it) }

    private fun randomId(): ByteArray = ByteArray(16).also { SecureRandom().nextBytes(it) }

    private fun buildNotification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(NOTIFICATION_CHANNEL_ID, "Mesh relay active", NotificationManager.IMPORTANCE_LOW),
        )
        return Notification.Builder(this, NOTIFICATION_CHANNEL_ID)
            .setContentTitle("OffGrid Wave")
            .setContentText("Relaying nearby mesh messages")
            .build()
    }
}
