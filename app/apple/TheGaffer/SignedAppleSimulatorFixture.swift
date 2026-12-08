#if DEBUG && targetEnvironment(simulator)
import Foundation

@MainActor final class SignedAppleSimulatorFixture: NativeAppleAuthorizing {
    static let label = "SIMULATED APPLE PROVIDER — no Apple Account"
    private let signer: NativeFixtureRSASigner
    var isPresenting: Bool { false }
    private init(configuration: NativeSignedFixtureConfiguration) throws { signer = try NativeFixtureRSASigner(der: configuration.privateDER) }
    static func configured(environment: [String: String], configuration: SessionConfiguration, bundleID: String?) throws -> SignedAppleSimulatorFixture? {
        guard let parsed = try NativeSignedFixtureConfiguration.parse(environment: environment, configuration: configuration, bundleID: bundleID) else { return nil }
        return try Self(configuration: parsed)
    }
    func authorize(challenge: AppleChallenge) async throws -> NativeAppleAuthorization {
        guard !Task.isCancelled else { throw AppleDriverFailure.cancelled }
        let credential = try signer.credential(challenge: challenge, now: Date())
        return try NativeAppleAuthorization(credential: credential, userID: NativeSignedFixtureConfiguration.subject)
    }
    func credentialState(userID: String) async throws -> NativeAppleCredentialState {
        guard !Task.isCancelled else { throw AppleDriverFailure.cancelled }
        return userID == NativeSignedFixtureConfiguration.subject ? .authorized : .notFound
    }
    func cancel() { /* No system dialog or detached task exists in this explicitly simulated authorizer. */ }
}
#endif
