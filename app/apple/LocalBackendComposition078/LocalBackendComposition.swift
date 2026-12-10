import Foundation
import UniformTypeIdentifiers
import WebKit
import Darwin

/// Immutable local-resource host retained after the legacy controller bridge is removed.
internal enum LocalBundledResourcePolicy {
    static let document=URL(string:"gaffer://app/index.html")!
    static func trustedDocument(_ url:URL?)->Bool {
        guard let value=url else{return false}
        return value.scheme == "gaffer" && value.host == "app" && value.port == nil && value.user == nil && value.password == nil && value.query == nil && value.path == "/index.html"
    }
    static func file(for url:URL,root:URL)throws->URL {
        guard root.isFileURL,url.scheme == "gaffer",url.host == "app",url.port == nil,url.user == nil,url.password == nil,url.query == nil,
              let encoded=URLComponents(url:url,resolvingAgainstBaseURL:false)?.percentEncodedPath,
              let path=encoded.removingPercentEncoding,path.hasPrefix("/"),!path.contains("%"),!path.contains("\\"),
              !path.split(separator:"/",omittingEmptySubsequences:false).contains(where:{$0 == "." || $0 == ".."}) else{throw LocalHostFailure.untrustedDocument}
        let base=root.standardizedFileURL.resolvingSymlinksInPath(),candidate=base.appendingPathComponent(String(path.dropFirst())).standardizedFileURL.resolvingSymlinksInPath()
        guard candidate.path.hasPrefix(base.path+"/"),candidate.isFileURL else{throw LocalHostFailure.untrustedDocument}
        return candidate
    }
    static let csp="default-src 'none'; script-src 'self' gaffer://app; style-src 'self' gaffer://app 'unsafe-inline'; img-src 'self' gaffer://app data: blob:; font-src 'self' gaffer://app data:; connect-src 'none'; media-src 'self' gaffer://app blob:; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'"
}
internal struct LocalPreparedResource {let response:HTTPURLResponse,data:Data}
@MainActor internal final class LocalBundledGame:NSObject,WKURLSchemeHandler {
    let root:URL
    private var pending:[ObjectIdentifier:UUID]=[:]
    init(root:URL)throws{guard root.isFileURL else{throw LocalHostFailure.invalidConfiguration};self.root=root}
    nonisolated static func read(url:URL,root:URL)throws->LocalPreparedResource {
        guard !Thread.isMainThread else{throw LocalHostFailure.invalidConfiguration}
        let file=try LocalBundledResourcePolicy.file(for:url,root:root)
        let size=try file.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey]);guard size.isRegularFile == true,let bytes=size.fileSize,bytes <= 16*1024*1024 else{throw LocalHostFailure.untrustedDocument}
        var data=try Data(contentsOf:file);let mime=UTType(filenameExtension:file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        if file.pathExtension == "html" {guard var html=String(data:data,encoding:.utf8),let head=html.range(of:"<head>",options:.caseInsensitive)else{throw LocalHostFailure.untrustedDocument};html.insert(contentsOf:"<meta http-equiv=\"Content-Security-Policy\" content=\"\(LocalBundledResourcePolicy.csp)\">",at:head.upperBound);data=Data(html.utf8)}
        guard let response=HTTPURLResponse(url:url,statusCode:200,httpVersion:"HTTP/1.1",headerFields:["Content-Type":mime,"Content-Security-Policy":LocalBundledResourcePolicy.csp,"X-Content-Type-Options":"nosniff","Cache-Control":"no-store"])else{throw LocalHostFailure.untrustedDocument}
        return LocalPreparedResource(response:response,data:data)
    }
    @discardableResult func begin(_ task:WKURLSchemeTask)->Task<Void,Never> {
        let id=ObjectIdentifier(task as AnyObject),stamp=UUID(),root=root;pending[id]=stamp
        let url=task.request.url,method=task.request.httpMethod
        return Task{@MainActor in
            let result=await Task.detached(priority:.userInitiated){()->Result<LocalPreparedResource,Error> in Result{guard let url=url,method == nil || method == "GET" else{throw LocalHostFailure.untrustedDocument};return try Self.read(url:url,root:root)}}.value
            guard self.pending[id] == stamp else{return};self.pending.removeValue(forKey:id)
            switch result {case let .success(value):task.didReceive(value.response);task.didReceive(value.data);task.didFinish();case .failure:task.didFailWithError(URLError(.noPermissionsToReadFile))}
        }
    }
    func cancel(_ task:WKURLSchemeTask){pending.removeValue(forKey:ObjectIdentifier(task as AnyObject))}
    func webView(_ webView:WKWebView,start task:WKURLSchemeTask){begin(task)}
    func webView(_ webView:WKWebView,stop task:WKURLSchemeTask){cancel(task)}
}

internal enum LocalBackendCompositionFailure:Error,Equatable {
    case blocked(String)
}

/// One app-owned backend authority. Documents borrow it; WK recreation never replaces it.
internal final class LocalBackendComposition:@unchecked Sendable {
    internal struct Document {
        let controller:LocalBackendFrontendController
        let origin:LocalOrigin
        let draftScope:String
        let webRoot:URL
    }
    private final class Lease:@unchecked Sendable {
        private let lock=NSLock()
        private var current:LocalOrigin?
        func begin(account:String)->LocalOrigin {lock.lock();defer{lock.unlock()};let value=LocalOrigin(nativeAccountEpoch:account,viewEpoch:UUID().uuidString.lowercased());current=value;return value}
        func invalidate(){lock.lock();current=nil;lock.unlock()}
        func require(_ value:LocalOrigin)throws {lock.lock();defer{lock.unlock()};guard current==value else{throw LocalBackendFrontendFailure.contextInvalid}}
        func isCurrent(_ value:LocalOrigin)->Bool {lock.lock();defer{lock.unlock()};return current==value}
    }
    private struct Resources {
        let bundle:GameDataBundle,bootstrap:LocalBackendBootstrap,webRoot:URL
        static func load()throws->Self {
            let app=Bundle.main
            guard let manifest=app.url(forResource:"BackendRules-v1",withExtension:"json"),let world=app.url(forResource:"next-world-v1",withExtension:"json"),let countries=app.url(forResource:"countries-v1",withExtension:"json"),let receipt=app.url(forResource:"BackendProductionBuildReceipt",withExtension:"json"),let base=app.resourceURL else{throw LocalBackendCompositionFailure.blocked("backendResourcesUnavailable")}
            let manifestData=try Data(contentsOf:manifest),worldData=try Data(contentsOf:world),countryData=try Data(contentsOf:countries)
            let bootstrap=try LocalBackendBootstrap(manifestData:manifestData,worldData:worldData,countryData:countryData)
            let build=try LocalJSONValue.decode(Data(contentsOf:receipt),maximumBytes:1024*1024)
            guard build["schema_version"] == .integer(1),build["bundle_id"] == .string(app.bundleIdentifier ?? ""),build["backend_payload_sha256"] == .string(bootstrap.context.fingerprint)else{throw LocalBackendCompositionFailure.blocked("backendResourcesUnavailable")}
            let web=base.appendingPathComponent("Web",isDirectory:true);_=try LocalBundledResourcePolicy.file(for:LocalBundledResourcePolicy.document,root:web)
            return Self(bundle:try GameDataBundle(data:worldData),bootstrap:bootstrap,webRoot:web)
        }
    }
    private final class Core {
        let accountKey:String,store:LocalSQLiteGameStore,authority:LocalBackendAuthority,resources:Resources
        init(accountKey:String,store:LocalSQLiteGameStore,resources:Resources)throws {self.accountKey=accountKey;self.store=store;self.resources=resources;authority=try resources.bootstrap.makeAuthority(store:store)}
    }
    #if DEBUG && targetEnvironment(simulator)
    private final class DisposableClaims:LocalAccountClaimStore {
        private let lock=NSLock();private var value:LocalAccountClaim?
        func load(accountKey:String)throws->LocalAccountClaim? {lock.lock();defer{lock.unlock()};guard value==nil || value?.accountKey==accountKey else{throw LocalStoreFailure.claimUnavailable};return value}
        func addInitializing(_ claim:LocalAccountClaim)throws {lock.lock();defer{lock.unlock()};guard value==nil,claim.origin == .file,claim.phase == .initializing else{throw LocalStoreFailure.claimUnavailable};value=claim}
        func replace(expected:LocalAccountClaim,with next:LocalAccountClaim)throws {lock.lock();defer{lock.unlock()};guard value==expected,next.accountKey==expected.accountKey,next.genesisID==expected.genesisID,next.origin == .file,next.phase == .ready,next.revision>expected.revision else{throw LocalStoreFailure.claimUnavailable};value=next}
    }
    private final class DisposableProvider {
        let root=URL(fileURLWithPath:NSTemporaryDirectory(),isDirectory:true).appendingPathComponent("gaffer-production078-"+UUID().uuidString.lowercased(),isDirectory:true)
        let accountKey=GameDataBundle.hash(Data("gaffer:production078:disposable:v1".utf8)),claims=DisposableClaims()
        var core:Core?
        func initialize(resources:Resources,authorize:()throws->Void)throws->Core {
            if let core{return core}
            try authorize();try FileManager.default.createDirectory(at:root,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            let store=try LocalSQLiteGameStore(root:root,accountKey:accountKey,claims:claims,protection:.temporaryTestPOSIX)
            _=try store.openAccount(authorize:authorize);let created=try Core(accountKey:accountKey,store:store,resources:resources);core=created;return created
        }
    }
    private let disposable=DisposableProvider()
    #endif
    private let queue=DispatchQueue(label:"gaffer.production078.composition",qos:.userInitiated),lease=Lease()
    private var resources:Resources?,core:Core?

    func invalidateDocument(){lease.invalidate()}
    func isCurrent(_ origin:LocalOrigin)->Bool {lease.isCurrent(origin)}
    func releaseAccount(){lease.invalidate();queue.sync{core=nil}}
    func open(mode:LocalHostMode,user:String,credential:LocalAppleIdentityAdmission079.CredentialEvidence,initializeDisposable:Bool=false,authorize:@escaping()throws->Void)async throws->Document {
        try await withCheckedThrowingContinuation { continuation in queue.async {
            do{continuation.resume(returning:try self.openSync(mode:mode,user:user,credential:credential,initializeDisposable:initializeDisposable,authorize:authorize))}
            catch{continuation.resume(throwing:error)}
        }}
    }
    private func openSync(mode:LocalHostMode,user:String,credential:LocalAppleIdentityAdmission079.CredentialEvidence,initializeDisposable:Bool,authorize:()throws->Void)throws->Document {
        try authorize();let loaded:Resources
        if let resources{loaded=resources}else{loaded=try Resources.load();resources=loaded}
        let selected:Core
        #if DEBUG && targetEnvironment(simulator)
        if mode == .simulatorDevelopment {
            guard initializeDisposable || disposable.core != nil else{throw LocalBackendCompositionFailure.blocked("disposableInitializationRequired")}
            selected=try disposable.initialize(resources:loaded,authorize:authorize)
        }else {
            selected=try official(mode:mode,user:user,credential:credential,resources:loaded,authorize:authorize)
        }
        #else
        selected=try official(mode:mode,user:user,credential:credential,resources:loaded,authorize:authorize)
        #endif
        if let core {guard core === selected else{throw LocalBackendCompositionFailure.blocked("profileChanged")}}else{core=selected}
        let capture=try selected.store.captureCurrent();try selected.store.requireCurrent(capture);try authorize()
        lease.invalidate();let origin=lease.begin(account:selected.accountKey)
        let controller=try LocalBackendFrontendController(store:selected.store,authority:selected.authority,bundle:loaded.bundle,catalogue:loaded.bootstrap.catalogue,ruleContext:loaded.bootstrap.context,origin:origin,authorize:{try self.lease.require($0)})
        return Document(controller:controller,origin:origin,draftScope:capture.draftScope,webRoot:loaded.webRoot)
    }
    private func official(mode:LocalHostMode,user:String,credential:LocalAppleIdentityAdmission079.CredentialEvidence,resources:Resources,authorize:()throws->Void)throws->Core {
        let key=try mode.accountKey(userID:user)
        if let core {guard core.accountKey==key else{throw LocalBackendCompositionFailure.blocked("profileChanged")};return core}
        let claims=LocalKeychainAccountClaims(),existing=try LocalGameStoragePolicy.existingApplicationRoot(mode:mode)
        if existing == nil {
            guard try claims.load(accountKey:key)==nil else{throw LocalBackendCompositionFailure.blocked("sqliteRecoveryRequired")}
            let action=LocalAppleIdentityAdmission079.decide(credential:credential,storage:.emptyWithoutClaim)
            guard action == .initializeFresh else{throw blocked(action)}
            let root=try LocalGameStoragePolicy.applicationRoot(mode:mode)
            return try initializeFresh(root:root,key:key,claims:claims,resources:resources,authorize:authorize)
        }
        let root=existing!,selection:LocalNativeStoreDispatcher.Selection
        do{selection=try LocalNativeStoreDispatcher.inspect(root:root,accountKey:key,claims:claims,authorize:authorize)}
        catch let error as LocalHostFailure{throw error}
        catch{throw LocalBackendCompositionFailure.blocked("sqliteRecoveryRequired")}
        let store:LocalSQLiteGameStore
        switch selection {
        case .sqlite(let receipt):store=try receipt.makeStore()
        case .nativeSQLite(let receipt):store=try receipt.makeStore()
        case .legacy:throw LocalBackendCompositionFailure.blocked("sqliteMigrationRequired")
        case .needsOriginalResume(let reason):
            switch reason {
            case .uninitialized:
                do{try requireEmptyOrAbsentNamespaces(root:root,key:key)}catch{throw LocalBackendCompositionFailure.blocked("sqliteRecoveryRequired")}
                let action=LocalAppleIdentityAdmission079.decide(credential:credential,storage:.emptyWithoutClaim)
                guard action == .initializeFresh else{throw blocked(action)}
                return try initializeFresh(root:root,key:key,claims:claims,resources:resources,authorize:authorize)
            case .initializingNative:
                guard LocalAppleIdentityAdmission079.decide(credential:credential,storage:.initializingNative) == .resumeOriginal else{throw LocalBackendCompositionFailure.blocked("sqliteOriginalResumeRequired")}
                return try resumeOriginal(root:root,key:key,claims:claims,resources:resources,authorize:authorize)
            case .initializingFile:throw LocalBackendCompositionFailure.blocked("sqliteOriginalResumeRequired")
            case .switchingOrigin,.missingLegacyHead,.unlatchedSQLite,.conflictingPointer:throw LocalBackendCompositionFailure.blocked("sqliteRecoveryRequired")
            }
        }
        return try Core(accountKey:key,store:store,resources:resources)
    }
    private func blocked(_ action:LocalAppleIdentityAdmission079.Action)->LocalBackendCompositionFailure {
        if case let .blocked(code)=action{return .blocked(code)}
        return .blocked("sqliteRecoveryRequired")
    }
    /// Read-only preflight. Missing fixed namespaces are empty; existing namespaces must be Complete and lock-only.
    private func requireEmptyOrAbsentNamespaces(root:URL,key:String)throws {
        try LocalAccountOriginFiles.directory(root)
        for name in [key,"gaffer-sqlite-"+key] {
            let url=root.appendingPathComponent(name,isDirectory:true);var info=stat()
            if lstat(url.path,&info) != 0 {guard errno==ENOENT else{throw LocalStoreFailure.inaccessible};continue}
            try LocalAccountOriginFiles.requireCompleteDirectory(url);try LocalAccountOriginFiles.requireEmptyNativeDirectory(url)
        }
    }
    private func initializeFresh(root:URL,key:String,claims:LocalKeychainAccountClaims,resources:Resources,authorize:()throws->Void)throws->Core {
        do {
            let receipt=try LocalSQLiteOriginActivation(root:root,accountKey:key,claims:claims).initializeFresh(authorize:authorize)
            return try Core(accountKey:key,store:receipt.makeStore(),resources:resources)
        }catch let error as LocalHostFailure{throw error}
        catch{throw LocalBackendCompositionFailure.blocked("sqliteRecoveryRequired")}
    }
    private func resumeOriginal(root:URL,key:String,claims:LocalKeychainAccountClaims,resources:Resources,authorize:()throws->Void)throws->Core {
        do {
            let completion=try LocalSQLiteOriginActivation(root:root,accountKey:key,claims:claims).resumeOriginal(authorize:authorize)
            guard case let .native(receipt)=completion else{throw LocalBackendCompositionFailure.blocked("sqliteRecoveryRequired")}
            return try Core(accountKey:key,store:receipt.makeStore(),resources:resources)
        }catch let error as LocalHostFailure{throw error}
        catch let error as LocalBackendCompositionFailure{throw error}
        catch{throw LocalBackendCompositionFailure.blocked("sqliteOriginalResumeRequired")}
    }
}
