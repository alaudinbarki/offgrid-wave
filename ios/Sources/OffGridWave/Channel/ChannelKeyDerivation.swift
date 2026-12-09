import Foundation

/// Derives a channel's symmetric key from its name/passphrase alone — there's
/// no central directory to manage membership any other way.
public enum ChannelKeyDerivation {
    private static let salt = Data("disastermesh-channel-v1".utf8)

    public static func deriveKey(_ channelName: String) -> Data {
        NoisePrimitives.hkdfSha256(ikm: Data(channelName.utf8), salt: salt, info: Data(), outputLength: 32)
    }
}
