import SwiftUI

/// Joining a channel just derives its key locally (`ChannelKeyDerivation`) —
/// there is no server-side join to call.
public struct ChannelScreen: View {
    let joinedChannelName: String?
    let broadcastMessages: [ChatMessageUiState]
    let onJoin: (String, Data) -> Void
    let onSend: (String) -> Void

    @State private var channelName: String = ""

    public init(joinedChannelName: String?, broadcastMessages: [ChatMessageUiState], onJoin: @escaping (String, Data) -> Void, onSend: @escaping (String) -> Void) {
        self.joinedChannelName = joinedChannelName
        self.broadcastMessages = broadcastMessages
        self.onJoin = onJoin
        self.onSend = onSend
    }

    public var body: some View {
        VStack(alignment: .leading) {
            if let joinedChannelName {
                Text("Channel: \(joinedChannelName)").padding(8)
                ChatScreen(messages: broadcastMessages, onSend: onSend)
            } else {
                HStack {
                    TextField("Channel name", text: $channelName)
                    Button("Join") {
                        let trimmed = channelName.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            onJoin(channelName, ChannelKeyDerivation.deriveKey(channelName))
                        }
                    }
                }
                .padding(8)
            }
        }
    }
}
