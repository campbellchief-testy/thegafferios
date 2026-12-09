import Foundation
import WebKit
import UniformTypeIdentifiers

/// Pure resource policy shared by the scheme handler and negative tests. Never a URL proxy.
enum LocalBundledResourcePolicy {
    static let document = URL(string:"gaffer://app/index.html")!
    static func trustedDocument(_ url:URL?) -> Bool {
        guard let u = url else {return false}
        return u.scheme == "gaffer" && u.host == "app" && u.port == nil && u.user == nil && u.password == nil && u.query == nil && u.path == "/index.html"
    }
    static func file(for url:URL,root:URL)throws->URL {
        guard root.isFileURL,url.scheme == "gaffer",url.host == "app",url.port == nil,url.user == nil,url.password == nil,url.query == nil,
              let encoded = URLComponents(url:url,resolvingAgainstBaseURL:false)?.percentEncodedPath,
              let path = encoded.removingPercentEncoding,path.hasPrefix("/"),!path.contains("%"),!path.contains("\\"),
              !path.split(separator:"/",omittingEmptySubsequences:false).contains(where:{$0 == "." || $0 == ".."}) else {throw LocalHostFailure.untrustedDocument}
        let base = root.standardizedFileURL.resolvingSymlinksInPath(),file = base.appendingPathComponent(String(path.dropFirst())).standardizedFileURL.resolvingSymlinksInPath()
        guard file.path.hasPrefix(base.path+"/"),file.isFileURL else {throw LocalHostFailure.untrustedDocument};return file
    }
    static let csp = "default-src 'none'; script-src 'self' gaffer://app; style-src 'self' gaffer://app 'unsafe-inline'; img-src 'self' gaffer://app data: blob:; font-src 'self' gaffer://app data:; connect-src 'none'; media-src 'self' gaffer://app blob:; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'"
}
/// Immutable prepared bytes/response; all filesystem and HTML work occurs on a worker.
struct LocalPreparedResource {let response:HTTPURLResponse,data:Data}
@MainActor final class LocalBundledGame:NSObject,WKURLSchemeHandler {
    let root:URL
    private var pending:[ObjectIdentifier:UUID] = [:]
    init(root:URL) throws {guard root.isFileURL else {throw LocalHostFailure.invalidConfiguration};self.root = root}
    nonisolated static func read(url:URL,root:URL)throws->LocalPreparedResource {
        guard !Thread.isMainThread else {throw LocalHostFailure.invalidConfiguration}
        let file = try LocalBundledResourcePolicy.file(for:url,root:root)
        let size = try file.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey]);guard size.isRegularFile == true,let bytes = size.fileSize,bytes <= 16*1024*1024 else {throw LocalHostFailure.untrustedDocument}
        var data = try Data(contentsOf:file)
        let mime = UTType(filenameExtension:file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        if file.pathExtension == "html" {
            guard var html = String(data:data,encoding:.utf8),let head = html.range(of:"<head>",options:.caseInsensitive) else {throw LocalHostFailure.untrustedDocument}
            html.insert(contentsOf:"<meta http-equiv=\"Content-Security-Policy\" content=\"\(LocalBundledResourcePolicy.csp)\">",at:head.upperBound);data = Data(html.utf8)
        }
        guard let response = HTTPURLResponse(url:url,statusCode:200,httpVersion:"HTTP/1.1",headerFields:["Content-Type":mime,"Content-Security-Policy":LocalBundledResourcePolicy.csp,"X-Content-Type-Options":"nosniff","Cache-Control":"no-store"]) else {throw LocalHostFailure.untrustedDocument}
        return LocalPreparedResource(response:response,data:data)
    }
    /// Native-only entry also permits deterministic stopped-task tests without a WebKit view.
    @discardableResult func begin(_ task:WKURLSchemeTask)->Task<Void,Never> {
        let id = ObjectIdentifier(task as AnyObject),stamp = UUID(),root = root
        pending[id] = stamp
        let url = task.request.url,method = task.request.httpMethod
        return Task { @MainActor in
            let result = await Task.detached(priority:.userInitiated) { ()->Result<LocalPreparedResource,Error> in
                Result {
                    guard let url = url,method == nil || method == "GET" else {throw LocalHostFailure.untrustedDocument}
                    return try Self.read(url:url,root:root)
                }
            }.value
            // stop and callbacks share MainActor; no await after this exact task-generation check.
            guard self.pending[id] == stamp else {return};self.pending.removeValue(forKey:id)
            switch result {
            case let .success(value):task.didReceive(value.response);task.didReceive(value.data);task.didFinish()
            case .failure:task.didFailWithError(URLError(.noPermissionsToReadFile))
            }
        }
    }
    func cancel(_ task:WKURLSchemeTask) {pending.removeValue(forKey:ObjectIdentifier(task as AnyObject))}
    func webView(_ webView:WKWebView,start task:WKURLSchemeTask) {begin(task)}
    func webView(_ webView:WKWebView,stop task:WKURLSchemeTask) {cancel(task)}
}
/// F1 disposition comes from actual native action/result, never an encoding error's text.
enum LocalBridgeFailurePolicy {
    static let mutatingActions:Set<String> = ["createLocalCareer","loadLocalCareer","playLocalFirstFriendly","playLocalNextFriendly","processLocalWeekly","acknowledgeLocalWeekly","renewLocalExpiredPlayer","releaseLocalExpiredPlayer","signLocalTrialist","retainLocalTrialist","releaseLocalTrialist","keepLocalOffersOpen","saveLocalCareer","finishLocalPendingAction"]
    static func conversionFailure(action:String,reply:LocalControllerReply)->LocalControllerReply {
        switch reply {
        case .library,.advice:return .readUnavailable("projectionUnavailable")
        case .snapshot:return mutatingActions.contains(action) ? .snapshotUnavailable("projectionUnavailable") : .readUnavailable("projectionUnavailable")
        default:return reply // In particular, never downgrade uncertainty or reclassify an original fixed failure.
        }
    }
}

/// Foundation's immutable JSON object is transferred only after complete off-main preparation.
final class LocalPreparedBridgeReply:@unchecked Sendable {
    let object:Any
    let preparedOffMain:Bool
    private init(_ reply:LocalControllerReply)throws {
        preparedOffMain = !Thread.isMainThread
        guard preparedOffMain else {throw LocalHostFailure.invalidConfiguration}
        object = try JSONSerialization.jsonObject(with:reply.wireEnvelope.encoded(maximumBytes:32*1024*1024))
    }
    static func prepare(_ reply:LocalControllerReply)async throws->LocalPreparedBridgeReply {
        try await Task.detached(priority:.userInitiated){try LocalPreparedBridgeReply(reply)}.value
    }
    @MainActor static func prepareForDelivery(_ reply:LocalControllerReply,current:()->Bool)async throws->LocalPreparedBridgeReply? {
        let prepared = try await prepare(reply)
        return current() ? prepared : nil
    }
}

/// Every message captures this immutable document/controller/origin synchronously BEFORE Task/await.
@MainActor final class LocalGameWebBridge:NSObject,WKScriptMessageHandlerWithReply,WKScriptMessageHandler,WKNavigationDelegate,WKUIDelegate {
    static let handler = "gafferLocal",attemptHandler = "gafferLocalBlocked"
    let binding = UUID().uuidString.lowercased(),origin:LocalOrigin
    private let controller:LocalGameController,resolver:LocalSetupResolver
    private let current:()->Bool,signOut:()async->LocalControllerReply?
    private var active = true,bound = false,busy = false,started = false,committed = false
    private(set) var blockedRequestCount = 0
    weak var view:WKWebView?
    init(controller:LocalGameController,resolver:LocalSetupResolver,origin:LocalOrigin,current:@escaping()->Bool,signOut:@escaping()async->LocalControllerReply?) {
        self.controller = controller;self.resolver = resolver;self.origin = origin;self.current = current;self.signOut = signOut
    }
    var injection:WKUserScript {
        let source = """
        (()=>{const binding='\(binding)';
        const blocked=()=>{window.webkit.messageHandlers.\(Self.attemptHandler).postMessage(1);};
        const request=(value)=>{if(!value||typeof value!=='object'||Array.isArray(value)||'binding' in value||'version' in value)return Promise.reject(new Error('invalidRequest'));return window.webkit.messageHandlers.\(Self.handler).postMessage({...value,version:1,binding});};
        Object.defineProperty(window,'gafferLocal',{value:Object.freeze({version:1,request}),writable:false,configurable:false});
        const deny=()=>{blocked();throw new Error('Local game network disabled');};
        Object.defineProperty(window,'fetch',{value:()=>{blocked();return Promise.reject(new Error('Local game network disabled'));},writable:false,configurable:false});
        XMLHttpRequest.prototype.open=deny;window.WebSocket=deny;window.EventSource=deny;
        if(navigator.sendBeacon)navigator.sendBeacon=()=>{blocked();return false;};
        document.addEventListener('securitypolicyviolation',blocked);
        })();
        """
        return WKUserScript(source:source,injectionTime:.atDocumentStart,forMainFrameOnly:true)
    }
    func invalidate() {
        guard active else {return};active = false;controller.context.invalidate()
        if let v = view {v.stopLoading();v.configuration.userContentController.removeScriptMessageHandler(forName:Self.handler,contentWorld:.page);v.configuration.userContentController.removeScriptMessageHandler(forName:Self.attemptHandler,contentWorld:.page);v.configuration.userContentController.removeAllUserScripts();v.navigationDelegate = nil;v.uiDelegate = nil}
        view = nil
    }
    private func live() -> Bool {active && current() && controller.context.current() == origin}
    private func trusted(_ message:WKScriptMessage)->Bool {
        let o = message.frameInfo.securityOrigin
        return live() && committed && message.webView === view && message.frameInfo.isMainFrame && o.protocol == "gaffer" && o.host == "app" && o.port == 0 && LocalBundledResourcePolicy.trustedDocument(message.frameInfo.request.url)
    }
    func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage) {
        if message.name == Self.attemptHandler,trusted(message) {blockedRequestCount = min(blockedRequestCount+1,1_000_000)}
    }
    private func object(_ reply:LocalControllerReply)throws->Any {
        // Only fixed tiny failure envelopes may be prepared inline. Public data MUST use the worker.
        guard reply.successEnvelope == nil else {throw LocalHostFailure.invalidConfiguration}
        return try JSONSerialization.jsonObject(with:reply.wireEnvelope.encoded(maximumBytes:2048))
    }
    func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage,replyHandler:@escaping(Any?,String?)->Void) {
        // Never defer reading message/current identity until the asynchronous body begins.
        guard trusted(message) else {replyHandler(try? object(.staleContext),nil);return}
        let request:LocalBridgeRequest
        do {request = try LocalBridgeRequest(body:message.body,binding:binding)} catch {replyHandler(try? object(.rejectedBeforeAcceptance("invalidRequest")),nil);return}
        guard request.origin == origin || (request.action == "localLibrary" && request.origin == nil && !bound) else {replyHandler(try? object(.staleContext),nil);return}
        guard !busy else {replyHandler(try? object(.rejectedBeforeAcceptance("busy")),nil);return}
        busy = true
        if request.action == "nativeSignOut" {
            Task { @MainActor in
                defer{self.busy = false}
                guard self.live() else {replyHandler(try? self.object(.staleContext),nil);return}
                // Coordinator revokes this document before IO, then returns success ONLY after tombstone readback.
                // It proves its original transition ticket; no account data crosses the revoked document.
                if let failure = await self.signOut() {replyHandler(try? self.object(failure),nil)}
                else {replyHandler(["kind":"identityTransition"],nil)}
            }
            return
        }
        let capturedOrigin = origin,capturedController = controller
        Task { @MainActor in
            defer{self.busy = false}
            guard self.live() else {replyHandler(try? self.object(.staleContext),nil);return}
            let reply:LocalControllerReply
            switch request.action {
            case "localLibrary":reply = await capturedController.inspect(origin:capturedOrigin,library:true)
            case "resumeLocalCareer":reply = await capturedController.inspect(origin:capturedOrigin)
            case "loadLocalCareer":reply = await capturedController.load(careerID:request.careerID!,expectedAccountRevision:request.revision!,origin:capturedOrigin)
            case "localTeamAdvice":reply = await capturedController.teamAdvice(careerID:request.careerID!,expectedAccountRevision:request.revision!,formation:request.fields["formation"]!.string!,origin:capturedOrigin)
            case "finishLocalPendingAction":reply = await capturedController.finishPending(expectedAccountRevision:request.revision!,origin:capturedOrigin)
            default:
                do {let action = try request.gameAction(resolver:self.resolver);reply = await capturedController.perform(action,careerID:request.careerID,expectedAccountRevision:request.revision!,origin:capturedOrigin)}
                catch {reply = .rejectedBeforeAcceptance(request.action == "createLocalCareer" ? "invalidSetupOption" : "invalidRequest")}
            }
            guard self.live() else {replyHandler(try? self.object(.staleContext),nil);return}
            do {
                // The asynchronous conversion may outlive scene/account/document replacement.
                guard let prepared = try await LocalPreparedBridgeReply.prepareForDelivery(reply,current:{self.live()}) else {replyHandler(try? self.object(.staleContext),nil);return}
                if case .library = reply {self.bound = true}
                replyHandler(prepared.object,nil)
            } catch {
                guard self.live() else {replyHandler(try? self.object(.staleContext),nil);return}
                replyHandler(try? self.object(LocalBridgeFailurePolicy.conversionFailure(action:request.action,reply:reply)),nil)
            }
        }
    }
    func webView(_ webView:WKWebView,didStartProvisionalNavigation navigation:WKNavigation!) {if started {invalidate()} else {started = true}}
    func webView(_ webView:WKWebView,didCommit navigation:WKNavigation!) {if committed {invalidate()} else {committed = true}}
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void) {
        let allowed = live() && action.targetFrame?.isMainFrame == true && LocalBundledResourcePolicy.trustedDocument(action.request.url) && (!committed || action.request.url?.fragment != nil)
        if !allowed {blockedRequestCount = min(blockedRequestCount+1,1_000_000)}
        decisionHandler(allowed ? .allow : .cancel)
    }
    func webView(_ webView:WKWebView,createWebViewWith configuration:WKWebViewConfiguration,for action:WKNavigationAction,windowFeatures:WKWindowFeatures)->WKWebView? {blockedRequestCount = min(blockedRequestCount+1,1_000_000);return nil}
}
