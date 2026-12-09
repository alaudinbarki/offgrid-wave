import Foundation

public enum MalformedEnvelopeError: Error {
    case tooShort
    case unknownMessageType(UInt8)
    case payloadLengthExceedsBytes
}

/// Binary wire format, identical to the Android side's and fixed in
/// docs/WIRE_FORMAT.md: id(16) | type(1) | ttl(1) | senderId(32) |
/// recipientId(32) | payloadLen(2, big-endian) | payload(variable).
public struct MessageEnvelope: Equatable {
    public static let broadcast = Data(repeating: 0, count: 32)
    private static let headerLen = 16 + 1 + 1 + 32 + 32 + 2

    public let id: Data
    public let type: MessageType
    public let ttl: Int
    public let senderId: Data
    public let payload: Data
    public let recipientId: Data

    public init(id: Data, type: MessageType, ttl: Int, senderId: Data, payload: Data, recipientId: Data = MessageEnvelope.broadcast) {
        self.id = Data(id)
        self.type = type
        self.ttl = ttl
        self.senderId = Data(senderId)
        self.payload = Data(payload)
        self.recipientId = Data(recipientId)
    }

    public func encode() -> Data {
        var buffer = Data()
        buffer.append(id)
        buffer.append(type.rawValue)
        buffer.append(UInt8(truncatingIfNeeded: ttl))
        buffer.append(senderId)
        buffer.append(recipientId)
        let payloadLen = payload.count
        buffer.append(UInt8((payloadLen >> 8) & 0xFF))
        buffer.append(UInt8(payloadLen & 0xFF))
        buffer.append(payload)
        return buffer
    }

    public static func decode(_ bytes: Data) throws -> MessageEnvelope {
        let bytes = Data(bytes) // normalize index base defensively
        guard bytes.count >= headerLen else { throw MalformedEnvelopeError.tooShort }
        var offset = 0
        let id = Data(bytes[offset..<(offset + 16)]); offset += 16
        let typeByte = bytes[offset]; offset += 1
        guard let type = MessageType(rawValue: typeByte) else {
            throw MalformedEnvelopeError.unknownMessageType(typeByte)
        }
        let ttl = Int(bytes[offset]); offset += 1
        let senderId = Data(bytes[offset..<(offset + 32)]); offset += 32
        let recipientId = Data(bytes[offset..<(offset + 32)]); offset += 32
        let payloadLen = (Int(bytes[offset]) << 8) | Int(bytes[offset + 1])
        offset += 2
        guard offset + payloadLen <= bytes.count else { throw MalformedEnvelopeError.payloadLengthExceedsBytes }
        let payload = Data(bytes[offset..<(offset + payloadLen)])
        return MessageEnvelope(id: id, type: type, ttl: ttl, senderId: senderId, payload: payload, recipientId: recipientId)
    }
}
