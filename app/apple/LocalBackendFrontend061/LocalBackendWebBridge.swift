import Foundation
import WebKit

/// Dormant transport adapter. Host integration must supply existing validated resources, profile store and SAME owner.
@MainActor internal final class LocalBackendWebBridge:NSObject,WKScriptMessageHandlerWithReply,WKScriptMessageHandler,WKNavigationDelegate,WKUIDelegate {
    static let handler="gafferBackend061",attemptHandler="gafferBackend061Blocked"
    let binding=UUID().uuidString.lowercased(),origin:LocalOrigin
    private let controller:LocalBackendFrontendController,current:()->Bool
    private var active=true,bound=false,busy=false,started=false,committed=false
    private weak var installed:WKUserContentController?
    private var resources:LocalBundledGame?
    private(set) var blockedRequestCount=0
    private weak var view:WKWebView?
    init(controller:LocalBackendFrontendController,current:@escaping()->Bool){self.controller=controller;origin=controller.origin;self.current=current}
    /// Explicit native profile data store; never default/shared selection, account initialization or URL proxy.
    func configuration(resourceRoot:URL,dataStore:WKWebsiteDataStore)throws->WKWebViewConfiguration {
        guard active,installed==nil else{throw LocalBackendFrontendFailure.contextInvalid}
        let config=WKWebViewConfiguration(),content=WKUserContentController(),scheme=try LocalBundledGame(root:resourceRoot)
        config.websiteDataStore=dataStore;config.userContentController=content
        config.setURLSchemeHandler(scheme,forURLScheme:"gaffer");resources=scheme;installed=content
        content.addScriptMessageHandler(self,contentWorld:.page,name:Self.handler)
        content.add(self,name:Self.attemptHandler)
        content.addUserScript(injection())
        return config
    }
    func bind(_ webView:WKWebView)throws {
        guard active,view==nil,let installed,webView.configuration.userContentController === installed else{throw LocalBackendFrontendFailure.contextInvalid}
        view=webView;webView.navigationDelegate=self;webView.uiDelegate=self
    }
    func injection()->WKUserScript {
        let token=String(data:try! LocalJSONValue.string(binding).encoded(),encoding:.utf8)!
        let source="""
        (()=>{'use strict';
        const binding=\(token), native=window.webkit.messageHandlers.gafferBackend061;
        const request=(message)=>native.postMessage(Object.assign({},message,{version:2,binding}));
        Object.defineProperty(window,'gafferBackend061',{value:Object.freeze({version:2,request}),writable:false,configurable:false});
        const blocked=()=>{try{window.webkit.messageHandlers.gafferBackend061Blocked.postMessage({});}catch(_){}};
        const denied=()=>{blocked();throw new Error('Network access is unavailable in the local game');};
        window.fetch=denied;window.XMLHttpRequest=function(){this.open=denied;this.send=denied;};
        window.WebSocket=function(){denied();};window.EventSource=function(){denied();};
        if(navigator.sendBeacon)navigator.sendBeacon=()=>{blocked();return false;};
        document.addEventListener('securitypolicyviolation',blocked);
        })();
        """
        return WKUserScript(source:source,injectionTime:.atDocumentStart,forMainFrameOnly:true)
    }
    func invalidate() {
        guard active else{return};active=false;controller.invalidate()
        if let view {
            view.stopLoading();view.configuration.userContentController.removeScriptMessageHandler(forName:Self.handler,contentWorld:.page)
            view.configuration.userContentController.removeScriptMessageHandler(forName:Self.attemptHandler)
            view.configuration.userContentController.removeAllUserScripts();view.navigationDelegate=nil;view.uiDelegate=nil
        }
        self.view=nil
    }
    private func live()->Bool {active && current() && controller.isCurrent(origin)}
    private func trusted(_ message:WKScriptMessage)->Bool {
        let source=message.frameInfo.securityOrigin
        return live() && committed && message.webView === view && message.frameInfo.isMainFrame && source.protocol == "gaffer" && source.host == "app" && source.port == 0 && LocalBundledResourcePolicy.trustedDocument(message.frameInfo.request.url)
    }
    private func failure(_ code:String,_ disposition:String)->Any? {
        try? JSONSerialization.jsonObject(with:LocalBackendFrontendReply.failure(code,disposition).wire.encoded(maximumBytes:2048))
    }
    func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage) {
        if message.name == Self.attemptHandler,trusted(message){blockedRequestCount=min(1_000_000,blockedRequestCount+1)}
    }
    private final class Prepared:@unchecked Sendable {
        let object:Any
        init(_ reply:LocalBackendFrontendReply)throws {
            guard !Thread.isMainThread else{throw LocalBackendFrontendFailure.projectionUnavailable}
            object=try JSONSerialization.jsonObject(with:reply.wire.encoded(maximumBytes:32*1024*1024))
        }
    }
    func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage,replyHandler:@escaping(Any?,String?)->Void) {
        guard trusted(message)else{replyHandler(failure("contextInvalid","contextInvalid"),nil);return}
        let request:LocalBackendFrontendRequest
        do{request=try LocalBackendFrontendRequest(body:message.body,binding:binding)}catch{replyHandler(failure("invalidRequest","rejectedBeforeAcceptance"),nil);return}
        guard request.origin == origin || (request.action == "localLibrary" && request.origin == nil && !bound)else{replyHandler(failure("contextInvalid","contextInvalid"),nil);return}
        guard !busy else{replyHandler(failure("busy","rejectedBeforeAcceptance"),nil);return}
        busy=true
        // Capture immutable document/controller/origin synchronously, BEFORE any await or queued execution.
        let originalBinding=binding,originalOrigin=origin,originalController=controller
        Task { @MainActor in
            defer{self.busy=false}
            guard self.live(),self.binding == originalBinding else{replyHandler(self.failure("contextInvalid","contextInvalid"),nil);return}
            let reply=await originalController.execute(request,origin:originalOrigin)
            let encoded:Prepared
            do {encoded=try await Task.detached(priority:.userInitiated){try Prepared(reply)}.value}
            catch {
                guard self.live(),self.binding == originalBinding,originalController.isCurrent(originalOrigin)else{replyHandler(self.failure("contextInvalid","contextInvalid"),nil);return}
                // Preserve existing fixed errors. Only proven mutating success becomes snapshotUnavailable.
                let fallback=reply.conversionFailure
                replyHandler(try? JSONSerialization.jsonObject(with:fallback.wire.encoded(maximumBytes:2048)),nil);return
            }
            // No await between the original-document/profile fence and delivery of public account data.
            guard self.live(),self.binding == originalBinding,originalController.isCurrent(originalOrigin)else{replyHandler(self.failure("contextInvalid","contextInvalid"),nil);return}
            if reply.isSuccess{self.bound=true}
            replyHandler(encoded.object,nil)
        }
    }
    func webView(_ webView:WKWebView,didStartProvisionalNavigation navigation:WKNavigation!){if started{invalidate()}else{started=true}}
    func webView(_ webView:WKWebView,didCommit navigation:WKNavigation!){if committed || !LocalBundledResourcePolicy.trustedDocument(webView.url){invalidate()}else{committed=true}}
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void) {
        let allowed=live() && action.targetFrame?.isMainFrame == true && LocalBundledResourcePolicy.trustedDocument(action.request.url) && (!committed || action.request.url?.fragment != nil)
        if !allowed{blockedRequestCount=min(1_000_000,blockedRequestCount+1)};decisionHandler(allowed ? .allow:.cancel)
    }
    func webView(_ webView:WKWebView,createWebViewWith configuration:WKWebViewConfiguration,for action:WKNavigationAction,windowFeatures:WKWindowFeatures)->WKWebView? {blockedRequestCount=min(1_000_000,blockedRequestCount+1);return nil}
}
