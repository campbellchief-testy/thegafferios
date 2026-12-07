import Foundation

public struct NativeAppleAuthorization: CustomStringConvertible, CustomDebugStringConvertible {
    public let credential: AppleCredential
    let userID: String
    public init(credential: AppleCredential, userID: String) throws {
        guard !userID.isEmpty, userID.utf8.count <= 255, !userID.unicodeScalars.contains(where: { $0.value < 32 || $0.value == 127 }) else { throw AppleAuthFailure.invalidCredential }
        self.credential = credential; self.userID = userID
    }
    public var description: String { "NativeAppleAuthorization(redacted)" }
    public var debugDescription: String { description }
}
@MainActor public protocol NativeAppleAuthorizing {
    var isPresenting: Bool { get }
    func authorize(challenge: AppleChallenge) async throws -> NativeAppleAuthorization
    func cancel()
}
public enum NativeAppleCredentialState { case authorized, revoked, notFound, transferred, unknown }
public enum NativeAppleSceneEvent {
    case active, inactive, background, lost
    public func invalidates(systemAuthorizationPresented: Bool) -> Bool {
        switch self {
        case .active: return false
        case .inactive: return !systemAuthorizationPresented
        case .background, .lost: return true
        }
    }
}

@MainActor public final class NativeAppleSessionDriver: AppleAuthDriver {
    private let broker: NativeSessionBroker
    private let authorizer: NativeAppleAuthorizing
    private let presentationIsCurrent: () -> Bool
    private let context: AppleAuthContext
    private var expectedEpoch: Int
    private var verifiedAccount: VerifiedAccount?
    private var userID: String?
    public init(broker: NativeSessionBroker, authorizer: NativeAppleAuthorizing, status: NativeSessionStatus,
                clientID: String, scene: UUID, presentationIsCurrent: @escaping () -> Bool) throws {
        guard status.account == nil, !status.busy, !status.uncertainAuthentication else { throw AppleDriverFailure.beforeDispatch }
        self.broker = broker; self.authorizer = authorizer; self.presentationIsCurrent = presentationIsCurrent
        context = try AppleAuthContext(server: status.server, clientID: clientID, epoch: status.epoch, scene: scene)
        expectedEpoch = status.epoch
    }
    public func currentContext() async throws -> AppleAuthContext {
        guard presentationIsCurrent() else { throw AppleDriverFailure.cancelled }
        let current = await broker.status()
        guard presentationIsCurrent(), current.server == context.server, current.epoch == expectedEpoch,
              current.account?.id == verifiedAccount?.id, !current.uncertainAuthentication else { throw AppleAuthFailure.contextChanged }
        return context
    }
    public func isSignedOut() async throws -> Bool { let status = await broker.status(); return status.account == nil && !status.uncertainAuthentication }
    public func challenge(context: AppleAuthContext) async throws -> AppleChallenge {
        _ = try await currentContext()
        let configuration = await broker.configuration
        guard context == self.context, configuration.appleClientID == context.clientID else { throw AppleDriverFailure.beforeDispatch }
        let before = expectedEpoch
        let bootstrap = try await broker.perform(.bootstrap)
        guard presentationIsCurrent(), bootstrap.status == 200, bootstrap.epoch == before + 1 else { throw AppleDriverFailure.beforeDispatch }
        expectedEpoch = bootstrap.epoch
        _ = try await currentContext()
        return try await broker.prepareNativeApple(expectedEpoch: expectedEpoch)
    }
    public func authorize(challenge: AppleChallenge, context: AppleAuthContext) async throws -> AppleCredential {
        _ = try await currentContext()
        guard context == self.context else { throw AppleDriverFailure.beforeDispatch }
        let authorization = try await authorizer.authorize(challenge: challenge)
        _ = try await currentContext()
        userID = authorization.userID
        return authorization.credential
    }
    public func exchange(challenge: AppleChallenge, credential: AppleCredential, context: AppleAuthContext) async throws -> AppleExchange {
        _ = try await currentContext()
        guard context == self.context, userID != nil else { throw AppleDriverFailure.beforeDispatch }
        let before = expectedEpoch
        do {
            let verified = try await broker.signInWithApple(challengeID: challenge.id, credential: credential, expectedEpoch: before)
            expectedEpoch = before + 1; verifiedAccount = verified
            _ = try await currentContext()
            return try AppleExchange(object: ["authenticated": true, "account_id": verified.id])
        } catch {
            switch error as? NativeAppleFailure {
            case .beforeDispatch: throw AppleDriverFailure.beforeDispatch
            case .knownRejected: throw AppleDriverFailure.knownRejected
            default: throw AppleDriverFailure.uncertain
            }
        }
    }
    public func identity(expectedAccountID: Int, context: AppleAuthContext) async throws -> AppleAccount {
        _ = try await currentContext()
        guard context == self.context, let verified = verifiedAccount, verified.id == expectedAccountID, let userID else { throw AppleDriverFailure.uncertain }
        // signInWithApple already performed the real /me check; bind its native provider ID only now.
        try await broker.bindNativeAppleUserID(userID, accountID: verified.id, expectedEpoch: expectedEpoch)
        _ = try await currentContext()
        return try AppleAccount(object: ["id": verified.id, "email": verified.email.map { $0 as Any } ?? NSNull(), "role": verified.role, "account_state": verified.account_state])
    }
    public func wallet(expectedAccountID: Int, context: AppleAuthContext) async throws -> AppleWallet {
        _ = try await currentContext()
        guard context == self.context, verifiedAccount?.id == expectedAccountID else { throw AppleDriverFailure.unavailable }
        do { return try await broker.readNativeAppleWallet(accountID: expectedAccountID, expectedEpoch: expectedEpoch) }
        catch SessionFailure.notSignedIn { throw AppleDriverFailure.unauthenticated }
        catch { throw AppleDriverFailure.unavailable }
    }
}

public struct NativeAppleRestoredSession {
    public let account: VerifiedAccount
    public let wallet: AppleWallet
    public let epoch: Int
    public let server: String
    public let identityReply: BrokerReply
}
@MainActor public enum NativeAppleSessionRestore {
    public static func restore(broker: NativeSessionBroker,
                               credentialState: (String) async throws -> NativeAppleCredentialState,
                               isCurrent: () -> Bool) async throws -> NativeAppleRestoredSession {
        guard !Task.isCancelled else { throw AppleDriverFailure.cancelled }
        let before = await broker.status()
        guard isCurrent(), !before.busy, !before.uncertainAuthentication else { throw AppleDriverFailure.beforeDispatch }
        let configuration = await broker.configuration
        guard configuration.appleClientID != nil else { throw AppleDriverFailure.beforeDispatch }
        let userID = try await broker.savedNativeAppleUserID()
        let providerState: NativeAppleCredentialState
        do { providerState = try await credentialState(userID) }
        catch let error as AppleDriverFailure where error == .cancelled { throw error }
        catch { throw AppleDriverFailure.unavailable }
        guard !Task.isCancelled else { throw AppleDriverFailure.cancelled }
        let checked = await broker.status()
        guard isCurrent(), checked.epoch == before.epoch, checked.account?.id == before.account?.id else { throw AppleAuthFailure.contextChanged }
        guard providerState == .authorized else {
            _ = try await broker.perform(.clearLocal)
            throw AppleDriverFailure.knownRejected
        }
        let reply = try await broker.perform(before.account == nil ? .restore : .identity)
        let verified = await broker.status()
        guard isCurrent(), reply.status == 200, reply.epoch == before.epoch + 1, verified.epoch == reply.epoch,
              let account = verified.account, !verified.uncertainAuthentication,
              Data(try await broker.savedNativeAppleUserID().utf8) == Data(userID.utf8) else { throw AppleAuthFailure.contextChanged }
        let wallet = try await broker.readNativeAppleWallet(accountID: account.id, expectedEpoch: verified.epoch)
        let after = await broker.status()
        guard isCurrent(), after.epoch == verified.epoch, after.account?.id == account.id else { throw AppleAuthFailure.contextChanged }
        return NativeAppleRestoredSession(account: account, wallet: wallet, epoch: after.epoch, server: after.server, identityReply: reply)
    }
}
