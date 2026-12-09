import XCTest
@testable import OffGridWave

final class ChannelKeyDerivationTests: XCTestCase {
    func testDerivingAChannelKeyTwiceFromTheSameNameProducesTheSameKey() {
        XCTAssertEqual(ChannelKeyDerivation.deriveKey("flood-relief-zone-4"), ChannelKeyDerivation.deriveKey("flood-relief-zone-4"))
    }

    func testDifferentChannelNamesProduceDifferentKeys() {
        XCTAssertNotEqual(ChannelKeyDerivation.deriveKey("zone-4"), ChannelKeyDerivation.deriveKey("zone-5"))
    }

    func testDerivedKeyIs32Bytes() {
        XCTAssertEqual(ChannelKeyDerivation.deriveKey("any-channel").count, 32)
    }
}
