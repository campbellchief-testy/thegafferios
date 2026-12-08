import SwiftUI
import AuthenticationServices
import CryptoKit
import Security

@MainActor final class LocalAppleAuthorization:NSObject,ASAuthorizationControllerDelegate,ASAuthorizationControllerPresentationContextProviding {
    private let anchor:ASPresentationAnchor
    private let ticket:LocalIdentityTicket
    private let authority:LocalIdentityAuthority
    private var controller:ASAuthorizationController?, continuation:CheckedContinuation<String,Error>?
    private var expectedState:String?
    private(set) var isPresenting = false
    init(anchor:ASPresentationAnchor,ticket:LocalIdentityTicket,authority:LocalIdentityAuthority) { self.anchor = anchor;self.ticket = ticket;self.authority = authority }
    private var available:Bool {
        #if os(macOS)
        return anchor.isVisible
        #else
        return anchor.windowScene != nil && !anchor.isHidden
        #endif
    }
    private static func random() throws -> Data {
        var bytes = [UInt8](repeating:0,count:32)
        guard SecRandomCopyBytes(kSecRandomDefault,bytes.count,&bytes) == errSecSuccess else { throw LocalHostFailure.identityUnavailable }
        return Data(bytes)
    }
    func authorize() async throws -> String {
        guard continuation == nil,available else { throw LocalHostFailure.cancelled };try authority.require(ticket)
        let state = try Self.random().base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
        let nonce = try Self.random();expectedState = state
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                self.continuation = continuation
                let request = ASAuthorizationAppleIDProvider().createRequest();request.requestedScopes = []
                request.state = state;request.nonce = SHA256.hash(data:nonce).map{String(format:"%02x",$0)}.joined()
                let controller = ASAuthorizationController(authorizationRequests:[request]);self.controller = controller
                controller.delegate = self;controller.presentationContextProvider = self;isPresenting = true;controller.performRequests()
            }
        } onCancel: { Task { @MainActor [weak self] in self?.cancel() } }
    }
    func cancel() { let pending = continuation;continuation = nil;let old = controller;controller = nil;expectedState = nil;isPresenting = false;old?.cancel();pending?.resume(throwing:LocalHostFailure.cancelled) }
    func presentationAnchor(for controller:ASAuthorizationController) -> ASPresentationAnchor { anchor }
    func authorizationController(controller:ASAuthorizationController,didCompleteWithAuthorization authorization:ASAuthorization) {
        guard self.controller === controller,let pending = continuation else { return }
        continuation = nil;self.controller = nil;isPresenting = false
        defer { expectedState = nil }
        do {
            try authority.require(ticket)
            guard available,let credential = authorization.credential as? ASAuthorizationAppleIDCredential,credential.state == expectedState,
                  LocalHostMode.validUser(credential.user) else { throw LocalHostFailure.identityUnavailable }
            // Native framework credential provenance is authoritative. No token/code exchange or JWT identity parsing.
            pending.resume(returning:credential.user)
        } catch { pending.resume(throwing:error) }
    }
    func authorizationController(controller:ASAuthorizationController,didCompleteWithError error:Error) {
        guard self.controller === controller,let pending = continuation else { return }
        continuation = nil;self.controller = nil;expectedState = nil;isPresenting = false
        pending.resume(throwing:(error as? ASAuthorizationError)?.code == .canceled ? LocalHostFailure.cancelled : .identityUnavailable)
    }
    enum CredentialState { case authorized,revoked,notFound,transferred,unknown }
    static func credentialState(userID:String,ticket:LocalIdentityTicket,authority:LocalIdentityAuthority) async throws -> CredentialState {
        try authority.require(ticket)
        return try await withCheckedThrowingContinuation { continuation in
            ASAuthorizationAppleIDProvider().getCredentialState(forUserID:userID) { state,error in
                do {
                    try authority.require(ticket);guard error == nil else { throw LocalHostFailure.identityUnavailable }
                    let value:CredentialState
                    switch state { case .authorized:value = .authorized;case .revoked:value = .revoked;case .notFound:value = .notFound;case .transferred:value = .transferred;@unknown default:value = .unknown }
                    continuation.resume(returning:value)
                } catch { continuation.resume(throwing:error) }
            }
        }
    }
}
#if os(macOS)
struct LocalAppleSignInButton:NSViewRepresentable {
    let action:(ASPresentationAnchor)->Void
    @Environment(\.isEnabled) private var isEnabled
    func makeCoordinator()->Coordinator { Coordinator(action:action) }
    func makeNSView(context:Context)->ASAuthorizationAppleIDButton { let b = ASAuthorizationAppleIDButton(authorizationButtonType:.signIn,authorizationButtonStyle:.whiteOutline);b.target = context.coordinator;b.action = #selector(Coordinator.tap(_:));return b }
    func updateNSView(_ view:ASAuthorizationAppleIDButton,context:Context) { context.coordinator.action = action;view.isEnabled = isEnabled }
    @MainActor final class Coordinator:NSObject { var action:(ASPresentationAnchor)->Void;init(action:@escaping(ASPresentationAnchor)->Void){self.action = action};@objc func tap(_ sender:ASAuthorizationAppleIDButton){if let w = sender.window{action(w)}} }
}
#else
struct LocalAppleSignInButton:UIViewRepresentable {
    let action:(ASPresentationAnchor)->Void
    @Environment(\.isEnabled) private var isEnabled
    func makeCoordinator()->Coordinator { Coordinator(action:action) }
    func makeUIView(context:Context)->ASAuthorizationAppleIDButton { let b = ASAuthorizationAppleIDButton(authorizationButtonType:.signIn,authorizationButtonStyle:.whiteOutline);b.addTarget(context.coordinator,action:#selector(Coordinator.tap(_:)),for:.touchUpInside);return b }
    func updateUIView(_ view:ASAuthorizationAppleIDButton,context:Context) { context.coordinator.action = action;view.isEnabled = isEnabled }
    @MainActor final class Coordinator:NSObject { var action:(ASPresentationAnchor)->Void;init(action:@escaping(ASPresentationAnchor)->Void){self.action = action};@objc func tap(_ sender:ASAuthorizationAppleIDButton){if let w = sender.window{action(w)}} }
}
#endif
