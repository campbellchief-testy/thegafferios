import Foundation
import WebKit

@MainActor
final class ReadOnlyWebBridge: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate, WKUIDelegate {
    static let handler = "gafferReadOnly"
    let binding: String
    weak var view: WKWebView?
    private var loadDocument = UUID()
    private var documentFence = NativeLoadFence()
    let connection: NativeConnection
    init(connection: NativeConnection) throws {
        self.connection = connection
        binding = try NativeSecureRandom.operationID()
    }
    var injection: WKUserScript {
        // The binding identifies this view; authority still depends on actual WebKit frame/view/origin checks.
        let source = """
        (() => {
          const binding = '\(binding)';
          const post = (request) => window.webkit.messageHandlers.\(Self.handler).postMessage({...request, version: 1, binding});
          Object.defineProperty(window, 'gafferNative', {value: Object.freeze({version: 1, request: post}), writable: false, configurable: false});
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        Task { @MainActor in
            var trustedFrame = false
            do {
                let origin = message.frameInfo.securityOrigin
                let supplied = (message.body as? [String: Any])?["binding"] as? String ?? ""
                try TrustedGameFrame(mainFrame: message.frameInfo.isMainFrame, matchesView: message.webView === view,
                                     requestURL: message.frameInfo.request.url, originProtocol: origin.protocol,
                                     originHost: origin.host, originPort: origin.port, suppliedBinding: supplied).validate(expectedBinding: binding)
                let messageFence = documentFence
                let viewID = binding + ":" + loadDocument.uuidString
                try messageFence.requireValid()
                trustedFrame = true
                guard let broker = connection.broker else { throw SessionFailure.unconfigured }
                if CareerOfferReviewBridgeRequest.recognizes(message.body) {
                    let request=try CareerOfferReviewBridgeRequest(body:message.body,binding:binding)
                    let access=try await connection.loadAccess(accountID:request.accountID,epoch:request.epoch,viewID:viewID,documentFence:messageFence)
                    let result=try await connection.performOfferReview(request,access:access)
                    try access.requireValid();replyHandler(result.object,nil);return
                }
                if CareerDecisionBridgeRequest.recognizes(message.body){
                    let request=try CareerDecisionBridgeRequest(body:message.body,binding:binding)
                    let access=try await connection.loadAccess(accountID:request.accountID,epoch:request.epoch,viewID:viewID,documentFence:messageFence)
                    let result=try await connection.performClubDecision(request,access:access)
                    try access.requireValid();replyHandler(result.object,nil);return
                }
                if CareerWeeklyBridgeRequest.recognizes(message.body) {
                    let request = try CareerWeeklyBridgeRequest(body:message.body,binding:binding)
                    let access = try await connection.loadAccess(accountID:request.accountID,epoch:request.epoch,viewID:viewID,documentFence:messageFence)
                    let result = try await connection.performWeeklyAccounts(request,access:access)
                    try access.requireValid();replyHandler(result.object,nil);return
                }
                if CareerMatchBridgeRequest.recognizes(message.body) {
                    let request = try CareerMatchBridgeRequest(body:message.body,binding:binding)
                    let access = try await connection.loadAccess(accountID:request.accountID,epoch:request.epoch,viewID:viewID,documentFence:messageFence)
                    let result = try await connection.performFirstFriendly(request,access:access)
                    try access.requireValid(); replyHandler(result.object,nil)
                    return
                }
                if CareerLoadBridgeRequest.recognizes(message.body) {
                    let request = try CareerLoadBridgeRequest(body: message.body, binding: binding)
                    let access = try await connection.loadAccess(accountID: request.accountID, epoch: request.epoch, viewID: viewID, documentFence: messageFence)
                    let result = try await connection.performCareerLoad(request, access: access)
                    try access.requireValid()
                    replyHandler(try self.jsonObject(result), nil)
                    return
                }
                let request = try ReadBridgeRequest(body: message.body, binding: binding, configuration: await broker.configuration)
                switch request {
                case .status:
                    guard let gameStatus = await connection.gameStatus() else { throw SessionFailure.unconfigured }
                    try messageFence.requireValid()
                    var object = try self.jsonObject(gameStatus) as! [String: Any]
                    if object["account"] == nil { object["account"] = NSNull() }
                    replyHandler(object, nil)
                case .secureUUID:
                    try messageFence.requireValid()
                    replyHandler(["operationID": try NativeSecureRandom.operationID()], nil)
                case .read(let path, let accountID, let epoch):
                    guard await connection.permitsGameRead(accountID: accountID, epoch: epoch) else { throw SessionFailure.notSignedIn }
                    let before = await broker.status()
                    guard before.account?.id == accountID, before.epoch == epoch, !before.uncertainAuthentication else { throw SessionFailure.staleReply }
                    let reply: BrokerReply
                    if path == "/auth/me" { reply = try await connection.identityReadForGame(accountID: accountID, epoch: epoch) }
                    else { reply = try await broker.perform(.read(path: path, accountID: accountID, epoch: epoch)) }
                    await connection.refresh()
                    let after = await broker.status()
                    // Expiry/sign-out may invalidate an otherwise readable body. Never hydrate that body into the prior account.
                    guard after.account?.id == accountID, await broker.isCurrent(reply),
                          await connection.permitsGameRead(accountID: accountID, epoch: after.epoch) else { throw SessionFailure.staleReply }
                    try messageFence.requireValid()
                    if path == "/me/credits" { await connection.updateWalletRead(reply, accountID: accountID, epoch: after.epoch) }
                    guard await connection.permitsGameRead(accountID: accountID, epoch: after.epoch) else { throw SessionFailure.staleReply }
                    try messageFence.requireValid()
                    replyHandler(["status": reply.status, "headers": reply.headers, "body": String(decoding: reply.body, as: UTF8.self), "epoch": reply.epoch], nil)
                }
            } catch {
                if trustedFrame, (message.body as? [String: Any])?["action"] as? String == CareerLoadAction.check.rawValue { await connection.invalidateLoadConfirmation() }
                if trustedFrame, (message.body as? [String:Any])?["action"] as? String == CareerMatchAction.check.rawValue { await connection.invalidateMatchConfirmation() }
                if trustedFrame,(message.body as? [String:Any])?["action"] as? String == CareerWeeklyAction.check.rawValue { await connection.invalidateWeeklyConfirmation() }
                if trustedFrame,(message.body as? [String:Any])?["action"] as? String == CareerDecisionAction.check.rawValue{await connection.invalidateDecisionConfirmation()}
                if trustedFrame,(message.body as? [String:Any])?["action"] as? String == CareerOfferReviewAction.check.rawValue { await connection.invalidateOfferReviewConfirmation() }
                await connection.refresh()
                replyHandler(nil, (error as? SessionFailure)?.rawValue ?? (error as? CareerLoadBridgeFailure)?.rawValue ?? (error as? CareerMatchFailure)?.rawValue ?? (error as? CareerWeeklyFailure)?.rawValue ?? (error as? CareerDecisionFailure)?.rawValue ?? (error as? CareerOfferReviewFailure)?.rawValue ?? "native_bridge_failed")
            }
        }
    }
    func invalidateView() { documentFence.invalidate(); view = nil }
    private func documentChanged() { documentFence.invalidate(); documentFence = NativeLoadFence(); loadDocument = UUID() }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { documentChanged() }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { documentChanged() }
    // Normal in-document hash changes do not produce a provisional navigation or document commit.
    private func jsonObject<T: Encodable>(_ value: T) throws -> Any { try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        let allowed = navigationAction.targetFrame?.isMainFrame == true && url?.scheme == "gaffer" && url?.host == "app" &&
            url?.port == nil && url?.user == nil && url?.password == nil && url?.path == "/index.html" && url?.query == nil
        decisionHandler(allowed ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { nil }
}
