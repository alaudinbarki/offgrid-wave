import XCTest
@testable import OffGridWave

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class SosBeaconTests: XCTestCase {

    func testBeaconStopsRebroadcastingOnceAcknowledgeIsCalled() {
        var sent: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { sent.append($0) })
        let beacon = SosBeacon(router: router, clock: { 0 })
        beacon.start(location: (1.0, 2.0))
        beacon.acknowledge()
        for _ in 0..<50 { beacon.onTick() }
        XCTAssertEqual(sent.count, 1)
    }

    func testBeaconStopsAfterMaxRebroadcastsEvenWithoutAnAck() {
        var sent: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { sent.append($0) })
        var now: Int64 = 0
        let beacon = SosBeacon(router: router, clock: { now }, maxRebroadcasts: 3, baseIntervalMs: 1000)
        beacon.start(location: nil)
        for _ in 0..<100 { now += 100_000; beacon.onTick() }
        XCTAssertEqual(sent.count, 4)
    }

    func testBeaconRebroadcastsWithIncreasingBackoffBeforeBeingAcknowledged() {
        var sent: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { sent.append($0) })
        var now: Int64 = 0
        let beacon = SosBeacon(router: router, clock: { now }, maxRebroadcasts: 20, baseIntervalMs: 1000)
        beacon.start(location: nil)
        XCTAssertEqual(sent.count, 1)

        now += 500
        beacon.onTick()
        XCTAssertEqual(sent.count, 1)

        now += 1000
        beacon.onTick()
        XCTAssertEqual(sent.count, 2)
    }
}
