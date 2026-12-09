import XCTest
@testable import OffGridWave

private func hex(_ s: String) -> Data {
    var data = Data()
    var index = s.startIndex
    while index < s.endIndex {
        let next = s.index(index, offsetBy: 2)
        data.append(UInt8(s[index..<next], radix: 16)!)
        index = next
    }
    return data
}

private extension Data {
    var hexString: String { map { String(format: "%02x", $0) }.joined() }
}

/// Verifies against the exact fixed vectors in docs/WIRE_FORMAT.md, the same
/// ones the Android (Kotlin/BouncyCastle) side's CryptoPrimitivesTest checks.
final class NoisePrimitivesTests: XCTestCase {

    func testX25519MatchesTheSharedWireFormatVector() throws {
        let priv = hex("a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4")
        let pub = hex("e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c")
        let expected = hex("c3da55379de9c6908e94ea4df28d084f32eccf03491c71f754b4075577a28552")
        let shared = try NoisePrimitives.x25519(privateKey: priv, publicKey: pub)
        XCTAssertEqual(shared.hexString, expected.hexString)
    }

    func testChaCha20Poly1305MatchesTheSharedWireFormatVector() throws {
        let key = hex("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f")
        let nonce = hex("000000000000000000000000")
        let aad = "header".data(using: .utf8)!
        let plaintext = "hello mesh".data(using: .utf8)!
        let expected = hex("70dd2e5dc2c6cbb46009fe73707f0ed02a323aff96533e935cf3")
        let ciphertext = try NoisePrimitives.chaCha20Poly1305Encrypt(key: key, nonce: nonce, plaintext: plaintext, aad: aad)
        XCTAssertEqual(ciphertext.hexString, expected.hexString)
    }

    func testChaCha20Poly1305RoundTripDecryptsToOriginalPlaintext() throws {
        let key = Data((0..<32).map { UInt8($0) })
        let nonce = Data(repeating: 0, count: 12)
        let aad = "header".data(using: .utf8)!
        let plaintext = "hello mesh".data(using: .utf8)!
        let ciphertext = try NoisePrimitives.chaCha20Poly1305Encrypt(key: key, nonce: nonce, plaintext: plaintext, aad: aad)
        let decrypted = try NoisePrimitives.chaCha20Poly1305Decrypt(key: key, nonce: nonce, ciphertext: ciphertext, aad: aad)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testChaCha20Poly1305DecryptThrowsOnTamperedCiphertext() throws {
        let key = Data((0..<32).map { UInt8($0) })
        let nonce = Data(repeating: 0, count: 12)
        var ciphertext = try NoisePrimitives.chaCha20Poly1305Encrypt(key: key, nonce: nonce, plaintext: "hi".data(using: .utf8)!, aad: Data())
        ciphertext[0] ^= 0xFF
        XCTAssertThrowsError(try NoisePrimitives.chaCha20Poly1305Decrypt(key: key, nonce: nonce, ciphertext: ciphertext, aad: Data()))
    }

    func testHkdfSha256MatchesTheSharedWireFormatVector() {
        let ikm = "test-ikm".data(using: .utf8)!
        let salt = "test-salt".data(using: .utf8)!
        let expected = hex("ce6b96dec6043556e46c884b4bb993ebfbc7752485b47edc8140334974856d68")
        let output = NoisePrimitives.hkdfSha256(ikm: ikm, salt: salt, info: Data(), outputLength: 32)
        XCTAssertEqual(output.hexString, expected.hexString)
    }
}
