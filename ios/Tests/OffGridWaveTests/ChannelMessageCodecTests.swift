import XCTest
@testable import OffGridWave

final class ChannelMessageCodecTests: XCTestCase {
    func testMessageEncryptedWithAChannelKeyDecryptsBackToTheOriginalPlaintextWithThatSameKey() {
        let key = ChannelKeyDerivation.deriveKey("flood-relief-zone-4")
        let plaintext = Data("water is out on 5th street".utf8)
        let ciphertext = ChannelMessageCodec.encrypt(key, plaintext)
        XCTAssertEqual(ChannelMessageCodec.decrypt(key, ciphertext), plaintext)
    }

    func testAPeerWithTheWrongChannelKeyCannotDecryptTheMessage() {
        let key = ChannelKeyDerivation.deriveKey("zone-4")
        let wrongKey = ChannelKeyDerivation.deriveKey("zone-5")
        let ciphertext = ChannelMessageCodec.encrypt(key, Data("hello".utf8))
        XCTAssertNil(ChannelMessageCodec.decrypt(wrongKey, ciphertext))
    }

    func testEncryptingTheSamePlaintextTwiceProducesDifferentCiphertexts() {
        let key = ChannelKeyDerivation.deriveKey("zone-4")
        let first = ChannelMessageCodec.encrypt(key, Data("same text".utf8))
        let second = ChannelMessageCodec.encrypt(key, Data("same text".utf8))
        XCTAssertNotEqual(first, second)
    }
}
