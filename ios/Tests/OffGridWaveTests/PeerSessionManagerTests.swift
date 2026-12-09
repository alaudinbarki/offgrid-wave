import XCTest
@testable import OffGridWave

final class PeerSessionManagerTests: XCTestCase {

    func testTwoPeersCompleteAHandshakeAndCanExchangeEncryptedDataInBothDirections() throws {
        let alice = PeerSessionManager(localStatic: NoisePrimitives.generateX25519KeyPair())
        let bob = PeerSessionManager(localStatic: NoisePrimitives.generateX25519KeyPair())

        let msg1 = try alice.initiateHandshake(peerId: "bob")
        let msg2 = try bob.onHandshakeMessage(peerId: "alice", message: msg1)!
        let msg3 = try alice.onHandshakeMessage(peerId: "bob", message: msg2)!
        let mustBeNil = try bob.onHandshakeMessage(peerId: "alice", message: msg3)

        XCTAssertNil(mustBeNil)
        XCTAssertTrue(alice.isEstablished(peerId: "bob"))
        XCTAssertTrue(bob.isEstablished(peerId: "alice"))

        let fromAlice = try alice.encryptData(peerId: "bob", plaintext: Data("hello bob".utf8))!
        XCTAssertEqual(try bob.decryptData(peerId: "alice", ciphertext: fromAlice), Data("hello bob".utf8))

        let fromBob = try bob.encryptData(peerId: "alice", plaintext: Data("hello alice".utf8))!
        XCTAssertEqual(try alice.decryptData(peerId: "bob", ciphertext: fromBob), Data("hello alice".utf8))
    }

    func testEncryptDataReturnsNilBeforeTheHandshakeWithThatPeerHasCompleted() throws {
        let alice = PeerSessionManager(localStatic: NoisePrimitives.generateX25519KeyPair())
        XCTAssertNil(try alice.encryptData(peerId: "bob", plaintext: Data("too early".utf8)))
    }

    func testDecryptDataReturnsNilForAPeerWithNoEstablishedSession() throws {
        let alice = PeerSessionManager(localStatic: NoisePrimitives.generateX25519KeyPair())
        XCTAssertNil(try alice.decryptData(peerId: "stranger", ciphertext: Data([1, 2, 3])))
    }

    func testSuccessiveMessagesFromTheSameEstablishedSessionUseDistinctNoncesSoCiphertextsDiffer() throws {
        let alice = PeerSessionManager(localStatic: NoisePrimitives.generateX25519KeyPair())
        let bob = PeerSessionManager(localStatic: NoisePrimitives.generateX25519KeyPair())
        let msg1 = try alice.initiateHandshake(peerId: "bob")
        let msg2 = try bob.onHandshakeMessage(peerId: "alice", message: msg1)!
        let msg3 = try alice.onHandshakeMessage(peerId: "bob", message: msg2)!
        _ = try bob.onHandshakeMessage(peerId: "alice", message: msg3)

        let first = try alice.encryptData(peerId: "bob", plaintext: Data("same plaintext".utf8))!
        let second = try alice.encryptData(peerId: "bob", plaintext: Data("same plaintext".utf8))!
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(try bob.decryptData(peerId: "alice", ciphertext: first), Data("same plaintext".utf8))
        XCTAssertEqual(try bob.decryptData(peerId: "alice", ciphertext: second), Data("same plaintext".utf8))
    }
}
