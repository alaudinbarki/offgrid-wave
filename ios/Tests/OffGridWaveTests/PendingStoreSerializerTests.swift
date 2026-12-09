import XCTest
@testable import OffGridWave

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class PendingStoreSerializerTests: XCTestCase {

    func testSerializingThenDeserializingAnEmptyListRoundTripsToAnEmptyList() throws {
        let result = try PendingStoreSerializer.deserialize(PendingStoreSerializer.serialize([]))
        XCTAssertTrue(result.isEmpty)
    }

    func testSerializingThenDeserializingSeveralEnvelopesPreservesOrderAndContent() throws {
        let envelopes = [
            MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data("first".utf8)),
            MessageEnvelope(id: randomBytes(16), type: .sos, ttl: 3, senderId: randomBytes(32), payload: Data()),
            MessageEnvelope(id: randomBytes(16), type: .channel, ttl: 5, senderId: randomBytes(32), payload: Data("third message".utf8)),
        ]
        let roundTripped = try PendingStoreSerializer.deserialize(PendingStoreSerializer.serialize(envelopes))
        XCTAssertEqual(roundTripped, envelopes)
    }

    func testThisIsTheExactFormatMeshBackgroundControllerPersistsPendingMessagesAsSurvivingASimulatedProcessRestart() throws {
        let store = MessageStore()
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data("held across a restart".utf8))
        store.hold(envelope)

        let persisted = PendingStoreSerializer.serialize(store.pendingFor(peerId: randomBytes(32)))
        let freshStore = MessageStore()
        try PendingStoreSerializer.deserialize(persisted).forEach { freshStore.hold($0) }

        XCTAssertTrue(freshStore.pendingFor(peerId: randomBytes(32)).contains(envelope))
    }
}
