import Foundation

/// Noise Protocol Framework state machine for the two patterns this app
/// needs, ported line-for-line (same algorithm, Swift idiom) from the
/// Android/Kotlin implementation, against noiseprotocol.org/noise.html:
/// `Noise_XX_25519_ChaChaPoly_SHA256` for live mutually-authenticated
/// sessions, `Noise_X_25519_ChaChaPoly_SHA256` for one-way store-and-forward
/// messages. DHLEN=32, HASHLEN=32 throughout.

private let dhLen = 32

enum NoiseError: Error {
    case notComplete
}

/// Noise `CipherState`: section 5.1.
private final class CipherState {
    private var key: Data?
    private var n: UInt64 = 0

    init(key: Data?) {
        self.key = key
    }

    private func nonceBytes() -> Data {
        // Little-endian 8-byte counter in the last 8 bytes of a 12-byte nonce,
        // matching the Android side's CipherState.nonceBytes() exactly.
        var bytes = Data(repeating: 0, count: 12)
        for i in 0..<8 {
            bytes[4 + i] = UInt8((n >> (8 * UInt64(i))) & 0xFF)
        }
        return bytes
    }

    func encryptWithAd(ad: Data, plaintext: Data) throws -> Data {
        guard let key else { return plaintext }
        let result = try NoisePrimitives.chaCha20Poly1305Encrypt(key: key, nonce: nonceBytes(), plaintext: plaintext, aad: ad)
        n += 1
        return result
    }

    func decryptWithAd(ad: Data, ciphertext: Data) throws -> Data {
        guard let key else { return ciphertext }
        let result = try NoisePrimitives.chaCha20Poly1305Decrypt(key: key, nonce: nonceBytes(), ciphertext: ciphertext, aad: ad)
        n += 1
        return result
    }

    func hasKey() -> Bool { key != nil }
}

/// Noise `SymmetricState`: section 5.2.
private final class SymmetricState {
    private var ck: Data = Data()
    var h: Data = Data()
    private var cipher: CipherState = CipherState(key: nil)

    func initializeSymmetric(protocolName: Data) {
        if protocolName.count <= 32 {
            var padded = protocolName
            padded.append(Data(repeating: 0, count: 32 - protocolName.count))
            h = padded
        } else {
            h = NoisePrimitives.sha256(protocolName)
        }
        ck = h
        cipher = CipherState(key: nil)
    }

    func mixKey(inputKeyMaterial: Data) {
        let output = NoisePrimitives.hkdfSha256(ikm: inputKeyMaterial, salt: ck, info: Data(), outputLength: 64)
        ck = Data(output.prefix(32))
        let tempK = Data(output.suffix(32))
        cipher = CipherState(key: tempK)
    }

    func mixHash(data: Data) {
        var combined = Data()
        combined.append(h)
        combined.append(data)
        h = NoisePrimitives.sha256(combined)
    }

    func encryptAndHash(plaintext: Data) throws -> Data {
        let ciphertext = try cipher.encryptWithAd(ad: h, plaintext: plaintext)
        mixHash(data: ciphertext)
        return ciphertext
    }

    func decryptAndHash(ciphertext: Data) throws -> Data {
        let plaintext = try cipher.decryptWithAd(ad: h, ciphertext: ciphertext)
        mixHash(data: ciphertext)
        return plaintext
    }

    func hasKey() -> Bool { cipher.hasKey() }

    /// Returns (temp_k1, temp_k2), each 32 bytes.
    func split() -> (Data, Data) {
        let output = NoisePrimitives.hkdfSha256(ikm: Data(), salt: ck, info: Data(), outputLength: 64)
        return (Data(output.prefix(32)), Data(output.suffix(32)))
    }
}

/// `Noise_XX_25519_ChaChaPoly_SHA256`: mutual authentication, forward secrecy.
public final class NoiseXXSession {
    private let localStatic: X25519KeyPair
    private let ss = SymmetricState()
    private var localEphemeral: X25519KeyPair?
    private var remoteEphemeral: Data?
    private var remoteStatic: Data?
    private var isInitiator: Bool?

    public init(localStatic: X25519KeyPair) {
        self.localStatic = localStatic
        ss.initializeSymmetric(protocolName: "Noise_XX_25519_ChaChaPoly_SHA256".data(using: .utf8)!)
    }

    public func remoteStaticKey() throws -> Data {
        guard let remoteStatic else { throw NoiseError.notComplete }
        return remoteStatic
    }

    // -> e
    public func writeMessage1() throws -> Data {
        isInitiator = true
        let e = NoisePrimitives.generateX25519KeyPair()
        localEphemeral = e
        ss.mixHash(data: e.publicKey)
        let payload = try ss.encryptAndHash(plaintext: Data())
        var out = Data()
        out.append(e.publicKey)
        out.append(payload)
        return out
    }

    public func readMessage1(_ msg: Data) throws {
        let msg = Data(msg) // normalize index base defensively
        isInitiator = false
        let re = Data(msg.prefix(dhLen))
        remoteEphemeral = re
        ss.mixHash(data: re)
        _ = try ss.decryptAndHash(ciphertext: Data(msg.suffix(from: dhLen)))
    }

    // <- e, ee, s, es
    public func writeMessage2() throws -> Data {
        let e = NoisePrimitives.generateX25519KeyPair()
        localEphemeral = e
        ss.mixHash(data: e.publicKey)
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: e.privateKey, publicKey: remoteEphemeral!)) // ee
        let encryptedStatic = try ss.encryptAndHash(plaintext: localStatic.publicKey) // s
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localStatic.privateKey, publicKey: remoteEphemeral!)) // es
        let payload = try ss.encryptAndHash(plaintext: Data())
        var out = Data()
        out.append(e.publicKey)
        out.append(encryptedStatic)
        out.append(payload)
        return out
    }

    public func readMessage2(_ msg: Data) throws {
        let msg = Data(msg) // normalize index base defensively
        var offset = 0
        let re = Data(msg[offset..<(offset + dhLen)]); offset += dhLen
        remoteEphemeral = re
        ss.mixHash(data: re)
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localEphemeral!.privateKey, publicKey: re)) // ee
        let encryptedStaticLen = dhLen + 16
        let encryptedStatic = Data(msg[offset..<(offset + encryptedStaticLen)]); offset += encryptedStaticLen
        let rs = try ss.decryptAndHash(ciphertext: encryptedStatic) // s
        remoteStatic = rs
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localEphemeral!.privateKey, publicKey: rs)) // es
        _ = try ss.decryptAndHash(ciphertext: Data(msg[offset..<msg.count]))
    }

    // -> s, se
    public func writeMessage3() throws -> Data {
        let encryptedStatic = try ss.encryptAndHash(plaintext: localStatic.publicKey) // s
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localStatic.privateKey, publicKey: remoteEphemeral!)) // se
        let payload = try ss.encryptAndHash(plaintext: Data())
        var out = Data()
        out.append(encryptedStatic)
        out.append(payload)
        return out
    }

    public func readMessage3(_ msg: Data) throws {
        let msg = Data(msg) // normalize index base defensively
        var offset = 0
        let encryptedStaticLen = dhLen + 16
        let encryptedStatic = Data(msg[offset..<(offset + encryptedStaticLen)]); offset += encryptedStaticLen
        let rs = try ss.decryptAndHash(ciphertext: encryptedStatic) // s
        remoteStatic = rs
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localEphemeral!.privateKey, publicKey: rs)) // se
        _ = try ss.decryptAndHash(ciphertext: Data(msg[offset..<msg.count]))
    }

    /// Returns (sendKey, receiveKey) for this party, from this party's point of view.
    public func split() -> (Data, Data) {
        let (k1, k2) = ss.split()
        return isInitiator == true ? (k1, k2) : (k2, k1)
    }
}

/// `Noise_X_25519_ChaChaPoly_SHA256`: one-way, recipient's static key known in advance.
public final class NoiseXSession {
    private let localStatic: X25519KeyPair
    private let remoteStaticPublicKey: Data
    private let ss = SymmetricState()

    public init(localStatic: X25519KeyPair, remoteStaticPublicKey: Data) {
        self.localStatic = localStatic
        self.remoteStaticPublicKey = remoteStaticPublicKey
        ss.initializeSymmetric(protocolName: "Noise_X_25519_ChaChaPoly_SHA256".data(using: .utf8)!)
    }

    // -> e, es, s, ss
    public func writeMessage(payload: Data) throws -> Data {
        let e = NoisePrimitives.generateX25519KeyPair()
        ss.mixHash(data: e.publicKey)
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: e.privateKey, publicKey: remoteStaticPublicKey)) // es
        let encryptedStatic = try ss.encryptAndHash(plaintext: localStatic.publicKey) // s
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localStatic.privateKey, publicKey: remoteStaticPublicKey)) // ss
        let encryptedPayload = try ss.encryptAndHash(plaintext: payload)
        var out = Data()
        out.append(e.publicKey)
        out.append(encryptedStatic)
        out.append(encryptedPayload)
        return out
    }

    public static func readMessage(localStatic: X25519KeyPair, msg: Data) throws -> Data {
        let msg = Data(msg) // normalize index base defensively
        let ss = SymmetricState()
        ss.initializeSymmetric(protocolName: "Noise_X_25519_ChaChaPoly_SHA256".data(using: .utf8)!)
        var offset = 0
        let re = Data(msg[offset..<(offset + dhLen)]); offset += dhLen
        ss.mixHash(data: re)
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localStatic.privateKey, publicKey: re)) // es
        let encryptedStaticLen = dhLen + 16
        let encryptedStatic = Data(msg[offset..<(offset + encryptedStaticLen)]); offset += encryptedStaticLen
        let rs = try ss.decryptAndHash(ciphertext: encryptedStatic) // s
        ss.mixKey(inputKeyMaterial: try NoisePrimitives.x25519(privateKey: localStatic.privateKey, publicKey: rs)) // ss
        return try ss.decryptAndHash(ciphertext: Data(msg[offset..<msg.count]))
    }
}
