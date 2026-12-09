import Foundation

public enum DeliveryStatus {
    case sent
    case relayed
    case delivered
}

/// Tracks sender-side delivery status (Sent → Relayed → Delivered) and
/// marks the backing `MessageStore` delivered once an ack comes back
/// through the mesh for a given envelope.
public final class DeliveryReceiptTracker {
    private let store: MessageStore
    private let maxEntries: Int

    private var order: [String] = []
    private var statuses: [String: DeliveryStatus] = [:]

    public init(store: MessageStore, maxEntries: Int = 1_000) {
        self.store = store
        self.maxEntries = maxEntries
    }

    private func idHex(_ id: Data) -> String {
        id.map { String(format: "%02x", $0) }.joined()
    }

    public func onSent(_ envelopeId: Data) {
        setStatus(envelopeId, .sent)
    }

    public func onAckReceived(_ ackedEnvelopeId: Data) {
        setStatus(ackedEnvelopeId, .delivered)
        store.markDelivered(ackedEnvelopeId)
    }

    public func statusOf(_ envelopeId: Data) -> DeliveryStatus? {
        statuses[idHex(envelopeId)]
    }

    private func setStatus(_ envelopeId: Data, _ status: DeliveryStatus) {
        let key = idHex(envelopeId)
        if statuses[key] == nil {
            order.append(key)
        }
        statuses[key] = status
        pruneOldestDelivered()
    }

    private func pruneOldestDelivered() {
        while order.count > maxEntries {
            let oldestDeliveredKey = order.first { statuses[$0] == .delivered } ?? order.first!
            statuses.removeValue(forKey: oldestDeliveredKey)
            order.removeAll { $0 == oldestDeliveredKey }
        }
    }
}
