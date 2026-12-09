import Foundation

private let relayHopCap = 7
private let pendingStoreFilename = "pending_messages.bin"

/// Wires the BLE transport, mesh router, message store, SOS beacon and
/// delivery receipts together (BLE-only per this app's Global Constraints),
/// and persists the message store to disk on every mutation. Mirrors
/// Android's `MeshForegroundService`: encryption wired in from the start,
/// `PeerSessionManager` drives a Noise_XX handshake per direct neighbor and
/// encrypts DATA after that; `ChannelMessageCodec` encrypts channel
/// broadcasts with the channel's key.
///
/// NOT INSTRUMENTED-TESTABLE in this environment: it drives `BleTransport`,
/// which needs a real radio (see that file's own note). Background
/// restoration (`CBCentralManager`'s state-preservation APIs) needs a real
/// device running in the background, which this environment cannot provide.
public final class MeshBackgroundController {
    private let identity: X25519KeyPair
    private let router: MeshRouter
    private let store: MessageStore
    private let receiptTracker: DeliveryReceiptTracker
    private let sosBeacon: SosBeacon
    private let sessionManager: PeerSessionManager
    private let bleTransport: Transport
    private let pendingStoreURL: URL

    private var joinedChannelKeys: [String: Data] = [:]

    public var onDecryptedMessage: (Data, Data) -> Void = { _, _ in }
    public var onSosReceived: (Data, Data) -> Void = { _, _ in }

    /// Test-only hook: the id of the last DATA envelope sent, so a test can
    /// observe its delivery status after an ack comes back. Not used by any
    /// production caller.
    public private(set) var lastSentDataEnvelopeId: Data?

    /// This node's own Noise identity public key, to be shared with peers
    /// (e.g. over the BLE advertisement or out-of-band) so they can address
    /// a `sendDirectMessage` call's `recipientStaticKey` back to it.
    public var localPublicKey: Data { identity.publicKey }

    public init(pendingStoreDirectory: URL, bleTransport: Transport = BleTransport()) {
        self.identity = NoisePrimitives.generateX25519KeyPair()
        self.sessionManager = PeerSessionManager(localStatic: identity)
        self.store = MessageStore()
        self.pendingStoreURL = pendingStoreDirectory.appendingPathComponent(pendingStoreFilename)
        self.receiptTracker = DeliveryReceiptTracker(store: store)
        self.bleTransport = bleTransport

        let router = MeshRouter(localSenderId: identity.publicKey, onDeliverLocally: { _ in }, onRelay: { _ in })
        self.router = router
        self.sosBeacon = SosBeacon(router: router, clock: { Int64(Date().timeIntervalSince1970 * 1000) })

        loadPersistedStore()

        router.onDeliverLocally = { [weak self] envelope in self?.handleDelivered(envelope) }
        router.onRelay = { [weak self] envelope in self?.bleTransport.send(peerId: self?.peerIdHex(envelope.senderId) ?? "", envelope: envelope) }
        bleTransport.onEnvelopeReceived = { [weak self] envelope in self?.handleReceivedEnvelope(envelope) }
    }

    public func start() {
        bleTransport.start()
    }

    public func stop() {
        bleTransport.stop()
    }

    /// `peerId` is the transport-level connection to write to (whatever
    /// `onPeerDiscovered` reported). `recipientStaticKey` is the recipient's
    /// Noise identity key. The Noise session is keyed by the identity
    /// (`peerIdHex(recipientStaticKey)`), not by `peerId`, because that's
    /// the only key a reply can be classified under on the way back in —
    /// `handleReceivedEnvelope` always keys by `peerIdHex(envelope.senderId)`,
    /// and `envelope.senderId` on a reply is the sender's own static key.
    public func sendDirectMessage(peerId: String, recipientStaticKey: Data, plaintext: Data) throws {
        let sessionKey = peerIdHex(recipientStaticKey)
        guard sessionManager.isEstablished(peerId: sessionKey) else {
            let handshakeMessage = try sessionManager.initiateHandshake(peerId: sessionKey)
            bleTransport.send(peerId: peerId, envelope: MessageEnvelope(id: randomId(), type: .handshake, ttl: 0, senderId: identity.publicKey, payload: handshakeMessage))
            return // caller retries the send once the handshake completes.
        }
        guard let ciphertext = try sessionManager.encryptData(peerId: sessionKey, plaintext: plaintext) else { return }
        let envelope = MessageEnvelope(id: randomId(), type: .data, ttl: relayHopCap, senderId: identity.publicKey, payload: ciphertext, recipientId: recipientStaticKey)
        lastSentDataEnvelopeId = envelope.id
        receiptTracker.onSent(envelope.id)
        router.send(envelope)
    }

    /// Starts the SOS beacon's capped-exponential-backoff rebroadcast. The
    /// hosting app is responsible for calling `onSosTick()` periodically
    /// (e.g. from a repeating timer) so the beacon can rebroadcast or stop.
    public func sendSos(location: (Double, Double)?) {
        sosBeacon.start(location: location)
    }

    public func onSosTick() {
        sosBeacon.onTick()
    }

    public func acknowledgeSos() {
        sosBeacon.acknowledge()
    }

    public func deliveryStatus(for envelopeId: Data) -> DeliveryStatus? {
        receiptTracker.statusOf(envelopeId)
    }

    public func sendChannelMessage(channelName: String, plaintext: Data) {
        let key = joinedChannelKeys[channelName] ?? ChannelKeyDerivation.deriveKey(channelName)
        joinedChannelKeys[channelName] = key
        router.send(MessageEnvelope(id: randomId(), type: .channel, ttl: relayHopCap, senderId: identity.publicKey, payload: ChannelMessageCodec.encrypt(key, plaintext)))
    }

    public func joinChannel(_ channelName: String) {
        joinedChannelKeys[channelName] = ChannelKeyDerivation.deriveKey(channelName)
    }

    private func handleReceivedEnvelope(_ envelope: MessageEnvelope) {
        if envelope.type == .handshake {
            let peerId = peerIdHex(envelope.senderId)
            if let reply = try? sessionManager.onHandshakeMessage(peerId: peerId, message: envelope.payload) {
                bleTransport.send(peerId: peerId, envelope: MessageEnvelope(id: randomId(), type: .handshake, ttl: 0, senderId: identity.publicKey, payload: reply))
            }
            return
        }
        router.handleIncoming(envelope)
    }

    private func handleDelivered(_ envelope: MessageEnvelope) {
        switch envelope.type {
        case .data:
            if let plaintext = try? sessionManager.decryptData(peerId: peerIdHex(envelope.senderId), ciphertext: envelope.payload) {
                onDecryptedMessage(envelope.senderId, plaintext)
                sendAck(for: envelope)
            }
        case .channel:
            for key in joinedChannelKeys.values {
                if let plaintext = ChannelMessageCodec.decrypt(key, envelope.payload) {
                    onDecryptedMessage(envelope.senderId, plaintext)
                    break
                }
            }
        case .ack:
            receiptTracker.onAckReceived(envelope.payload)
        case .sos:
            onSosReceived(envelope.senderId, envelope.payload)
        case .handshake:
            break
        }
        store.hold(envelope)
        persistStore()
    }

    /// Sends a receipt back to the DATA envelope's sender, carrying the
    /// original envelope's id as the ack's payload, so the sender's
    /// `DeliveryReceiptTracker` can mark it delivered. Routed through the
    /// mesh (`router.send`, addressed via `recipientId`) rather than a
    /// direct transport write, since the original sender may be more than
    /// one hop away.
    private func sendAck(for dataEnvelope: MessageEnvelope) {
        let ack = MessageEnvelope(id: randomId(), type: .ack, ttl: relayHopCap, senderId: identity.publicKey, payload: dataEnvelope.id, recipientId: dataEnvelope.senderId)
        router.send(ack)
    }

    private func persistStore() {
        let pending = store.pendingFor(peerId: Data(count: 32))
        try? PendingStoreSerializer.serialize(pending).write(to: pendingStoreURL)
    }

    private func loadPersistedStore() {
        guard let data = try? Data(contentsOf: pendingStoreURL) else { return }
        (try? PendingStoreSerializer.deserialize(data))?.forEach { store.hold($0) }
    }

    private func peerIdHex(_ id: Data) -> String {
        id.map { String(format: "%02x", $0) }.joined()
    }

    private func randomId() -> Data {
        var id = Data(count: 16)
        _ = id.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        return id
    }
}
