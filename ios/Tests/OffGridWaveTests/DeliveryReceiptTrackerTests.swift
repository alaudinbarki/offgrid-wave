import XCTest
@testable import OffGridWave

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class DeliveryReceiptTrackerTests: XCTestCase {

    func testStatusIsSentImmediatelyAfterOnSent() {
        let tracker = DeliveryReceiptTracker(store: MessageStore())
        let id = randomBytes(16)
        tracker.onSent(id)
        XCTAssertEqual(tracker.statusOf(id), .sent)
    }

    func testStatusBecomesDeliveredAfterMatchingAckAndStoreMarksItDelivered() {
        let store = MessageStore()
        let tracker = DeliveryReceiptTracker(store: store)
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data("x".utf8))
        store.hold(envelope)
        tracker.onSent(envelope.id)
        tracker.onAckReceived(envelope.id)
        XCTAssertEqual(tracker.statusOf(envelope.id), .delivered)
        XCTAssertFalse(store.pendingFor(peerId: randomBytes(32)).contains(envelope))
    }

    func testUnknownEnvelopeIdHasNoTrackedStatus() {
        let tracker = DeliveryReceiptTracker(store: MessageStore())
        XCTAssertNil(tracker.statusOf(randomBytes(16)))
    }
}
