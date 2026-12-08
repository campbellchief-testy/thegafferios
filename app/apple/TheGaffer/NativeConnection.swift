import SwiftUI
import Foundation
import AuthenticationServices

@MainActor
final class NativeConnection: ObservableObject {
    @Published var status: NativeSessionStatus?
    @Published var busy = false
    @Published var message = "Sign-in is unavailable. The offline preview remains available."
    @Published var revision = 0
    @Published var showPanel = false
    @Published private(set) var wallet: AppleWallet?
    let broker: NativeSessionBroker?
    let appleClientID: String?
    private var readiness = NativeAppleReadiness()
    private var loadReadinessFence = NativeLoadFence(valid: false)
    private var careerLoads: NativeCareerLoadController?
    private var careerMatches: NativeFirstFriendlyController?
    private var careerWeekly: NativeWeeklyController?
    private var careerDecisions:NativeDecisionController?
    private var careerOfferReviews:NativeOfferReviewController?
    private var presentation = UUID()
    private var flow: AppleAuthCoordinator?
    private var authorizer: NativeAppleAuthorizing?
    #if DEBUG && targetEnvironment(simulator)
    private var simulatorFixture: SignedAppleSimulatorFixture?
    #endif
    var fixtureLabel: String? {
        #if DEBUG && targetEnvironment(simulator)
        return simulatorFixture == nil ? nil : SignedAppleSimulatorFixture.label
        #else
        return nil
        #endif
    }
    private var task: Task<Void, Never>?
    private var needsRevalidation = false
    private var clearAfterPending = false
    private var revocationObserver: NSObjectProtocol?

    init() {
        let info = Bundle.main.infoDictionary ?? [:]
        var base = info["GafferApplicationBase"] as? String
        var cookie = info["GafferSessionCookieName"] as? String
        var client = info["GafferAppleClientID"] as? String
        var loopback = false
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        base = env["GAFFER_NATIVE_BASE"] ?? base
        cookie = env["GAFFER_NATIVE_COOKIE_NAME"] ?? cookie
        client = env["GAFFER_NATIVE_APPLE_CLIENT_ID"] ?? client
        loopback = env["GAFFER_NATIVE_ALLOW_LOOPBACK"] == "1"
        #endif
        guard let base, let cookie else { broker = nil; appleClientID = nil; return }
        do {
            guard let url = URL(string: base), client == nil || client == Bundle.main.bundleIdentifier else { throw SessionFailure.invalidConfiguration }
            let configuration = try SessionConfiguration(applicationBase: url, sessionCookieName: cookie, allowDebugLoopbackHTTP: loopback, appleClientID: client)
            #if DEBUG && targetEnvironment(simulator)
            simulatorFixture = try SignedAppleSimulatorFixture.configured(environment: env, configuration: configuration, bundleID: Bundle.main.bundleIdentifier)
            #endif
            broker = NativeSessionBroker(configuration: configuration, http: SessionHTTPClient(configuration: configuration), store: KeychainSessionStore())
            appleClientID = client
            message = client == nil ? "Sign-in is unavailable. The offline preview remains available." : "Sign in with Apple to connect your saved careers."
            if fixtureLabel != nil { message = "The local signed-provider fixture is ready. Apple authorization is simulated." }
        } catch {
            broker = nil; appleClientID = nil
            message = "Sign-in is unavailable. The offline preview remains available."
        }
        if fixtureLabel == nil {
            revocationObserver = NotificationCenter.default.addObserver(forName: ASAuthorizationAppleIDProvider.credentialRevokedNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.providerRevoked() }
            }
        }
    }
    deinit { if let revocationObserver { NotificationCenter.default.removeObserver(revocationObserver) } }
    func refresh() async {
        let wasReady = status.map(readiness.permits) ?? false
        status = await broker?.status()
        if let status, !readiness.permits(status) {
            hideGame()
            if wasReady { message = "The saved Apple session needs to be refreshed before continuing." }
        }
    }
    func gameStatus() async -> NativeSessionStatus? {
        await refresh()
        guard let status else { return nil }
        return NativeSessionStatus(server: status.server, account: readiness.permits(status) ? status.account : nil,
                                   busy: status.busy, uncertainAuthentication: status.uncertainAuthentication, epoch: status.epoch, domainWritesEnabled: false)
    }
    func permitsGameRead(accountID: Int, epoch: Int) async -> Bool {
        guard let status = await gameStatus() else { return false }
        return status.account?.id == accountID && status.epoch == epoch
    }
    func identityReadForGame(accountID: Int, epoch: Int) async throws -> BrokerReply {
        guard let broker, await permitsGameRead(accountID: accountID, epoch: epoch) else { throw SessionFailure.notSignedIn }
        let ticket = presentation
        do {
            let verified = try await NativeAppleSessionRestore.restore(broker: broker, credentialState: currentCredentialState) { [weak self] in self?.presentation == ticket }
            guard presentation == ticket, verified.account.id == accountID, verified.epoch == epoch + 1 else { throw SessionFailure.staleReply }
            wallet = verified.wallet
            acceptReady(account: verified.account, wallet: verified.wallet, epoch: verified.epoch, server: verified.server)
            return verified.identityReply
        } catch { hideGame(); message = "The saved Apple session needs to be refreshed before continuing."; throw SessionFailure.staleReply }
    }
    private func acceptReady(account: VerifiedAccount, wallet: AppleWallet, epoch: Int, server: String) {
        loadReadinessFence.invalidate(); loadReadinessFence = NativeLoadFence()
        readiness.accept(account: account, wallet: wallet, epoch: epoch, server: server)
    }
    private func hideGame() { readiness.invalidate(); wallet = nil; loadReadinessFence.invalidate() }
    func loadAccess(accountID: Int, epoch: Int, viewID: String, documentFence: NativeLoadFence) async throws -> NativeLoadAccess {
        guard await permitsGameRead(accountID: accountID, epoch: epoch) else { throw CareerLoadBridgeFailure.contextChanged }
        let access = try NativeLoadAccess(accountID: accountID, epoch: epoch, viewID: viewID, fences: [loadReadinessFence, documentFence])
        try access.requireValid(); return access
    }
    func performCareerLoad(_ request: CareerLoadBridgeRequest, access: NativeLoadAccess) async throws -> CareerLoadBridgeReply {
        guard let broker else { throw CareerLoadBridgeFailure.unavailable }
        if careerLoads == nil {
            careerLoads = NativeCareerLoadController(broker: broker, directory: try commandDirectory())
        }
        guard let careerLoads else { throw CareerLoadBridgeFailure.unavailable }
        do {
            let reply = try await careerLoads.perform(request, access: access)
            if clearAfterPending { await clearLocalAfterRevocation() }
            try access.requireValid()
            return reply
        } catch {
            if clearAfterPending { await clearLocalAfterRevocation() }
            throw (error as? CareerLoadBridgeFailure) ?? .unavailable
        }
    }
    func performFirstFriendly(_ request: CareerMatchBridgeRequest, access: NativeLoadAccess) async throws -> CareerMatchBridgeReply {
        guard let broker else { throw CareerMatchFailure.unavailable }
        if careerMatches == nil {
            // Both families use the SAME directory and canonical origin/account admission lock.
            careerMatches = NativeFirstFriendlyController(broker:broker,directory:try commandDirectory())
        }
        guard let careerMatches else { throw CareerMatchFailure.unavailable }
        do {
            let reply = try await careerMatches.perform(request,access:access)
            if clearAfterPending { await clearLocalAfterRevocation() }
            try access.requireValid(); return reply
        } catch {
            if clearAfterPending { await clearLocalAfterRevocation() }
            throw (error as? CareerMatchFailure) ?? .unavailable
        }
    }
    func invalidateMatchConfirmation() async { await careerMatches?.invalidateConfirmation() }
    private func commandDirectory() throws -> URL {
        try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            .appendingPathComponent("TheGaffer/NativeCareerLoad",isDirectory:true)
    }
    func performWeeklyAccounts(_ request:CareerWeeklyBridgeRequest,access:NativeLoadAccess) async throws -> CareerWeeklyBridgeReply {
        guard let broker else { throw CareerWeeklyFailure.unavailable }
        if careerWeekly == nil { careerWeekly = NativeWeeklyController(broker:broker,directory:try commandDirectory()) }
        guard let careerWeekly else { throw CareerWeeklyFailure.unavailable }
        do {
            let reply = try await careerWeekly.perform(request,access:access)
            if clearAfterPending { await clearLocalAfterRevocation() };try access.requireValid();return reply
        } catch {
            if clearAfterPending { await clearLocalAfterRevocation() };throw (error as? CareerWeeklyFailure) ?? .unavailable
        }
    }
    func invalidateWeeklyConfirmation() async { await careerWeekly?.invalidateConfirmation() }
    func performClubDecision(_ request:CareerDecisionBridgeRequest,access:NativeLoadAccess)async throws->CareerDecisionBridgeReply{
        guard let broker else{throw CareerDecisionFailure.unavailable}
        if careerDecisions==nil{careerDecisions=NativeDecisionController(broker:broker,directory:try commandDirectory())}
        guard let careerDecisions else{throw CareerDecisionFailure.unavailable}
        do{
            let reply=try await careerDecisions.perform(request,access:access)
            if clearAfterPending{await clearLocalAfterRevocation()};try access.requireValid();return reply
        }catch{
            if clearAfterPending{await clearLocalAfterRevocation()};throw(error as? CareerDecisionFailure) ?? .unavailable
        }
    }
    func invalidateDecisionConfirmation()async{await careerDecisions?.invalidateConfirmation()}
    func performOfferReview(_ request:CareerOfferReviewBridgeRequest,access:NativeLoadAccess)async throws->CareerOfferReviewBridgeReply {
        guard let broker else { throw CareerOfferReviewFailure.unavailable }
        if careerOfferReviews==nil { careerOfferReviews=NativeOfferReviewController(broker:broker,directory:try commandDirectory()) }
        guard let careerOfferReviews else { throw CareerOfferReviewFailure.unavailable }
        do {
            let reply=try await careerOfferReviews.perform(request,access:access)
            if clearAfterPending { await clearLocalAfterRevocation() };try access.requireValid();return reply
        } catch {
            if clearAfterPending { await clearLocalAfterRevocation() };throw (error as? CareerOfferReviewFailure) ?? .unavailable
        }
    }
    func invalidateOfferReviewConfirmation()async { await careerOfferReviews?.invalidateConfirmation() }
    func invalidateLoadConfirmation() async {
        await careerLoads?.invalidateConfirmation(); await careerMatches?.invalidateConfirmation();await careerWeekly?.invalidateConfirmation();await careerDecisions?.invalidateConfirmation();await careerOfferReviews?.invalidateConfirmation()
    }
    func updateWalletRead(_ reply: BrokerReply, accountID: Int, epoch: Int) async {
        guard await permitsGameRead(accountID: accountID, epoch: epoch), reply.epoch == epoch else { return }
        guard reply.status == 200,
              let envelope = try? AppleAuthWire.envelope(reply.body, contentType: reply.headers["Content-Type"], maximumBytes: 8 * 1024 * 1024, requireMetadata: true),
              let data = envelope["data"] as? [String: Any], let current = try? AppleWallet(object: data) else { wallet = nil; return }
        wallet = current
    }
    func panelOpened() { presentation = UUID() }
    func panelClosed() { cancelPending(); presentation = UUID() }
    func cancelPending() {
        guard busy else { return }
        presentation = UUID()
        authorizer?.cancel()
        if let flow { Task { await flow.cancel() } }
        task?.cancel()
    }
    func sceneChanged(_ event: NativeAppleSceneEvent) {
        if event.invalidates(systemAuthorizationPresented: authorizer?.isPresenting == true) {
            needsRevalidation = status?.account != nil
            hideGame(); presentation = UUID(); cancelPending(); revision += 1
        } else if case .active = event, needsRevalidation, !busy {
            needsRevalidation = false; restoreApple()
        }
    }
    func signInWithApple(anchor: ASPresentationAnchor) {
        guard let broker, let appleClientID, !busy else { return }
        let ticket = presentation
        let window = AppleSystemAuthorization(anchor: anchor)
        guard window.anchorIsAvailable else { return }
        let system: NativeAppleAuthorizing
        #if DEBUG && targetEnvironment(simulator)
        if let simulatorFixture { system = simulatorFixture } else { system = window }
        #else
        system = window
        #endif
        authorizer = system; busy = true; hideGame(); message = "Preparing Apple sign-in…"
        task = Task { @MainActor [weak self, system, window] in
            guard let self else { return }
            defer { self.finishTask() }
            do {
                let captured = await broker.status()
                let driver = try NativeAppleSessionDriver(broker: broker, authorizer: system, status: captured, clientID: appleClientID, scene: ticket) { [weak self, weak window] in
                    self?.presentation == ticket && self?.showPanel == true && window?.anchorIsAvailable == true
                }
                let flow = AppleAuthCoordinator(driver: driver)
                self.flow = flow
                try await flow.signIn()
                guard presentation == ticket, showPanel, case .ready(let account, let wallet) = await flow.state else { throw AppleAuthFailure.contextChanged }
                let current = await broker.status()
                guard presentation == ticket, showPanel, current.account?.id == account.id, !current.uncertainAuthentication else { throw AppleAuthFailure.contextChanged }
                self.wallet = wallet
                if let verified = current.account { acceptReady(account: verified, wallet: wallet, epoch: current.epoch, server: current.server) }
                message = "Your saved careers are ready."
            } catch {
                await refresh()
                if status?.account != nil { message = "Your account is verified. The credit balance is unavailable; refresh the saved session to continue." }
                else if status?.uncertainAuthentication == true { message = "The sign-in result is uncertain. Reset this sign-in, then try Apple again. Existing credits will be kept." }
                else { message = "Apple sign-in did not complete. You can try again." }
            }
            if clearAfterPending { await clearLocalAfterRevocation() }
            await refresh()
        }
    }
    private func currentCredentialState(_ userID: String) async throws -> NativeAppleCredentialState {
        #if DEBUG && targetEnvironment(simulator)
        if let simulatorFixture { return try await simulatorFixture.credentialState(userID: userID) }
        #endif
        return try await AppleSystemAuthorization.credentialState(userID: userID)
    }
    func restoreApple() {
        guard let broker, appleClientID != nil, !busy else { return }
        let ticket = presentation; busy = true; hideGame(); message = "Checking the saved Apple session…"
        task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.finishTask() }
            do {
                let restored = try await NativeAppleSessionRestore.restore(broker: broker, credentialState: currentCredentialState) { [weak self] in self?.presentation == ticket }
                guard presentation == ticket else { throw AppleAuthFailure.contextChanged }
                wallet = restored.wallet; acceptReady(account: restored.account, wallet: restored.wallet, epoch: restored.epoch, server: restored.server)
                message = "Your saved careers are ready."
            } catch {
                await refresh()
                message = status?.account == nil ? "The saved Apple session could not be verified. Sign in again when available." : "Your account is verified. The saved session is not ready; you can refresh it again."
            }
            if clearAfterPending { await clearLocalAfterRevocation() }
            await refresh()
        }
    }
    private func finishTask() { busy = false; authorizer = nil; flow = nil; task = nil; revision += 1 }
    private func providerRevoked() async {
        hideGame(); needsRevalidation = false; presentation = UUID()
        clearAfterPending = true
        if busy { cancelPending() } else { await clearLocalAfterRevocation(); await refresh(); revision += 1 }
    }
    private func clearLocalAfterRevocation() async {
        guard let broker else { return }
        do { _ = try await broker.perform(.clearLocal); clearAfterPending = false }
        catch { /* Keep the game hidden until local clearing succeeds. */ }
        message = "Apple access needs to be verified again. Local sign-out does not confirm server revocation."
    }
    @discardableResult
    func run(_ action: SessionAction) async -> Bool {
        guard let broker, !busy else { return false }
        busy = true; hideGame(); presentation = UUID()
        defer { busy = false; revision += 1 }
        do {
            let reply = try await broker.perform(action)
            await refresh()
            if case .clearLocal = action { message = "Local sign-in cleared. Server sign-out has not been confirmed." }
            else if reply.status == 200 && status?.account == nil { message = "You are signed out." }
            else { message = "The session check is complete. Refresh the saved Apple session to continue." }
            return (200...299).contains(reply.status)
        } catch {
            await refresh()
            message = status?.uncertainAuthentication == true ? "The sign-out result is uncertain. Clear this local sign-in before trying again." : "The session check could not complete. No retry was sent."
            return false
        }
    }
}

struct NativeConnectionPanel: View {
    @ObservedObject var connection: NativeConnection
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your account").font(.headline)
            Text(connection.message).font(.callout)
            if let label = connection.fixtureLabel { Text(label).font(.caption.bold()).foregroundStyle(.orange).accessibilityIdentifier("native-fixture-badge") }
            if let account = connection.status?.account {
                Text("Connected: \(account.email ?? "Player")")
                if let wallet = connection.wallet { Text(wallet.unlimited ? "Unlimited load credits" : "Load credits: \(wallet.balance)") }
                Button("Refresh saved Apple session") { connection.restoreApple() }.disabled(connection.busy)
                Button("Sign out") { Task { await connection.run(.logout) } }.disabled(connection.busy)
            } else {
                NativeAppleSignInButton { connection.signInWithApple(anchor: $0) }
                    .frame(width: 240, height: 44)
                    .disabled(connection.busy || connection.appleClientID == nil || connection.status?.uncertainAuthentication == true)
                Button("Restore saved Apple session") { connection.restoreApple() }.disabled(connection.busy || connection.appleClientID == nil)
            }
            if connection.broker != nil {
                Button(connection.status?.uncertainAuthentication == true ? "Reset sign-in" : "Clear local sign-in") { Task { await connection.run(.clearLocal) } }.disabled(connection.busy)
            }
            Text(connection.status?.account == nil ? "Sign in with Apple to access your saved careers. Purchases remain unavailable." : "Connected career actions use verified recovery. Purchases remain unavailable.").font(.caption)
            Button("Close") { connection.panelClosed(); connection.showPanel = false }
        }
        .padding().frame(maxWidth: 560)
        .onAppear { connection.panelOpened() }
        .onDisappear { connection.panelClosed() }
        .task { await connection.refresh() }
    }
}
