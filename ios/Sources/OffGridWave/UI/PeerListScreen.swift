import SwiftUI

/// Which radio a discovered peer was last heard on. This app is BLE-only
/// per its Global Constraints, but the enum stays open to document that
/// scope rather than hard-coding BLE everywhere this type is used.
public enum PeerTransport: CustomStringConvertible {
    case ble

    public var description: String {
        switch self {
        case .ble: return "BLE"
        }
    }
}

public struct PeerUiState: Identifiable, Equatable {
    public let peerId: String
    public let displayName: String
    public let transport: PeerTransport

    public var id: String { peerId }

    public init(peerId: String, displayName: String, transport: PeerTransport) {
        self.peerId = peerId
        self.displayName = displayName
        self.transport = transport
    }

    public static func == (lhs: PeerUiState, rhs: PeerUiState) -> Bool {
        lhs.peerId == rhs.peerId && lhs.displayName == rhs.displayName && lhs.transport == rhs.transport
    }
}

extension PeerTransport: Equatable {}

public struct PeerListScreen: View {
    let peers: [PeerUiState]
    let onPeerSelected: (PeerUiState) -> Void

    public init(peers: [PeerUiState], onPeerSelected: @escaping (PeerUiState) -> Void) {
        self.peers = peers
        self.onPeerSelected = onPeerSelected
    }

    public var body: some View {
        List(peers) { peer in
            VStack(alignment: .leading) {
                Text(peer.displayName)
                Text(peer.transport.description)
            }
            .contentShape(Rectangle())
            .onTapGesture { onPeerSelected(peer) }
        }
    }
}
