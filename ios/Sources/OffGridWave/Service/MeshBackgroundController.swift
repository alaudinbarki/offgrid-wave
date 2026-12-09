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
    private let bleTransport: BleTransport
    private let pendingStoreURL: URL

    private var joinedChannelKeys: [String: Data] = [:]

    public var onDecryptedMessage: (Data, Data) -> Void = { _, _ in }

    public init(pendingStoreDirectory: URL, bleTransport: BleTransport = BleTransport()) {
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

    public func sendDirectMessage(peerId: String, recipientStaticKey: Data, plaintext: Data) throws {
        guard sessionManager.isEstablished(peerId: peerId) else {
            let handshakeMessage = try sessionManager.initiateHandshake(peerId: peerId)
            bleTransport.send(peerId: peerId, envelope: MessageEnvelope(id: randomId(), type: .handshake, ttl: 0, senderId: identity.publicKey, payload: handshakeMessage))
            return // caller retries the send once the handshake completes.
        }
        guard let ciphertext = try sessionManager.encryptData(peerId: peerId, plaintext: plaintext) else { return }
        router.send(MessageEnvelope(id: randomId(), type: .data, ttl: relayHopCap, senderId: identity.publicKey, payload: ciphertext, recipientId: recipientStaticKey))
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
            }
        case .channel:
            for key in joinedChannelKeys.values {
                if let plaintext = ChannelMessageCodec.decrypt(key, envelope.payload) {
                    onDecryptedMessage(envelope.senderId, plaintext)
                    break
                }
            }
        default:
            break
        }
        store.hold(envelope)
        persistStore()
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
