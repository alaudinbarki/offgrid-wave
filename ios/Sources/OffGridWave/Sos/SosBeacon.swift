import Foundation
import Security

private let relayHopCap = 7

/// One tap broadcasts a location across the mesh, repeating with
/// exponential backoff until acknowledged or `maxRebroadcasts` is reached —
/// never forever, so it can't drain the battery or flood the mesh
/// (Review Focus item from the plan).
public final class SosBeacon {
    private let router: MeshRouter
    private let clock: () -> Int64
    private let maxRebroadcasts: Int
    private let baseIntervalMs: Int64

    private var envelopeId = Data(count: 16)
    private var rebroadcastCount = 0
    private var nextDueAt: Int64 = .max
    private var acknowledged = false
    private var started = false

    public init(router: MeshRouter, clock: @escaping () -> Int64, maxRebroadcasts: Int = 20, baseIntervalMs: Int64 = 5_000) {
        self.router = router
        self.clock = clock
        self.maxRebroadcasts = maxRebroadcasts
        self.baseIntervalMs = baseIntervalMs
    }

    public func start(location: (Double, Double)?) {
        var id = Data(count: 16)
        _ = id.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        envelopeId = id
        rebroadcastCount = 0
        acknowledged = false
        started = true
        router.send(buildEnvelope(location: location))
        nextDueAt = clock() + backoffIntervalMs(0)
    }

    public func onTick() {
        guard started, !acknowledged else { return }
        guard rebroadcastCount < maxRebroadcasts else { return }
        guard clock() >= nextDueAt else { return }
        rebroadcastCount += 1
        router.send(buildEnvelope(location: nil))
        nextDueAt = clock() + backoffIntervalMs(rebroadcastCount)
    }

    public func acknowledge() {
        acknowledged = true
    }

    private func backoffIntervalMs(_ attempt: Int) -> Int64 {
        baseIntervalMs * Int64(1 << attempt)
    }

    private func buildEnvelope(location: (Double, Double)?) -> MessageEnvelope {
        let payload: Data
        if let location {
            payload = Data("\(location.0),\(location.1)".utf8)
        } else {
            payload = Data()
        }
        return MessageEnvelope(id: envelopeId, type: .sos, ttl: relayHopCap, senderId: router.localSenderId, payload: payload)
    }
}
