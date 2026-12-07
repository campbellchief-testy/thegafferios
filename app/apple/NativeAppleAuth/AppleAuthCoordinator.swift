import Foundation

// The adapter owns transport/epoch validation. This binds UI work to one server/client/scene generation.
public struct AppleAuthContext: Equatable {
    public let server: String
    public let clientID: String
    public let epoch: Int
    public let scene: UUID
    public init(server: String, clientID: String, epoch: Int, scene: UUID) throws {
        guard !server.isEmpty, server.utf8.count <= 2048, !clientID.isEmpty, clientID.utf8.count <= 255,
              clientID.utf8.allSatisfy({ $0 >= 33 && $0 <= 126 }), epoch >= 0, epoch <= 9_007_199_254_740_991 else { throw AppleAuthFailure.invalidDTO }
        self.server = server; self.clientID = clientID; self.epoch = epoch; self.scene = scene
    }
}
public enum AppleDriverFailure: String, Error { case cancelled, beforeDispatch, knownRejected, uncertain, unavailable, unauthenticated }
public protocol AppleAuthDriver {
    // Must remain current for the attempt; intentional authentication is committed by this adapter.
    func currentContext() async throws -> AppleAuthContext
    func isSignedOut() async throws -> Bool
    func challenge(context: AppleAuthContext) async throws -> AppleChallenge
    func authorize(challenge: AppleChallenge, context: AppleAuthContext) async throws -> AppleCredential
    // Before throwing beforeDispatch the real adapter must prove no exchange request was dispatched.
    func exchange(challenge: AppleChallenge, credential: AppleCredential, context: AppleAuthContext) async throws -> AppleExchange
    func identity(expectedAccountID: Int, context: AppleAuthContext) async throws -> AppleAccount
    func wallet(expectedAccountID: Int, context: AppleAuthContext) async throws -> AppleWallet
}
public enum AppleAuthState: Equatable {
    case idle, preparingChallenge, awaitingApple, exchanging, verifyingIdentity, readingWallet
    case cancelled, failedPreparation, knownRejected, uncertainAuthentication, signedOut
    case authenticatedWalletUnavailable(AppleAccount)
    case ready(AppleAccount, AppleWallet)
}

public actor AppleAuthCoordinator {
    public private(set) var state: AppleAuthState = .idle
    private let driver: AppleAuthDriver
    private let now: () -> Date
    private var running = false
    private var attempt: UUID?
    private var dispatchPossible = false
    private var acceptedAccount: AppleAccount?
    private var acceptedContext: AppleAuthContext?
    public init(driver: AppleAuthDriver, now: @escaping () -> Date = Date.init) { self.driver = driver; self.now = now }

    private func requireCurrent(_ ticket: UUID, _ context: AppleAuthContext) async throws {
        guard attempt == ticket else { throw AppleAuthFailure.contextChanged }
        let current = try await driver.currentContext()
        guard attempt == ticket, current == context else { throw AppleAuthFailure.contextChanged }
    }
    public func cancel() {
        guard running else { return }
        attempt = nil
        if let acceptedAccount { state = .authenticatedWalletUnavailable(acceptedAccount) }
        else { state = dispatchPossible ? .uncertainAuthentication : .cancelled }
    }
    public func signIn() async throws {
        guard !running else { throw AppleAuthFailure.busy }
        switch state { case .ready, .authenticatedWalletUnavailable: throw AppleAuthFailure.knownRejected; default: break }
        running = true
        let ticket = UUID()
        attempt = ticket; dispatchPossible = false; acceptedContext = nil; acceptedAccount = nil
        state = .preparingChallenge
        defer { running = false; dispatchPossible = false }
        do {
            let context = try await driver.currentContext()
            guard try await driver.isSignedOut() else { throw AppleAuthFailure.knownRejected }
            try await requireCurrent(ticket, context)
            let challenge = try await driver.challenge(context: context)
            try await requireCurrent(ticket, context)
            try challenge.requireLive(at: now())
            state = .awaitingApple
            let credential = try await driver.authorize(challenge: challenge, context: context)
            try await requireCurrent(ticket, context)
            _ = try credential.exchangeObject(challenge: challenge, now: now())
            state = .exchanging
            dispatchPossible = true
            let exchange = try await driver.exchange(challenge: challenge, credential: credential, context: context)
            try await requireCurrent(ticket, context)
            state = .verifyingIdentity
            let account = try await driver.identity(expectedAccountID: exchange.accountID, context: context)
            try await requireCurrent(ticket, context)
            guard account.id == exchange.accountID else { throw AppleAuthFailure.identityMismatch }
            acceptedContext = context; acceptedAccount = account
            dispatchPossible = false // Matching active identity is established; wallet failure cannot undo it.
            try await readWallet(account: account, context: context, ticket: ticket)
        } catch {
            if case .authenticatedWalletUnavailable = state { throw AppleAuthFailure.walletUnavailable }
            if state == .signedOut { throw AppleAuthFailure.knownRejected }
            if attempt != ticket {
                // cancel already chose the correct pre/post-dispatch state; stale results never replace it.
                throw AppleAuthFailure.contextChanged
            }
            if dispatchPossible {
                if let failure = error as? AppleDriverFailure, [.beforeDispatch, .knownRejected, .unauthenticated].contains(failure), state == .exchanging {
                    state = .knownRejected
                } else { state = .uncertainAuthentication }
            } else if (error as? AppleDriverFailure) == .cancelled { state = .cancelled }
            else if (error as? AppleAuthFailure) == .knownRejected { state = .knownRejected }
            else { state = .failedPreparation }
            // Never rethrow injected/provider error text, including localized descriptions.
            throw state == .uncertainAuthentication ? AppleAuthFailure.uncertainAuthentication : (state == .cancelled ? .cancelled : .preparationFailed)
        }
    }
    private func readWallet(account: AppleAccount, context: AppleAuthContext, ticket: UUID) async throws {
        state = .readingWallet
        do {
            let wallet = try await driver.wallet(expectedAccountID: account.id, context: context)
            try await requireCurrent(ticket, context)
            state = .ready(account, wallet)
        } catch {
            guard attempt == ticket else { throw AppleAuthFailure.contextChanged }
            do { try await requireCurrent(ticket, context) }
            catch { state = .signedOut; acceptedContext = nil; acceptedAccount = nil; throw AppleAuthFailure.contextChanged }
            if (error as? AppleDriverFailure) == .unauthenticated { state = .signedOut; acceptedContext = nil; acceptedAccount = nil }
            else { state = .authenticatedWalletUnavailable(account) }
            throw AppleAuthFailure.walletUnavailable
        }
    }
    public func retryWallet() async throws {
        guard !running else { throw AppleAuthFailure.busy }
        guard case .authenticatedWalletUnavailable(let account) = state, let context = acceptedContext else { throw AppleAuthFailure.knownRejected }
        running = true; defer { running = false }
        let ticket = UUID(); attempt = ticket
        do { try await requireCurrent(ticket, context) }
        catch { state = .signedOut; acceptedContext = nil; acceptedAccount = nil; throw AppleAuthFailure.contextChanged }
        try await readWallet(account: account, context: context, ticket: ticket)
    }
}
