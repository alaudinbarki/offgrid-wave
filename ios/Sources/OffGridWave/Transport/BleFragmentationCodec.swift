import Foundation

public enum IncompleteFragmentsException: Error {
    case missingIndices([Int], expectedTotal: Int)
    case noFragmentsProvided
}

/// Splits an envelope's encoded bytes into BLE-MTU-sized chunks and
/// reassembles them. Each fragment: index(1) | total(1) | data(variable).
public enum BleFragmentationCodec {

    public static func fragment(_ envelope: MessageEnvelope, mtu: Int) throws -> [Data] {
        let headerSize = 2
        let chunkDataSize = mtu - headerSize
        guard chunkDataSize > 0 else {
            throw IncompleteFragmentsException.noFragmentsProvided
        }

        let encoded = envelope.encode()
        let totalFragments = max(1, (encoded.count + chunkDataSize - 1) / chunkDataSize)
        precondition(totalFragments <= 255, "envelope too large to fragment with a 1-byte total-count header")

        return (0..<totalFragments).map { index in
            let start = index * chunkDataSize
            let end = min(start + chunkDataSize, encoded.count)
            let chunkData = Data(encoded[start..<end])
            var out = Data()
            out.append(UInt8(index))
            out.append(UInt8(totalFragments))
            out.append(chunkData)
            return out
        }
    }

    public static func reassemble(_ fragments: [Data]) throws -> MessageEnvelope {
        guard !fragments.isEmpty else { throw IncompleteFragmentsException.noFragmentsProvided }
        let fragments = fragments.map { Data($0) } // normalize index base defensively
        let total = Int(fragments[0][1])
        var byIndex: [Int: Data] = [:]
        for fragment in fragments {
            byIndex[Int(fragment[0])] = fragment
        }
        let missing = (0..<total).filter { byIndex[$0] == nil }
        guard missing.isEmpty else {
            throw IncompleteFragmentsException.missingIndices(missing, expectedTotal: total)
        }
        var encoded = Data()
        for index in 0..<total {
            let fragment = byIndex[index]!
            encoded.append(Data(fragment[2...]))
        }
        return try MessageEnvelope.decode(encoded)
    }
}
