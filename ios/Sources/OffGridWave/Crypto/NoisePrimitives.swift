import CryptoKit
import Foundation

public struct X25519KeyPair {
    public let publicKey: Data
    public let privateKey: Data

    public init(publicKey: Data, privateKey: Data) {
        self.publicKey = publicKey
        self.privateKey = privateKey
    }
}

public enum CryptoPrimitivesError: Error {
    case invalidKeyLength
    case authenticationFailed
}

/// Wraps CryptoKit for the same three primitives OffGrid Pulse/Reach wrap
/// BouncyCastle for: X25519 ECDH, ChaCha20-Poly1305 AEAD, HKDF-SHA256.
/// `chaCha20Poly1305Encrypt`'s output and `chaCha20Poly1305Decrypt`'s input
/// are `ciphertext || 16-byte tag`, matching the BouncyCastle/Android side's
/// wire format exactly (CryptoKit keeps them separate internally; this
/// wrapper concatenates/splits them so both platforms agree on the bytes
/// that actually go over the wire).
public enum NoisePrimitives {
    public static func generateX25519KeyPair() -> X25519KeyPair {
        let priv = Curve25519.KeyAgreement.PrivateKey()
        return X25519KeyPair(publicKey: priv.publicKey.rawRepresentation, privateKey: priv.rawRepresentation)
    }

    public static func x25519(privateKey: Data, publicKey: Data) throws -> Data {
        let priv = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privateKey)
        let pub = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: publicKey)
        let shared = try priv.sharedSecretFromKeyAgreement(with: pub)
        return shared.withUnsafeBytes { Data($0) }
    }

    public static func chaCha20Poly1305Encrypt(key: Data, nonce: Data, plaintext: Data, aad: Data) throws -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let nonceValue = try ChaChaPoly.Nonce(data: nonce)
        let sealed = try ChaChaPoly.seal(plaintext, using: symmetricKey, nonce: nonceValue, authenticating: aad)
        // `sealed.ciphertext`/`sealed.tag` are Data slices with non-zero-based
        // indices (into CryptoKit's internal nonce+ciphertext+tag buffer); the
        // `+` operator does not renormalize that, so appending into a fresh
        // Data() (which does start at index 0) is required, not optional —
        // using `+` here crashed with an illegal-instruction trap the moment
        // the result was later indexed with a literal `[0]`.
        var combined = Data()
        combined.append(sealed.ciphertext)
        combined.append(sealed.tag)
        return combined
    }

    public static func chaCha20Poly1305Decrypt(key: Data, nonce: Data, ciphertext: Data, aad: Data) throws -> Data {
        guard ciphertext.count >= 16 else { throw CryptoPrimitivesError.authenticationFailed }
        let symmetricKey = SymmetricKey(data: key)
        let nonceValue = try ChaChaPoly.Nonce(data: nonce)
        // Same index-normalization requirement as above: wrap each slice in
        // a fresh Data(...) rather than passing the raw suffix/prefix slice on.
        let tag = Data(ciphertext.suffix(16))
        let actualCiphertext = Data(ciphertext.prefix(ciphertext.count - 16))
        let sealedBox = try ChaChaPoly.SealedBox(nonce: nonceValue, ciphertext: actualCiphertext, tag: tag)
        return try ChaChaPoly.open(sealedBox, using: symmetricKey, authenticating: aad)
    }

    public static func hkdfSha256(ikm: Data, salt: Data, info: Data, outputLength: Int) -> Data {
        let derived = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: ikm),
            salt: salt,
            info: info,
            outputByteCount: outputLength,
        )
        return derived.withUnsafeBytes { Data($0) }
    }

    public static func sha256(_ data: Data) -> Data {
        Data(SHA256.hash(data: data))
    }
}
