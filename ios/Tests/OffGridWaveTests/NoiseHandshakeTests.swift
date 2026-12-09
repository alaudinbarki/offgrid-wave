import XCTest
@testable import OffGridWave

final class NoiseHandshakeTests: XCTestCase {

    func testNoiseXXTwoSessionsCompleteHandshakeAndAgreeOnKeys() throws {
        let alice = NoiseXXSession(localStatic: NoisePrimitives.generateX25519KeyPair())
        let bob = NoiseXXSession(localStatic: NoisePrimitives.generateX25519KeyPair())

        try bob.readMessage1(alice.writeMessage1())
        try alice.readMessage2(bob.writeMessage2())
        try bob.readMessage3(alice.writeMessage3())

        let (aliceSend, aliceReceive) = alice.split()
        let (bobSend, bobReceive) = bob.split()
        XCTAssertEqual(aliceSend, bobReceive)
        XCTAssertEqual(aliceReceive, bobSend)
    }

    func testNoiseXXBothSidesLearnEachOthersTrueStaticKey() throws {
        let aliceStatic = NoisePrimitives.generateX25519KeyPair()
        let bobStatic = NoisePrimitives.generateX25519KeyPair()
        let alice = NoiseXXSession(localStatic: aliceStatic)
        let bob = NoiseXXSession(localStatic: bobStatic)

        try bob.readMessage1(alice.writeMessage1())
        try alice.readMessage2(bob.writeMessage2())
        try bob.readMessage3(alice.writeMessage3())

        XCTAssertEqual(try alice.remoteStaticKey(), bobStatic.publicKey)
        XCTAssertEqual(try bob.remoteStaticKey(), aliceStatic.publicKey)
    }

    func testNoiseXOneWayMessageDecryptsToOriginalPayloadWithTheRightRecipientKey() throws {
        let sender = NoisePrimitives.generateX25519KeyPair()
        let recipient = NoisePrimitives.generateX25519KeyPair()
        let session = NoiseXSession(localStatic: sender, remoteStaticPublicKey: recipient.publicKey)
        let payload = "stored for later".data(using: .utf8)!

        let message = try session.writeMessage(payload: payload)
        let decrypted = try NoiseXSession.readMessage(localStatic: recipient, msg: message)

        XCTAssertEqual(decrypted, payload)
    }

    func testNoiseXMessageCannotBeReadWithTheWrongRecipientKey() throws {
        let sender = NoisePrimitives.generateX25519KeyPair()
        let recipient = NoisePrimitives.generateX25519KeyPair()
        let wrongKey = NoisePrimitives.generateX25519KeyPair()
        let session = NoiseXSession(localStatic: sender, remoteStaticPublicKey: recipient.publicKey)

        let message = try session.writeMessage(payload: "secret".data(using: .utf8)!)

        XCTAssertThrowsError(try NoiseXSession.readMessage(localStatic: wrongKey, msg: message))
    }
}
