import XCTest
@testable import OffGridWave

private func randomBytes(_ n: Int) -> Data {
    Data((0..<n).map { _ in UInt8.random(in: 0...255) })
}

final class BleFragmentationCodecTests: XCTestCase {

    func testEnvelopeLargerThanMtuIsSplitIntoMultipleFragmentsAndReassemblesExactly() throws {
        let big = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data((0..<1000).map { UInt8($0 & 0xFF) }))
        let fragments = try BleFragmentationCodec.fragment(big, mtu: 20)
        XCTAssertGreaterThan(fragments.count, 1)
        XCTAssertEqual(try BleFragmentationCodec.reassemble(fragments), big)
    }

    func testEnvelopeSmallerThanMtuStillRoundTripsAsASingleFragment() throws {
        let small = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data("hi".utf8))
        let fragments = try BleFragmentationCodec.fragment(small, mtu: 512)
        XCTAssertEqual(fragments.count, 1)
        XCTAssertEqual(try BleFragmentationCodec.reassemble(fragments), small)
    }

    func testReassembleThrowsIncompleteFragmentsExceptionWhenAFragmentIsMissing() throws {
        let envelope = MessageEnvelope(id: randomBytes(16), type: .data, ttl: 7, senderId: randomBytes(32), payload: Data(repeating: 0, count: 100))
        let fragments = try BleFragmentationCodec.fragment(envelope, mtu: 20)
        XCTAssertThrowsError(try BleFragmentationCodec.reassemble(fragments.dropLast())) { error in
            XCTAssertTrue(error is IncompleteFragmentsException)
        }
    }
}
