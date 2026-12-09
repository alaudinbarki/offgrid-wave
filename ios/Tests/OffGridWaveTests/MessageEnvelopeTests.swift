import XCTest
@testable import OffGridWave

private func hex(_ s: String) -> Data {
    var data = Data()
    var index = s.startIndex
    while index < s.endIndex {
        let next = s.index(index, offsetBy: 2)
        data.append(UInt8(s[index..<next], radix: 16)!)
        index = next
    }
    return data
}

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class MessageEnvelopeTests: XCTestCase {

    func testEncodeThenDecodeReturnsAnEqualEnvelope() throws {
        let original = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: "ct".data(using: .utf8)!)
        let decoded = try MessageEnvelope.decode(original.encode())
        XCTAssertEqual(decoded, original)
    }

    func testEnvelopeAddressedToASpecificRecipientRoundTripsWithThatRecipientIdIntact() throws {
        let recipient = randomBytes(32)
        let original = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: "hi".data(using: .utf8)!, recipientId: recipient)
        let decoded = try MessageEnvelope.decode(original.encode())
        XCTAssertEqual(decoded.recipientId, recipient)
        XCTAssertEqual(decoded, original)
    }

    func testEnvelopeWithNoExplicitRecipientIdDefaultsToTheBroadcastSentinel() {
        let original = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: "hi".data(using: .utf8)!)
        XCTAssertEqual(original.recipientId, MessageEnvelope.broadcast)
    }

    func testDecodeThrowsOnTruncatedBytes() {
        XCTAssertThrowsError(try MessageEnvelope.decode(Data([1, 2, 3])))
    }

    func testDecodeThrowsOnUnknownMessageTypeByte() throws {
        let original = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: "x".data(using: .utf8)!)
        var corrupted = original.encode()
        corrupted[16] = 99 // type byte offset: id(16) then type(1)
        XCTAssertThrowsError(try MessageEnvelope.decode(corrupted))
    }

    func testDecodeThrowsWhenDeclaredPayloadLengthExceedsActualBytes() throws {
        let original = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: "x".data(using: .utf8)!)
        var corrupted = original.encode()
        // payloadLen is a big-endian short at offset 16+1+1+32+32 = 82
        corrupted[82] = 0x7F
        corrupted[83] = 0xFF
        XCTAssertThrowsError(try MessageEnvelope.decode(corrupted))
    }

    // Shared cross-platform vector from docs/WIRE_FORMAT.md, the same one
    // the Android/Kotlin side's WireFormatVectorTest checks.
    func testEncodingTheFixedVectorFieldsProducesTheFixedVectorBytes() throws {
        let id = hex("000102030405060708090a0b0c0d0e0f")
        let senderId = hex("101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f")
        let envelope = MessageEnvelope(id: id, type: .data, ttl: 7, senderId: senderId, payload: "hello wave".data(using: .utf8)!)
        let expected = hex(
            "000102030405060708090a0b0c0d0e0f0007101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f" +
            "0000000000000000000000000000000000000000000000000000000000000000000a68656c6c6f2077617665",
        )
        XCTAssertEqual(envelope.encode(), expected)
    }

    func testDecodingTheFixedVectorBytesProducesTheFixedVectorFields() throws {
        let encoded = hex(
            "000102030405060708090a0b0c0d0e0f0007101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f" +
            "0000000000000000000000000000000000000000000000000000000000000000000a68656c6c6f2077617665",
        )
        let decoded = try MessageEnvelope.decode(encoded)
        XCTAssertEqual(decoded.id, hex("000102030405060708090a0b0c0d0e0f"))
        XCTAssertEqual(decoded.type, .data)
        XCTAssertEqual(decoded.ttl, 7)
        XCTAssertEqual(decoded.senderId, hex("101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f"))
        XCTAssertEqual(decoded.recipientId, MessageEnvelope.broadcast)
        XCTAssertEqual(decoded.payload, "hello wave".data(using: .utf8)!)
    }
}
