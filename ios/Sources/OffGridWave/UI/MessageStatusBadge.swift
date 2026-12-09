import SwiftUI

/// Pure label mapping, kept outside the view so it is unit-testable
/// without a simulator/device (SwiftUI rendering itself is not).
public func statusLabel(_ status: DeliveryStatus?) -> String {
    switch status {
    case .none: return "Pending"
    case .sent: return "Sent"
    case .relayed: return "Relayed"
    case .delivered: return "Delivered"
    }
}

public func statusColor(_ status: DeliveryStatus?) -> Color {
    switch status {
    case .none: return Color(red: 0x9E / 255, green: 0x9E / 255, blue: 0x9E / 255)
    case .sent: return Color(red: 0x60 / 255, green: 0x7D / 255, blue: 0x8B / 255)
    case .relayed: return Color(red: 0xFF / 255, green: 0xA0 / 255, blue: 0x00 / 255)
    case .delivered: return Color(red: 0x2E / 255, green: 0x7D / 255, blue: 0x32 / 255)
    }
}

public struct MessageStatusBadge: View {
    let status: DeliveryStatus?

    public init(status: DeliveryStatus?) {
        self.status = status
    }

    public var body: some View {
        Text(statusLabel(status))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(statusColor(status))
            .cornerRadius(8)
    }
}
