import Foundation

/// Manages a `Noise_XX` session per directly-connected peer (keyed by that
/// peer's transport-level id), driving the handshake message-by-message and
/// encrypting/decrypting application data once it completes.
///
/// Scope: one session per direct neighbor. A multi-hop end-to-end session
/// between two devices that are never directly connected (going through
/// mesh relays) is a larger feature this does not attempt — relays here
/// only ever forward DATA payloads they cannot decrypt (see
/// `MeshRouter`/`MessageEnvelope.recipientId`); they never participate in
/// someone else's handshake.
public final class PeerSessionManager {
    private final class EstablishedSession {
        let sendKey: Data
        let receiveKey: Data
        var sendCounter: Int64 = 0
        var receiveCounter: Int64 = 0
        init(sendKey: Data, receiveKey: Data) {
            self.sendKey = sendKey
            self.receiveKey = receiveKey
        }
    }

    private enum SessionState {
        case awaitingMessage2(NoiseXXSession)
        case awaitingMessage3(NoiseXXSession)
        case established(EstablishedSession)
    }

    private let localStatic: X25519KeyPair
    private var sessions: [String: SessionState] = [:]

    public init(localStatic: X25519KeyPair) {
        self.localStatic = localStatic
    }

    /// Starts a handshake as initiator; returns the message-1 bytes to send to `peerId`.
    public func initiateHandshake(peerId: String) throws -> Data {
        let session = NoiseXXSession(localStatic: localStatic)
        let message1 = try session.writeMessage1()
        sessions[peerId] = .awaitingMessage2(session)
        return message1
    }

    /// Feeds one incoming handshake message from `peerId`. Returns the next
    /// message to send back, or `nil` once the handshake is complete and
    /// there is nothing more for this side to send.
    public func onHandshakeMessage(peerId: String, message: Data) throws -> Data? {
        switch sessions[peerId] {
        case .none:
            let session = NoiseXXSession(localStatic: localStatic)
            try session.readMessage1(message)
            let message2 = try session.writeMessage2()
            sessions[peerId] = .awaitingMessage3(session)
            return message2
        case .awaitingMessage2(let session):
            try session.readMessage2(message)
            let message3 = try session.writeMessage3()
            let (sendKey, receiveKey) = session.split()
            sessions[peerId] = .established(EstablishedSession(sendKey: sendKey, receiveKey: receiveKey))
            return message3
        case .awaitingMessage3(let session):
            try session.readMessage3(message)
            let (sendKey, receiveKey) = session.split()
            sessions[peerId] = .established(EstablishedSession(sendKey: sendKey, receiveKey: receiveKey))
            return nil
        case .established:
            return nil
        }
    }

    public func isEstablished(peerId: String) -> Bool {
        if case .established = sessions[peerId] { return true }
        return false
    }

    public func encryptData(peerId: String, plaintext: Data) throws -> Data? {
        guard case .established(let state) = sessions[peerId] else { return nil }
        let nonce = counterNonce(state.sendCounter)
        state.sendCounter += 1
        return try NoisePrimitives.chaCha20Poly1305Encrypt(key: state.sendKey, nonce: nonce, plaintext: plaintext, aad: Data())
    }

    public func decryptData(peerId: String, ciphertext: Data) throws -> Data? {
        guard case .established(let state) = sessions[peerId] else { return nil }
        let nonce = counterNonce(state.receiveCounter)
        guard let plaintext = try? NoisePrimitives.chaCha20Poly1305Decrypt(key: state.receiveKey, nonce: nonce, ciphertext: ciphertext, aad: Data()) else {
            return nil
        }
        state.receiveCounter += 1
        return plaintext
    }

    private func counterNonce(_ counter: Int64) -> Data {
        var bytes = Data(count: 12)
        for i in 0..<8 {
            bytes[4 + i] = UInt8((counter >> (8 * i)) & 0xFF)
        }
        return bytes
    }
}
