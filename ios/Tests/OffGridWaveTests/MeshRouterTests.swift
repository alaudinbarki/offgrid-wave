import XCTest
@testable import OffGridWave

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class MeshRouterTests: XCTestCase {

    func testRelayingTheSameEnvelopeTwiceOnlyTriggersOnRelayOnce() {
        var relayed: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { relayed.append($0) })
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 3, senderId: randomBytes(32), payload: Data("x".utf8))

        router.handleIncoming(envelope)
        router.handleIncoming(envelope)

        XCTAssertEqual(relayed.count, 1)
    }

    func testEnvelopeWithTtlZeroIsNotRelayed() {
        var relayed: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { relayed.append($0) })
        router.handleIncoming(MessageEnvelope(id: randomBytes(16), type: .data, ttl: 0, senderId: randomBytes(32), payload: Data("x".utf8)))
        XCTAssertTrue(relayed.isEmpty)
    }

    func testRelayedEnvelopeHasTtlDecrementedByOne() {
        var relayed: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { relayed.append($0) })
        router.handleIncoming(MessageEnvelope(id: randomBytes(16), type: .data, ttl: 3, senderId: randomBytes(32), payload: Data("x".utf8)))
        XCTAssertEqual(relayed.first?.ttl, 2)
    }

    func testIncomingEnvelopeIsAlsoDeliveredLocally() {
        var delivered: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { delivered.append($0) }, onRelay: { _ in })
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 3, senderId: randomBytes(32), payload: Data("x".utf8))
        router.handleIncoming(envelope)
        XCTAssertEqual(delivered, [envelope])
    }

    func testRelayedEnvelopeKeepsItsOriginalRecipientId() {
        var relayed: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { relayed.append($0) })
        let recipient = randomBytes(32)
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 3, senderId: randomBytes(32), payload: Data("x".utf8), recipientId: recipient)
        router.handleIncoming(envelope)
        XCTAssertEqual(relayed.first?.recipientId, recipient)
    }

    func testEnvelopeAddressedToSomeoneElseIsRelayedButNotDeliveredLocally() {
        var delivered: [MessageEnvelope] = []
        let localId = randomBytes(32)
        let router = MeshRouter(localSenderId: localId, onDeliverLocally: { delivered.append($0) }, onRelay: { _ in })
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 3, senderId: randomBytes(32), payload: Data("x".utf8), recipientId: randomBytes(32))
        router.handleIncoming(envelope)
        XCTAssertTrue(delivered.isEmpty)
    }

    func testEnvelopeAddressedToTheLocalNodeIsDeliveredLocally() {
        var delivered: [MessageEnvelope] = []
        let localId = randomBytes(32)
        let router = MeshRouter(localSenderId: localId, onDeliverLocally: { delivered.append($0) }, onRelay: { _ in })
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 3, senderId: randomBytes(32), payload: Data("x".utf8), recipientId: localId)
        router.handleIncoming(envelope)
        XCTAssertEqual(delivered, [envelope])
    }

    func testSendRecordsTheEnvelopeAsSeenAndRelaysIt() {
        var relayed: [MessageEnvelope] = []
        let router = MeshRouter(localSenderId: randomBytes(32), onDeliverLocally: { _ in }, onRelay: { relayed.append($0) })
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 5, senderId: randomBytes(32), payload: Data("x".utf8))
        router.send(envelope)
        XCTAssertEqual(relayed, [envelope])

        router.handleIncoming(envelope)
        XCTAssertEqual(relayed.count, 1)
    }
}
