import SwiftUI
import CoreLocation

/// Always-visible SOS control. Reads the last known location only if
/// location permission is already granted; otherwise starts the beacon
/// with a `nil` location rather than blocking on a permission prompt here
/// (the plan leaves permission requesting to the hosting app/scene).
public struct SosButton: View {
    let sosBeacon: SosBeacon
    let locationManager: CLLocationManager

    public init(sosBeacon: SosBeacon, locationManager: CLLocationManager = CLLocationManager()) {
        self.sosBeacon = sosBeacon
        self.locationManager = locationManager
    }

    public var body: some View {
        Button("SOS") {
            sosBeacon.start(location: Self.lastKnownLocationOrNil(locationManager))
        }
        .foregroundColor(.white)
        .padding()
        .background(Color(red: 0xD3 / 255, green: 0x2F / 255, blue: 0x2F / 255))
        .cornerRadius(8)
    }

    static func lastKnownLocationOrNil(_ locationManager: CLLocationManager) -> (Double, Double)? {
        let status = locationManager.authorizationStatus
        #if os(iOS)
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return nil }
        #else
        guard status == .authorizedAlways else { return nil }
        #endif
        guard let location = locationManager.location else { return nil }
        return (location.coordinate.latitude, location.coordinate.longitude)
    }
}
