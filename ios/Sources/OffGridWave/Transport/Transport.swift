import Foundation

/// Common interface every radio transport implements. This app's Global
/// Constraint is BLE-only, but the protocol stays transport-agnostic so the
/// mesh/service layer above it never depends on BLE specifics.
public protocol Transport: AnyObject {
    func start()
    func stop()
    func send(peerId: String, envelope: MessageEnvelope)
    var onEnvelopeReceived: (MessageEnvelope) -> Void { get set }
    var onPeerDiscovered: (String) -> Void { get set }
}
