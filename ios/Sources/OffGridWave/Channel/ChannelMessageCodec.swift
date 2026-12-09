import Foundation
import Security

/// Encrypts/decrypts a channel broadcast's payload with the channel's own
/// symmetric key (from `ChannelKeyDerivation`) — no handshake needed, since
/// every member already derives the same key from the channel name.
///
/// Wire layout: nonce(12) | ciphertext+tag(variable). A fresh random nonce
/// per message means never reusing a nonce under the same key without
/// tracking per-sender state, at the cost of carrying 12 extra bytes.
public enum ChannelMessageCodec {
    private static let nonceLength = 12

    public static func encrypt(_ channelKey: Data, _ plaintext: Data) -> Data {
        var nonceBytes = Data(count: nonceLength)
        _ = nonceBytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, nonceLength, $0.baseAddress!) }
        let ciphertext = try! NoisePrimitives.chaCha20Poly1305Encrypt(key: channelKey, nonce: nonceBytes, plaintext: plaintext, aad: Data())
        var out = Data()
        out.append(nonceBytes)
        out.append(ciphertext)
        return out
    }

    /// Returns the decrypted plaintext, or `nil` if `channelKey` is wrong (auth tag fails).
    public static func decrypt(_ channelKey: Data, _ encoded: Data) -> Data? {
        let encoded = Data(encoded) // normalize index base defensively
        guard encoded.count >= nonceLength else { return nil }
        let nonce = Data(encoded.prefix(nonceLength))
        let ciphertext = Data(encoded.suffix(from: nonceLength))
        return try? NoisePrimitives.chaCha20Poly1305Decrypt(key: channelKey, nonce: nonce, ciphertext: ciphertext, aad: Data())
    }
}
