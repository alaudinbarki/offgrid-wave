import XCTest
@testable import OffGridWave

final class MessageStatusBadgeTests: XCTestCase {

    func testNilStatusNotYetSentMapsToPending() {
        XCTAssertEqual(statusLabel(nil), "Pending")
    }

    func testSentRelayedDeliveredMapToTheirOwnDistinctLabels() {
        XCTAssertEqual(statusLabel(.sent), "Sent")
        XCTAssertEqual(statusLabel(.relayed), "Relayed")
        XCTAssertEqual(statusLabel(.delivered), "Delivered")
    }
}
