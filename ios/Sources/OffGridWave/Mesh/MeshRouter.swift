import Foundation

/// Dedupes, decrements TTL, and decides whether to relay an incoming
/// envelope. Bounds its "seen" set so memory never grows unbounded during
/// a multi-day outage (resource-efficiency constraint from the spec).
public final class MeshRouter {
    public let localSenderId: Data
    private let onDeliverLocally: (MessageEnvelope) -> Void
    private let onRelay: (MessageEnvelope) -> Void
    private let maxSeenEntries: Int

    private var seenIds: [String] = []
    private var seenSet: Set<String> = []

    public init(localSenderId: Data, onDeliverLocally: @escaping (MessageEnvelope) -> Void, onRelay: @escaping (MessageEnvelope) -> Void, maxSeenEntries: Int = 10_000) {
        self.localSenderId = Data(localSenderId)
        self.onDeliverLocally = onDeliverLocally
        self.onRelay = onRelay
        self.maxSeenEntries = maxSeenEntries
    }

    private func idHex(_ envelope: MessageEnvelope) -> String {
        envelope.id.map { String(format: "%02x", $0) }.joined()
    }

    private func markSeen(_ idHex: String) {
        if !seenSet.contains(idHex) {
            seenSet.insert(idHex)
            seenIds.append(idHex)
        }
        if seenIds.count > maxSeenEntries {
            let oldest = seenIds.removeFirst()
            seenSet.remove(oldest)
        }
    }

    public func handleIncoming(_ envelope: MessageEnvelope) {
        let id = idHex(envelope)
        if seenSet.contains(id) { return }
        markSeen(id)

        if isAddressedToLocalNode(envelope) {
            onDeliverLocally(envelope)
        }

        if envelope.ttl <= 0 { return }
        let relayed = MessageEnvelope(id: envelope.id, type: envelope.type, ttl: envelope.ttl - 1, senderId: envelope.senderId, payload: envelope.payload, recipientId: envelope.recipientId)
        onRelay(relayed)
    }

    /// Broadcast/channel envelopes (recipientId all-zero) are delivered to
    /// every node; an addressed envelope is delivered only where it says. A
    /// relay hop that isn't the intended recipient never sees its contents
    /// handed to local application code — it only forwards.
    private func isAddressedToLocalNode(_ envelope: MessageEnvelope) -> Bool {
        envelope.recipientId == MessageEnvelope.broadcast || envelope.recipientId == localSenderId
    }

    public func send(_ envelope: MessageEnvelope) {
        markSeen(idHex(envelope))
        onRelay(envelope)
    }
}
