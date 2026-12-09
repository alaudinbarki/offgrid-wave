import SwiftUI

public struct ChatMessageUiState: Identifiable, Equatable {
    public let envelopeId: String
    public let text: String
    public let outgoing: Bool
    public let status: DeliveryStatus?

    public var id: String { envelopeId }

    public init(envelopeId: String, text: String, outgoing: Bool, status: DeliveryStatus?) {
        self.envelopeId = envelopeId
        self.text = text
        self.outgoing = outgoing
        self.status = status
    }

    public static func == (lhs: ChatMessageUiState, rhs: ChatMessageUiState) -> Bool {
        lhs.envelopeId == rhs.envelopeId && lhs.text == rhs.text && lhs.outgoing == rhs.outgoing && lhs.status == rhs.status
    }
}

extension DeliveryStatus: Equatable {}

public struct ChatScreen: View {
    let messages: [ChatMessageUiState]
    let onSend: (String) -> Void

    @State private var draft: String = ""

    public init(messages: [ChatMessageUiState], onSend: @escaping (String) -> Void) {
        self.messages = messages
        self.onSend = onSend
    }

    public var body: some View {
        VStack {
            List(messages) { message in
                HStack {
                    Text(message.text)
                    if message.outgoing {
                        MessageStatusBadge(status: message.status)
                    }
                }
            }
            HStack {
                TextField("Message", text: $draft)
                Button("Send") {
                    let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        onSend(draft)
                        draft = ""
                    }
                }
            }
            .padding(8)
        }
    }
}
