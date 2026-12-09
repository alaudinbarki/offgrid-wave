import Foundation

/// Length-prefixed concatenation of encoded envelopes — the on-disk format
/// a background controller uses so pending messages survive a process
/// restart. Pure logic, no platform dependency, so it's genuinely
/// unit-tested rather than only compiled.
public enum PendingStoreSerializer {

    public static func serialize(_ envelopes: [MessageEnvelope]) -> Data {
        var out = Data()
        for envelope in envelopes {
            let bytes = envelope.encode()
            var length = UInt32(bytes.count).bigEndian
            withUnsafeBytes(of: &length) { out.append(contentsOf: $0) }
            out.append(bytes)
        }
        return out
    }

    public static func deserialize(_ bytes: Data) throws -> [MessageEnvelope] {
        let bytes = Data(bytes) // normalize index base defensively
        var envelopes: [MessageEnvelope] = []
        var offset = 0
        while offset < bytes.count {
            guard offset + 4 <= bytes.count else { throw MalformedEnvelopeError.tooShort }
            let lengthBytes = Data(bytes[offset..<(offset + 4)])
            let length = Int(lengthBytes.withUnsafeBytes { $0.load(as: UInt32.self).bigEndian })
            offset += 4
            guard offset + length <= bytes.count else { throw MalformedEnvelopeError.tooShort }
            let envelopeBytes = Data(bytes[offset..<(offset + length)])
            offset += length
            envelopes.append(try MessageEnvelope.decode(envelopeBytes))
        }
        return envelopes
    }
}
