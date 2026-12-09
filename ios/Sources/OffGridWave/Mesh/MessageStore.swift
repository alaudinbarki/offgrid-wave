import Foundation

/// Bounded store-and-forward queue. Holds envelopes still awaiting delivery;
/// never exceeds `maxEntries`, dropping the oldest held entry first once it
/// would (resource-efficiency constraint from the spec).
public final class MessageStore {
    private let maxEntries: Int
    private var order: [String] = []
    private var pending: [String: MessageEnvelope] = [:]

    public init(maxEntries: Int = 500) {
        self.maxEntries = maxEntries
    }

    private func idHex(_ id: Data) -> String {
        id.map { String(format: "%02x", $0) }.joined()
    }

    public func hold(_ envelope: MessageEnvelope) {
        let key = idHex(envelope.id)
        if pending[key] == nil {
            order.append(key)
        }
        pending[key] = envelope
        pruneOldest()
    }

    public func markDelivered(_ envelopeId: Data) {
        let key = idHex(envelopeId)
        pending.removeValue(forKey: key)
        order.removeAll { $0 == key }
    }

    /// "Pending" here means "not yet marked delivered"; per-peer targeting is
    /// left to the envelope's own senderId/future-recipient field, matching
    /// the plan's Interfaces block for this task.
    public func pendingFor(peerId: Data) -> [MessageEnvelope] {
        order.compactMap { pending[$0] }
    }

    private func pruneOldest() {
        while order.count > maxEntries {
            let oldestKey = order.removeFirst()
            pending.removeValue(forKey: oldestKey)
        }
    }
}
