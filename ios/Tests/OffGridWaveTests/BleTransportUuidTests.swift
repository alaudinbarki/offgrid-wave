import XCTest
@testable import OffGridWave

/// Regression test: these UUID literals must be valid hex, or `UUID(uuidString:)`
/// returns nil. Android's sibling bug (a non-hex "0ffgridpulse0" placeholder)
/// shipped identically across all three apps' BLE transports — this pins the
/// iOS side independently.
final class BleTransportUuidTests: XCTestCase {
    func testBleServiceAndCharacteristicUuidsAreValidHexUuids() {
        XCTAssertEqual(UUID(uuidString: "7A1E9E00-0001-4A7A-8B1E-AA1C3A000000"), BleTransport.serviceUUID)
        XCTAssertEqual(UUID(uuidString: "7A1E9E00-0002-4A7A-8B1E-AA1C3A000000"), BleTransport.writeCharacteristicUUID)
        XCTAssertEqual(UUID(uuidString: "7A1E9E00-0003-4A7A-8B1E-AA1C3A000000"), BleTransport.notifyCharacteristicUUID)
    }
}
