#if DEBUG && targetEnvironment(simulator) && GAFFER_BACKEND_DEVELOPMENT_HOST
import Foundation
import SwiftUI
import WebKit

/// Synchronous native admission; never calls UI, filesystem, Store or await while locked.
internal final class BackendDevelopmentLease:@unchecked Sendable {
    private let lock=NSLock()
    private var active:LocalOrigin?
    func begin(account:String)->LocalOrigin {lock.lock();defer{lock.unlock()};let value=LocalOrigin(nativeAccountEpoch:account,viewEpoch:UUID().uuidString.lowercased());active=value;return value}
    func invalidate(){lock.lock();active=nil;lock.unlock()}
    func isCurrent(_ origin:LocalOrigin)->Bool {lock.lock();defer{lock.unlock()};return active==origin}
    func require(_ origin:LocalOrigin)throws {guard isCurrent(origin)else{throw LocalBackendFrontendFailure.contextInvalid}}
}

/// Immutable resources and synchronized Store/authority are retained by ONE serial process-lifetime worker.
private final class BackendDevelopmentCore:@unchecked Sendable {
    let genesis:String,bundle:GameDataBundle,bootstrap:LocalBackendBootstrap,webRoot:URL
    let store:LocalSQLiteGameStore,authority:LocalBackendAuthority
    init(marker:BackendDevelopmentFiles.Marker)throws {
        let app=Bundle.main
        guard app.bundleIdentifier==BackendDevelopmentFiles.bundleID,let base=app.resourceURL,
              let manifest=app.url(forResource:"BackendRules-v1",withExtension:"json"),
              let world=app.url(forResource:"next-world-v1",withExtension:"json"),
              let countries=app.url(forResource:"countries-v1",withExtension:"json"),
              let receipt=app.url(forResource:"BackendDevelopmentBuildReceipt",withExtension:"json")else{throw BackendDevelopmentFailure.unavailable}
        let manifestData=try Data(contentsOf:manifest),worldData=try Data(contentsOf:world),countryData=try Data(contentsOf:countries)
        bootstrap=try LocalBackendBootstrap(manifestData:manifestData,worldData:worldData,countryData:countryData)
        bundle=try GameDataBundle(data:worldData)
        let build=try LocalJSONValue.decode(Data(contentsOf:receipt),maximumBytes:1024*1024)
        guard build["schema_version"] == .integer(1),build["bundle_id"] == .string(BackendDevelopmentFiles.bundleID),build["backend_payload_sha256"] == .string(bootstrap.context.fingerprint)else{throw BackendDevelopmentFailure.unavailable}
        webRoot=base.appendingPathComponent("Web",isDirectory:true)
        _=try LocalBundledResourcePolicy.file(for:LocalBundledResourcePolicy.document,root:webRoot)
        genesis=marker.genesisID
        store=try LocalSQLiteGameStore(root:BackendDevelopmentFiles.root,accountKey:BackendDevelopmentFiles.accountKey,claims:BackendDevelopmentClaims(),protection:.temporaryTestPOSIX)
        authority=try bootstrap.makeAuthority(store:store)
    }
    func controller(origin:LocalOrigin,lease:BackendDevelopmentLease)throws->LocalBackendFrontendController {
        try LocalBackendFrontendController(store:store,authority:authority,bundle:bundle,catalogue:bootstrap.catalogue,ruleContext:bootstrap.context,origin:origin,authorize:{try lease.require($0)})
    }
    var websiteID:UUID {get throws {
        var hex=Array(GameDataBundle.hash(Data(("backend-development-webstore:v1|"+BackendDevelopmentFiles.bundleID+"|"+BackendDevelopmentFiles.accountKey+"|"+genesis).utf8)).prefix(32))
        hex[12]="5";hex[16]="8"
        let s=String(hex),positions=[8,12,16,20];var out=""
        for(i,c)in s.enumerated(){if positions.contains(i){out+="-"};out.append(c)}
        guard let id=UUID(uuidString:out),id != UUID(uuidString:"00000000-0000-0000-0000-000000000000")else{throw BackendDevelopmentFailure.corrupt};return id
    }}
}

/// The core is NOT document state. Revoking/dropping WK never replaces its original authority attempts.
private final class BackendDevelopmentWorker:@unchecked Sendable {
    enum Command:Sendable,Equatable {case inspect,initialize,resumeOriginal}
    enum ResultValue {case empty,initializing,ready(BackendDevelopmentCore,LocalBackendFrontendController),failure(String)}
    private let queue=DispatchQueue(label:"gaffer.backend-development065.owner",qos:.userInitiated)
    private var core:BackendDevelopmentCore?
    func perform(_ command:Command,origin:LocalOrigin,lease:BackendDevelopmentLease)async->ResultValue {
        await withCheckedContinuation { continuation in queue.async {
            do{continuation.resume(returning:try self.run(command,origin:origin,lease:lease))}
            catch{continuation.resume(returning:.failure("The disposable backend is unavailable. Inspect saved state or resume only its original initialization."))}
        }}
    }
    private func ownedCore(_ marker:BackendDevelopmentFiles.Marker)throws->BackendDevelopmentCore {
        if let core {guard core.genesis==marker.genesisID else{throw BackendDevelopmentFailure.corrupt};return core}
        let created=try BackendDevelopmentCore(marker:marker);core=created;return created
    }
    private func run(_ command:Command,origin:LocalOrigin,lease:BackendDevelopmentLease)throws->ResultValue {
        try lease.require(origin)
        let marker:BackendDevelopmentFiles.Marker
        switch command {
        case .inspect:
            switch try BackendDevelopmentFiles.inspect() {
            case .empty:guard core==nil else{throw BackendDevelopmentFailure.unavailable};return .empty
            case .initializing:return .initializing
            case .ready(let existing):marker=existing
            }
        case .initialize,.resumeOriginal:
            let original=try BackendDevelopmentFiles.prepareOriginal(resume:command == .resumeOriginal,authorize:{try lease.require(origin)})
            if original.phase == .ready{marker=original}
            else {
                let claims=BackendDevelopmentClaims()
                if try claims.load(accountKey:BackendDevelopmentFiles.accountKey)==nil {
                    let initial=try LocalAccountClaim(accountKey:BackendDevelopmentFiles.accountKey,genesisID:original.genesisID,phase:.initializing,revision:0,headHash:nil)
                    try lease.require(origin);try claims.addInitializing(initial)
                }
                let owner=try ownedCore(original)
                // ONLY this explicit original-initialization branch calls openAccount; ready startup never does.
                _=try owner.store.openAccount(authorize:{try lease.require(origin)})
                let capture=try owner.store.captureCurrent()
                try owner.store.requireCurrent(capture)
                marker=try BackendDevelopmentFiles.finishOriginal(original,capture:capture,authorize:{try lease.require(origin)})
            }
        }
        let owner=try ownedCore(marker),capture=try owner.store.captureCurrent()
        guard capture.draftScope==GameDataBundle.hash(Data(("local-ui-drafts:v1|"+marker.genesisID).utf8)) else{throw BackendDevelopmentFailure.corrupt}
        try lease.require(origin);try owner.store.requireCurrent(capture)
        let document=try owner.controller(origin:origin,lease:lease)
        try lease.require(origin);return .ready(owner,document)
    }
}

@MainActor internal final class BackendDevelopmentSession:ObservableObject {
    enum Phase {case checking,needsInitialization,needsOriginalInitialization,ready,unavailable(String)}
    @Published private(set) var phase:Phase = .checking
    @Published private(set) var webView:WKWebView?
    private let worker=BackendDevelopmentWorker(),lease=BackendDevelopmentLease()
    private let accountEpoch=UUID().uuidString.lowercased()
    private var ownerScene:UUID?,active=false,working=false,ticket=UUID()
    private var bridge:LocalBackendWebBridge?,controller:LocalBackendFrontendController?
    private var retainedCore:BackendDevelopmentCore?
    func permits(scene:UUID)->Bool {ownerScene==nil || ownerScene==scene}
    func owns(scene:UUID)->Bool {ownerScene==scene}
    func activate(scene:UUID) {
        guard permits(scene:scene) else{return}
        ownerScene=scene;active=true
        guard !working,webView==nil else{return};start(.inspect,scene:scene)
    }
    func suspend(scene:UUID) {
        guard ownerScene==scene else{return};active=false;ticket=UUID();working=false;revokeDocument()
    }
    func release(scene:UUID){guard ownerScene==scene else{return};suspend(scene:scene);ownerScene=nil}
    private func revokeDocument() {lease.invalidate();bridge?.invalidate();controller?.invalidate();bridge=nil;controller=nil;webView=nil}
    func initialize(scene:UUID){guard case .needsInitialization=phase else{return};start(.initialize,scene:scene)}
    func resumeOriginal(scene:UUID){start(.resumeOriginal,scene:scene)}
    func inspect(scene:UUID){start(.inspect,scene:scene)}
    private func start(_ command:BackendDevelopmentWorker.Command,scene:UUID) {
        guard ownerScene==scene,active,!working else{return}
        revokeDocument();working=true;phase = .checking;ticket=UUID();let original=ticket,origin=lease.begin(account:accountEpoch),worker=worker,lease=lease
        Task { @MainActor in
            let result=await worker.perform(command,origin:origin,lease:lease)
            guard self.ticket==original,self.ownerScene==scene,self.active,lease.isCurrent(origin)else{return}
            self.working=false
            switch result {
            case .empty:self.phase = .needsInitialization
            case .initializing:self.phase = .needsOriginalInitialization
            case .failure(let text):self.phase = .unavailable(text)
            case let .ready(core,document):
                do {
                    if let retained=self.retainedCore {guard retained === core else{throw BackendDevelopmentFailure.corrupt}}
                    self.retainedCore=core
                    let bridge=LocalBackendWebBridge(controller:document,current:{lease.isCurrent(origin)})
                    let configuration=try bridge.configuration(resourceRoot:core.webRoot,dataStore:WKWebsiteDataStore(forIdentifier:core.websiteID))
                    configuration.preferences.javaScriptCanOpenWindowsAutomatically=false
                    let view=WKWebView(frame:.zero,configuration:configuration);try bridge.bind(view)
                    guard self.ticket==original,self.active,lease.isCurrent(origin)else{bridge.invalidate();return}
                    self.controller=document;self.bridge=bridge;self.webView=view;self.phase = .ready
                    view.load(URLRequest(url:LocalBundledResourcePolicy.document))
                }catch{self.revokeDocument();self.phase = .unavailable("The verified development document could not be opened.")}
            }
        }
    }
}
#else
#error("BackendDevelopmentSession requires DEBUG Simulator development target only")
#endif
