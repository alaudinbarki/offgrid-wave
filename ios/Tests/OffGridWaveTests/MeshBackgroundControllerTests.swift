import XCTest
@testable import OffGridWave

/// In-memory fake of `Transport`, keyed by peerId, so two controllers can
/// exchange envelopes directly without any real radio — this is what makes
/// `MeshBackgroundController`'s wiring (handshake → data → ack → delivery
/// status, and SOS) genuinely unit-testable despite depending on a
/// transport.
private final class FakeTransport: Transport {
    var onEnvelopeReceived: (MessageEnvelope) -> Void = { _ in }
    var onPeerDiscovered: (String) -> Void = { _ in }
    var peer: FakeTransport?
    var sent: [MessageEnvelope] = []

    func start() {}
    func stop() {}

    func send(peerId: String, envelope: MessageEnvelope) {
        sent.append(envelope)
        peer?.onEnvelopeReceived(envelope)
    }
}

final class MeshBackgroundControllerTests: XCTestCase {

    private func makeController(transport: FakeTransport, in directory: URL) -> MeshBackgroundController {
        MeshBackgroundController(pendingStoreDirectory: directory, bleTransport: transport)
    }

    private func tempDir() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testSendingADirectMessageAfterHandshakeDeliversItDecryptedAndSendsAnAckBack() throws {
        let transportA = FakeTransport()
        let transportB = FakeTransport()
        transportA.peer = transportB
        transportB.peer = transportA

        let alice = makeController(transport: transportA, in: tempDir())
        let bob = makeController(transport: transportB, in: tempDir())

        var bobReceived: Data?
        bob.onDecryptedMessage = { _, plaintext in bobReceived = plaintext }

        // Alice initiates a handshake (peerId "bob" is just her transport-level label for the
        // fake link; the Noise session itself is keyed by bob's real identity key, below).
        try alice.sendDirectMessage(peerId: "bob", recipientStaticKey: bob.localPublicKey, plaintext: Data("hello bob".utf8))
        // Handshake now established on both sides (3-message XX exchange completed synchronously
        // through the fake transport's direct callback chain); retry the real send.
        try alice.sendDirectMessage(peerId: "bob", recipientStaticKey: bob.localPublicKey, plaintext: Data("hello bob".utf8))

        XCTAssertEqual(bobReceived, Data("hello bob".utf8))

        // Bob must have sent an ACK back for the DATA envelope he received.
        XCTAssertTrue(transportB.sent.contains { $0.type == .ack })
    }

    func testAnAckReceivedForASentMessageMarksItDelivered() throws {
        let transportA = FakeTransport()
        let transportB = FakeTransport()
        transportA.peer = transportB
        transportB.peer = transportA

        let alice = makeController(transport: transportA, in: tempDir())
        let bob = makeController(transport: transportB, in: tempDir())
        bob.onDecryptedMessage = { _, _ in }

        try alice.sendDirectMessage(peerId: "bob", recipientStaticKey: bob.localPublicKey, plaintext: Data("hi".utf8))
        try alice.sendDirectMessage(peerId: "bob", recipientStaticKey: bob.localPublicKey, plaintext: Data("hi".utf8))
        let sentEnvelopeId = try XCTUnwrap(alice.lastSentDataEnvelopeId)

        XCTAssertEqual(alice.deliveryStatus(for: sentEnvelopeId), .delivered)
    }

    func testSendSosStartsTheBeaconAndTransmitsAnSosEnvelope() {
        let transport = FakeTransport()
        let controller = makeController(transport: transport, in: tempDir())
        controller.sendSos(location: (1.0, 2.0))
        XCTAssertTrue(transport.sent.contains { $0.type == .sos })
    }

    func testReceivingAnSosEnvelopeInvokesOnSosReceived() {
        let transportA = FakeTransport()
        let transportB = FakeTransport()
        transportA.peer = transportB
        transportB.peer = transportA

        let alice = makeController(transport: transportA, in: tempDir())
        let bob = makeController(transport: transportB, in: tempDir())

        var sosFrom: Data?
        var sosPayload: Data?
        bob.onSosReceived = { senderId, payload in
            sosFrom = senderId
            sosPayload = payload
        }

        alice.sendSos(location: (3.0, 4.0))

        XCTAssertNotNil(sosFrom)
        XCTAssertEqual(sosPayload, Data("3.0,4.0".utf8))
    }
}
