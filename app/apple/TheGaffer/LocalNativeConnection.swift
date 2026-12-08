import SwiftUI
import WebKit
import AuthenticationServices

private struct LocalHostResources {
    let bundle:GameDataBundle,catalogue:LocalCountryCatalogue,binding:LocalRuleBinding,resolver:LocalSetupResolver,webRoot:URL
    static func load()throws->LocalHostResources {
        let app = Bundle.main
        guard let world = app.url(forResource:"next-world-v1",withExtension:"json"),let countries = app.url(forResource:"countries-v1",withExtension:"json"),let base = app.resourceURL else {throw LocalHostFailure.ruleManifestUnavailable}
        let bundle = try GameDataBundle(fileURL:world),catalogue = try LocalCountryCatalogue(fileURL:countries),rules = try LocalRuleManifest(bundle:app)
        let web = base.appendingPathComponent("Web",isDirectory:true)
        guard FileManager.default.fileExists(atPath:try LocalBundledResourcePolicy.file(for:LocalBundledResourcePolicy.document,root:web).path) else {throw LocalHostFailure.invalidConfiguration}
        return try LocalHostResources(bundle:bundle,catalogue:catalogue,binding:rules.binding,resolver:LocalSetupResolver(bundle:bundle,catalogue:catalogue),webRoot:web)
    }
}

/// Serialized native marker transaction, shared by production signout and failure/readback tests.
enum LocalSignOutCommit {
    static func persist(worker:LocalNativeIdentityWorker,ticket:LocalIdentityTicket)async throws {
        let actual = try await worker.read(ticket:ticket)
        let closed = try LocalNativeIdentityRecord(mode:.signedOut,userID:nil,transitionID:ticket.id)
        do {
            try await worker.write(closed,expected:actual,ticket:ticket)
            guard try await worker.read(ticket:ticket) == closed else {throw LocalHostFailure.identityOutcomeUnknown}
        } catch LocalHostFailure.staleTransition {throw LocalHostFailure.staleTransition}
        catch {throw LocalHostFailure.identityOutcomeUnknown}
    }
}

/// One instance belongs to the App, not a WindowGroup child. All native/UI transitions are main-actor serialized.
@MainActor final class LocalNativeConnection:ObservableObject {
    enum Phase:Equatable {case signedOut,working,ready,unavailable(String)}
    @Published private(set) var phase:Phase = .signedOut
    @Published private(set) var webView:WKWebView?
    @Published private(set) var badge:String?
    @Published private(set) var failure:LocalControllerReply?
    private(set) var ownerScene:UUID?
    private let mode:LocalHostMode?,authority:LocalIdentityAuthority
    private let marker:LocalNativeIdentityWorker?
    private var apple:LocalAppleAuthorization?,resources:LocalHostResources?,controller:LocalGameController?,bridge:LocalGameWebBridge?
    private struct ReadRecovery {let game:LocalGameController,user:String,resources:LocalHostResources,needsMarker:Bool,expectedMarker:LocalNativeIdentityRecord?}
    private var readRecovery:ReadRecovery?
    private var currentUser:String?,ticket:LocalIdentityTicket?,transitionInFlight = false,tombstoneBarrier = false
    private var revocationObserver:NSObjectProtocol?
    var isAuthorizing:Bool {apple?.isPresenting == true}
    var canSignIn:Bool {mode != nil && !transitionInFlight && !tombstoneBarrier && controller == nil && phase != .ready}
    var needsSignOutRepair:Bool {tombstoneBarrier && !transitionInFlight}
    var canRefreshLocalRead:Bool {readRecovery != nil && !transitionInFlight && !tombstoneBarrier}
    // Native-only dependency seam for marker fault tests. Production constructs without an override.
    init(markerStore:LocalNativeIdentityStoring? = nil) {
        let authority = LocalIdentityAuthority();self.authority = authority
        let selected = try? LocalHostMode.configured();mode = selected;badge = selected?.badge
        marker = selected.map{LocalNativeIdentityWorker(store:markerStore ?? LocalKeychainNativeIdentity(mode:$0),authority:authority)}
        if selected == nil {phase = .unavailable("nativeIdentityRequired")}
        revocationObserver = NotificationCenter.default.addObserver(forName:ASAuthorizationAppleIDProvider.credentialRevokedNotification,object:nil,queue:.main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self,let user = self.currentUser,let t = self.ticket,let scene = self.ownerScene else {return}
                Task { @MainActor in await self.checkOriginalCredential(user:user,ticket:t,scene:scene) }
            }
        }
    }
    deinit {if let observer = revocationObserver {NotificationCenter.default.removeObserver(observer)}}
    /// Second scenes never obtain a WebKit view, identity selector or a parallel account writer.
    func claimScene(_ id:UUID)->Bool {
        guard ownerScene == nil || ownerScene == id else {return false};ownerScene = id;return true
    }
    func releaseScene(_ id:UUID) {guard ownerScene == id else {return};suspend();ownerScene = nil}
    private func revokeDocument() {
        controller?.context.invalidate();bridge?.invalidate();bridge = nil;webView = nil;controller = nil;currentUser = nil;readRecovery = nil
    }
    /// Synchronous invalidation happens before any worker/await or queued callback can publish.
    func suspend() {
        _ = authority.begin();ticket = nil;apple?.cancel();apple = nil;revokeDocument()
        // An already admitted marker IO may finish; its callback cannot reopen this document.
        // Signout barrier deliberately survives lifecycle interruption until explicit tombstone repair.
        transitionInFlight = false;failure = nil;phase = tombstoneBarrier ? .unavailable("recoveryFailed") : .signedOut
    }
    func sceneActive(_ id:UUID) {
        guard claimScene(id),phase != .ready,!transitionInFlight,!tombstoneBarrier else {return}
        if readRecovery != nil {Task { @MainActor in await self.refreshLocalRead(scene:id) }}
        else {Task { @MainActor in await self.restoreCached(scene:id) }}
    }
    private func begin(scene:UUID)throws->LocalIdentityTicket {
        guard ownerScene == scene,!transitionInFlight else {throw LocalHostFailure.busy}
        revokeDocument();let next = authority.begin();ticket = next;transitionInFlight = true;failure = nil;phase = .working;return next
    }
    private func require(_ expected:LocalIdentityTicket,scene:UUID)throws {
        try authority.require(expected);guard ticket == expected,ownerScene == scene else {throw LocalHostFailure.staleTransition}
    }
    private func loadResources()async throws->LocalHostResources {
        if let ready = resources {return ready}
        let loaded = try await Task.detached(priority:.userInitiated){try LocalHostResources.load()}.value
        resources = loaded;return loaded
    }
    private func makeController(user:String,resources:LocalHostResources)async throws->LocalGameController {
        guard let mode = mode else {throw LocalHostFailure.identityUnavailable}
        // fixed-development-subject guard runs BEFORE any claimed profile/root binding.
        let key = try mode.accountKey(userID:user)
        return try await Task.detached(priority:.userInitiated) {
            let root = try LocalGameStoragePolicy.applicationRoot(mode:mode)
            let store = try LocalGameStore(root:root,accountKey:key,claims:LocalKeychainAccountClaims())
            return LocalGameController(store:store,bundle:resources.bundle,catalogue:resources.catalogue,binding:resources.binding)
        }.value
    }
    /// Offline cached identity only inspects the original account. It NEVER falls back to open/grant.
    func restoreCached(scene:UUID)async {
        guard !tombstoneBarrier,let marker = marker else {return}
        let t:LocalIdentityTicket
        do {t = try begin(scene:scene)} catch {return}
        do {
            guard let saved = try await marker.read(ticket:t),saved.mode == .active,let user = saved.userID else {
                try require(t,scene:scene);transitionInFlight = false;phase = .signedOut;return
            }
            let loaded = try await loadResources();try require(t,scene:scene)
            let game = try await makeController(user:user,resources:loaded);try require(t,scene:scene)
            let origin = game.context.current(),reply = await game.inspect(origin:origin,library:true)
            try require(t,scene:scene)
            guard case let .library(value) = reply else {
                retainCoreFailure(reply,game:game,user:user,resources:loaded,needsMarker:false,expectedMarker:nil);return
            }
            try bind(game:game,user:user,resources:loaded,library:value,ticket:t,scene:scene)
        } catch {finishFailure(error,ticket:t,scene:scene)}
    }
    /// Official native button (or explicitly badged fixed simulator profile), never a JS credential.
    func signIn(anchor:ASPresentationAnchor,scene:UUID) {
        guard canSignIn,let marker = marker,let mode = mode else {return}
        let t:LocalIdentityTicket
        do {t = try begin(scene:scene)} catch {return}
        Task { @MainActor in
            do {
                let expected = try await marker.read(ticket:t);try self.require(t,scene:scene)
                let user:String
                if let fixed = mode.simulatedUserID {user = fixed}
                else {
                    let provider = LocalAppleAuthorization(anchor:anchor,ticket:t,authority:self.authority);self.apple = provider
                    user = try await provider.authorize();self.apple = nil
                }
                try self.require(t,scene:scene)
                let loaded = try await self.loadResources();try self.require(t,scene:scene)
                let game = try await self.makeController(user:user,resources:loaded);try self.require(t,scene:scene)
                let reply = await game.open(origin:game.context.current());try self.require(t,scene:scene)
                guard case let .library(value) = reply else {
                    self.retainCoreFailure(reply,game:game,user:user,resources:loaded,needsMarker:true,expectedMarker:expected);return
                }
                let active = try LocalNativeIdentityRecord(mode:.active,userID:user,transitionID:t.id)
                do {try await marker.write(active,expected:expected,ticket:t)} catch {
                    // Do not permit a newer sign-in to skip an ambiguously persisted marker.
                    if self.authority.isCurrent(t) {self.tombstoneBarrier = true};game.context.invalidate();throw error
                }
                try self.require(t,scene:scene);try self.bind(game:game,user:user,resources:loaded,library:value,ticket:t,scene:scene)
            } catch {self.finishFailure(error,ticket:t,scene:scene)}
        }
    }
    nonisolated static func markerTransitionFailure(_ error:Error)->LocalControllerReply {
        if error as? LocalHostFailure == .identityUnavailable {return .readUnavailable("claimUnavailable")}
        if error as? LocalHostFailure == .staleTransition {return .staleContext}
        return .outcomeUnknown
    }
    nonisolated static func coreFailureCode(_ reply:LocalControllerReply)->String {
        reply.wireEnvelope["error"]?["code"]?.string ?? "projectionUnavailable"
    }
    private func retainCoreFailure(_ reply:LocalControllerReply,game:LocalGameController,user:String,resources:LocalHostResources,needsMarker:Bool,expectedMarker:LocalNativeIdentityRecord?) {
        controller = game;currentUser = user;failure = reply;transitionInFlight = false
        readRecovery = ReadRecovery(game:game,user:user,resources:resources,needsMarker:needsMarker,expectedMarker:expectedMarker)
        phase = .unavailable(Self.coreFailureCode(reply))
    }
    /// Valid identity plus blocked local data is a free original-account inspect, not a new sign-in/grant.
    func refreshLocalRead(scene:UUID)async {
        guard canRefreshLocalRead,ownerScene == scene,let recovery = readRecovery,let t = ticket,let marker = marker else {return}
        transitionInFlight = true;phase = .working
        do {
            try require(t,scene:scene)
            let reply = await recovery.game.inspect(origin:recovery.game.context.current(),library:true);try require(t,scene:scene)
            guard case let .library(value) = reply else {
                retainCoreFailure(reply,game:recovery.game,user:recovery.user,resources:recovery.resources,needsMarker:recovery.needsMarker,expectedMarker:recovery.expectedMarker);return
            }
            if recovery.needsMarker {
                let active = try LocalNativeIdentityRecord(mode:.active,userID:recovery.user,transitionID:t.id)
                do {try await marker.write(active,expected:recovery.expectedMarker,ticket:t)} catch {
                    if authority.isCurrent(t) {tombstoneBarrier = true};throw error
                }
            }
            try require(t,scene:scene);try bind(game:recovery.game,user:recovery.user,resources:recovery.resources,library:value,ticket:t,scene:scene)
        } catch {finishFailure(error,ticket:t,scene:scene)}
    }
    /// Starts synchronously, invalidates old WK first, and gates all later sign-in until tombstone readback.
    @discardableResult func signOut(scene:UUID)->Task<LocalControllerReply?,Never> {
        guard ownerScene == scene,let marker = marker,!tombstoneBarrier || !transitionInFlight else {return Task{.staleContext}}
        tombstoneBarrier = true;revokeDocument();apple?.cancel();apple = nil
        let t = authority.begin();ticket = t;transitionInFlight = true;failure = nil;phase = .working
        return Task { @MainActor in
            do {
                // Worker observes any previously admitted write before the later tombstone.
                try await LocalSignOutCommit.persist(worker:marker,ticket:t);try self.require(t,scene:scene)
                self.transitionInFlight = false;self.tombstoneBarrier = false;self.failure = nil;self.phase = .signedOut
                return nil
            } catch {
                self.finishFailure(error,ticket:t,scene:scene)
                guard self.authority.isCurrent(t),self.ownerScene == scene else {return .staleContext}
                return Self.markerTransitionFailure(error)
            }
        }
    }
    private func finishFailure(_ error:Error,ticket t:LocalIdentityTicket,scene:UUID) {
        guard authority.isCurrent(t),ownerScene == scene else {return}
        apple?.cancel();apple = nil;revokeDocument();transitionInFlight = false
        let cancelled = error as? LocalHostFailure == .cancelled
        phase = cancelled && !tombstoneBarrier ? .signedOut : .unavailable(tombstoneBarrier ? "recoveryFailed" : error as? LocalHostFailure == .protectionUnavailable ? "protectedDataUnavailable" : "nativeIdentityRequired")
    }
    private func bind(game:LocalGameController,user:String,resources:LocalHostResources,library:LocalJSONValue,ticket t:LocalIdentityTicket,scene:UUID)throws {
        try require(t,scene:scene);guard !tombstoneBarrier,let mode = mode,let draft = library["draftScope"]?.string else {throw LocalHostFailure.identityUnavailable}
        _ = try mode.accountKey(userID:user)
        let origin = game.context.current(),configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier:try mode.websiteStoreID(draftScope:draft))
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.setURLSchemeHandler(try LocalBundledGame(root:resources.webRoot),forURLScheme:"gaffer")
        let b = LocalGameWebBridge(controller:game,resolver:resources.resolver,origin:origin,current:{[weak self] in self?.authority.isCurrent(t) == true && self?.ownerScene == scene && self?.ticket == t},signOut:{[weak self] in
            guard let self = self,self.authority.isCurrent(t),self.ticket == t,self.controller === game else {return .staleContext}
            return await self.signOut(scene:scene).value
        })
        configuration.userContentController.addScriptMessageHandler(b,contentWorld:.page,name:LocalGameWebBridge.handler)
        configuration.userContentController.add(b,contentWorld:.page,name:LocalGameWebBridge.attemptHandler)
        configuration.userContentController.addUserScript(b.injection)
        let view = WKWebView(frame:.zero,configuration:configuration);b.view = view;view.navigationDelegate = b;view.uiDelegate = b
        try require(t,scene:scene);self.controller = game;self.bridge = b;currentUser = user;webView = view;readRecovery = nil;failure = nil;transitionInFlight = false;phase = .ready
        view.load(URLRequest(url:LocalBundledResourcePolicy.document))
    }
    /// Optional explicit provider-state check. Callback remains bound to the original credential/ticket.
    private func checkOriginalCredential(user:String,ticket t:LocalIdentityTicket,scene:UUID)async {
        guard mode == .official,currentUser == user,ticket == t,ownerScene == scene,controller != nil,authority.isCurrent(t) else {return}
        guard let state = try? await LocalAppleAuthorization.credentialState(userID:user,ticket:t,authority:authority),authority.isCurrent(t),currentUser == user else {return}
        switch state {case .revoked,.notFound,.transferred:signOut(scene:scene);default:break}
    }
}
