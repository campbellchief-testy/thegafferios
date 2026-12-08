#if DEBUG && (targetEnvironment(simulator) || GAFFER_FIXTURE_TEST)
import Foundation
import Security

public enum NativeFixtureFailure: String, Error { case configurationRejected = "fixture_configuration_rejected", signingFailed = "fixture_signing_failed" }

// The test flag is used only by the standalone crypto test host; the app factory is simulator-only.
struct NativeSignedFixtureConfiguration: CustomStringConvertible, CustomDebugStringConvertible {
    static let mode = "signed-loopback-v1"
    static let subject = "native.fixture.player"
    static let kid = "fixtureAppleRSA"
    static let audience = "uk.co.thegafferfootballgame.preview"
    let privateDER: Data
    var description: String { "NativeSignedFixtureConfiguration(redacted)" }
    var debugDescription: String { description }
    static func parse(environment: [String: String], configuration: SessionConfiguration, bundleID: String?) throws -> Self? {
        let names = ["GAFFER_NATIVE_APPLE_FIXTURE_MODE", "GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER", "GAFFER_NATIVE_APPLE_FIXTURE_SUBJECT", "GAFFER_NATIVE_APPLE_FIXTURE_KID"]
        guard names.contains(where: { environment[$0] != nil }) else { return nil }
        guard configuration.allowsInsecureLoopback, configuration.applicationBase.scheme == "http",
              ["127.0.0.1", "localhost", "::1"].contains(configuration.applicationBase.host?.lowercased() ?? ""),
              configuration.applicationBase.port != nil, configuration.applicationBase.path == "/",
              configuration.appleClientID == audience, bundleID == audience,
              environment[names[0]] == mode, environment[names[2]] == subject, environment[names[3]] == kid,
              let encoded = environment[names[1]], encoded.utf8.count <= 8192,
              let der = Data(base64Encoded: encoded), der.count >= 512, der.count <= 4096,
              der.base64EncodedString() == encoded else { throw NativeFixtureFailure.configurationRejected }
        return Self(privateDER: der)
    }
}

final class NativeFixtureRSASigner: CustomStringConvertible, CustomDebugStringConvertible {
    private let key: SecKey
    var description: String { "NativeFixtureRSASigner(redacted)" }
    var debugDescription: String { description }
    init(der: Data) throws {
        let attributes: [String: Any] = [kSecAttrKeyType as String: kSecAttrKeyTypeRSA, kSecAttrKeyClass as String: kSecAttrKeyClassPrivate, kSecAttrKeySizeInBits as String: 2048]
        guard der.count >= 512, der.count <= 4096,
              let key = SecKeyCreateWithData(der as CFData, attributes as CFDictionary, nil),
              let actual = SecKeyCopyAttributes(key) as? [String: Any], actual[kSecAttrKeySizeInBits as String] as? Int == 2048,
              SecKeyIsAlgorithmSupported(key, .sign, .rsaSignatureMessagePKCS1v15SHA256),
              let exported = SecKeyCopyExternalRepresentation(key, nil) as Data?, exported == der else { throw NativeFixtureFailure.configurationRejected }
        self.key = key
    }
    func credential(challenge: AppleChallenge, now: Date) throws -> AppleCredential {
        try challenge.requireLive(at: now)
        let seconds = now.timeIntervalSince1970.rounded(.down)
        guard seconds.isFinite, seconds > 0, seconds <= 9_007_199_254_740_000 else { throw NativeFixtureFailure.signingFailed }
        let issued = Int64(seconds)
        let header: [String: Any] = ["alg": "RS256", "kid": NativeSignedFixtureConfiguration.kid]
        let claims: [String: Any] = ["iss": "https://appleid.apple.com", "aud": NativeSignedFixtureConfiguration.audience,
                                     "sub": NativeSignedFixtureConfiguration.subject, "nonce": challenge.requestNonceSHA256,
                                     "iat": issued, "exp": issued + 120]
        let encodedHeader = Self.base64url(try JSONSerialization.data(withJSONObject: header, options: [.sortedKeys, .withoutEscapingSlashes]))
        let encodedClaims = Self.base64url(try JSONSerialization.data(withJSONObject: claims, options: [.sortedKeys, .withoutEscapingSlashes]))
        let message = encodedHeader + "." + encodedClaims
        guard let signature = SecKeyCreateSignature(key, .rsaSignatureMessagePKCS1v15SHA256, Data(message.utf8) as CFData, nil) as Data? else { throw NativeFixtureFailure.signingFailed }
        let token = Data((message + "." + Self.base64url(signature)).utf8)
        guard token.count <= 1024 else { throw NativeFixtureFailure.signingFailed }
        // Only the separately marked backend fixture accepts this self-contained one-use test code.
        return try AppleCredential(state: challenge.state, identityToken: token, authorizationCode: token)
    }
    private static func base64url(_ data: Data) -> String { data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
}
#endif
