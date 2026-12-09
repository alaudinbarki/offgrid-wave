import XCTest
@testable import OffGridWave

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class MessageStoreTests: XCTestCase {

    func testMessageHeldBeforePeerIsSeenIsStillPendingWhenPeerAppearsLater() {
        let store = MessageStore()
        let peerId = randomBytes(32)
        let envelope = MessageEnvelope(id: randomBytes(16), type: .channel, ttl: 7, senderId: randomBytes(32), payload: Data("x".utf8))
        store.hold(envelope)
        XCTAssertTrue(store.pendingFor(peerId: peerId).contains(envelope))
    }

    func testMarkDeliveredRemovesTheMessageFromPending() {
        let store = MessageStore()
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data("x".utf8))
        store.hold(envelope)
        store.markDelivered(envelope.id)
        XCTAssertFalse(store.pendingFor(peerId: randomBytes(32)).contains(envelope))
    }

    func testStoreNeverExceedsMaxEntriesDroppingOldestPendingFirst() {
        let store = MessageStore(maxEntries: 3)
        let envelopes = (1...5).map { _ in MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data("x".utf8)) }
        envelopes.forEach { store.hold($0) }
        let pending = store.pendingFor(peerId: randomBytes(32))
        XCTAssertEqual(pending.count, 3)
        XCTAssertEqual(pending, Array(envelopes.suffix(3)))
    }
}
