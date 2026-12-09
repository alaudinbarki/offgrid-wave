/// Ordinal order matters: it's the single byte on the wire, must match
/// Android's `MessageType` enum exactly (see docs/WIRE_FORMAT.md).
public enum MessageType: UInt8 {
    case data = 0
    case ack = 1
    case sos = 2
    case channel = 3
    case handshake = 4
}
