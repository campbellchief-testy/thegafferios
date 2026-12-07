import SwiftUI
import AuthenticationServices

@MainActor final class AppleSystemAuthorization: NSObject, NativeAppleAuthorizing, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private let anchor: ASPresentationAnchor
    private var controller: ASAuthorizationController?
    private var continuation: CheckedContinuation<NativeAppleAuthorization, Error>?
    private(set) var isPresenting = false
    init(anchor: ASPresentationAnchor) { self.anchor = anchor }
    var anchorIsAvailable: Bool {
        #if os(macOS)
        return anchor.isVisible
        #else
        return anchor.windowScene != nil && !anchor.isHidden
        #endif
    }
    func authorize(challenge: AppleChallenge) async throws -> NativeAppleAuthorization {
        guard continuation == nil, anchorIsAvailable else { throw AppleDriverFailure.cancelled }
        try challenge.requireLive(at: Date())
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                self.continuation = continuation
                let request = ASAuthorizationAppleIDProvider().createRequest()
                request.requestedScopes = [.email, .fullName]
                request.state = challenge.state
                request.nonce = challenge.requestNonceSHA256
                let controller = ASAuthorizationController(authorizationRequests: [request])
                self.controller = controller
                controller.delegate = self; controller.presentationContextProvider = self
                isPresenting = true
                controller.performRequests()
            }
        } onCancel: { Task { @MainActor [weak self] in self?.cancel() } }
    }
    func cancel() {
        let pending = continuation; continuation = nil
        let current = controller; controller = nil; isPresenting = false
        current?.cancel()
        pending?.resume(throwing: AppleDriverFailure.cancelled)
    }
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { anchor }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard self.controller === controller, let pending = continuation else { return }
        continuation = nil; self.controller = nil; isPresenting = false
        do {
            guard anchorIsAvailable, let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let state = credential.state, let token = credential.identityToken, let code = credential.authorizationCode else { throw AppleDriverFailure.cancelled }
            let value = try AppleCredential(state: state, identityToken: token, authorizationCode: code,
                                            givenName: credential.fullName?.givenName, familyName: credential.fullName?.familyName)
            pending.resume(returning: try NativeAppleAuthorization(credential: value, userID: credential.user))
        } catch { pending.resume(throwing: AppleDriverFailure.unavailable) }
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        guard self.controller === controller, let pending = continuation else { return }
        continuation = nil; self.controller = nil; isPresenting = false
        pending.resume(throwing: (error as? ASAuthorizationError)?.code == .canceled ? AppleDriverFailure.cancelled : .unavailable)
    }
    static func credentialState(userID: String) async throws -> NativeAppleCredentialState {
        let reply = AppleCredentialStateReply()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                reply.continuation = continuation
                ASAuthorizationAppleIDProvider().getCredentialState(forUserID: userID) { state, error in
                    let mapped: NativeAppleCredentialState
                    switch state {
                    case .authorized: mapped = .authorized
                    case .revoked: mapped = .revoked
                    case .notFound: mapped = .notFound
                    case .transferred: mapped = .transferred
                    @unknown default: mapped = .unknown
                    }
                    Task { @MainActor in reply.finish(error == nil ? .success(mapped) : .failure(AppleDriverFailure.unavailable)) }
                }
            }
        } onCancel: { Task { @MainActor in reply.finish(.failure(AppleDriverFailure.cancelled)) } }
    }

}

@MainActor private final class AppleCredentialStateReply {
    var continuation: CheckedContinuation<NativeAppleCredentialState, Error>?
    func finish(_ result: Result<NativeAppleCredentialState, Error>) {
        let pending = continuation; continuation = nil
        pending?.resume(with: result)
    }
}

#if os(macOS)
struct NativeAppleSignInButton: NSViewRepresentable {
    let action: (ASPresentationAnchor) -> Void
    @Environment(\.isEnabled) private var isEnabled
    func makeCoordinator() -> Coordinator { Coordinator(action: action) }
    func makeNSView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(authorizationButtonType: .signIn, authorizationButtonStyle: .whiteOutline)
        button.target = context.coordinator; button.action = #selector(Coordinator.tap(_:))
        return button
    }
    func updateNSView(_ view: ASAuthorizationAppleIDButton, context: Context) { context.coordinator.action = action; view.isEnabled = isEnabled }
    @MainActor final class Coordinator: NSObject {
        var action: (ASPresentationAnchor) -> Void
        init(action: @escaping (ASPresentationAnchor) -> Void) { self.action = action }
        @objc func tap(_ sender: ASAuthorizationAppleIDButton) { if let window = sender.window { action(window) } }
    }
}
#else
struct NativeAppleSignInButton: UIViewRepresentable {
    let action: (ASPresentationAnchor) -> Void
    @Environment(\.isEnabled) private var isEnabled
    func makeCoordinator() -> Coordinator { Coordinator(action: action) }
    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(authorizationButtonType: .signIn, authorizationButtonStyle: .whiteOutline)
        button.addTarget(context.coordinator, action: #selector(Coordinator.tap(_:)), for: .touchUpInside)
        return button
    }
    func updateUIView(_ view: ASAuthorizationAppleIDButton, context: Context) { context.coordinator.action = action; view.isEnabled = isEnabled }
    @MainActor final class Coordinator: NSObject {
        var action: (ASPresentationAnchor) -> Void
        init(action: @escaping (ASPresentationAnchor) -> Void) { self.action = action }
        @objc func tap(_ sender: ASAuthorizationAppleIDButton) { if let window = sender.window { action(window) } }
    }
}
#endif
