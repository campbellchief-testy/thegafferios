import SwiftUI
import WebKit
import AuthenticationServices

@main @MainActor
struct TheGafferApp:App {
    // One identity/scene/marker authority for the whole app, not one per WindowGroup child.
    @StateObject private var connection = LocalNativeConnection()
    var body:some Scene {WindowGroup {LocalGameRoot(connection:connection)}}
}

@MainActor private final class LocalWindowAnchor:ObservableObject {
    weak var window:ASPresentationAnchor?
    @Published var attached = false
    func update(_ window:ASPresentationAnchor?) {self.window = window;attached = window != nil}
}

@MainActor private struct LocalGameRoot:View {
    @ObservedObject var connection:LocalNativeConnection
    @StateObject private var anchor = LocalWindowAnchor()
    @State private var scene = UUID()
    @State private var showAccount = false
    @Environment(\.scenePhase) private var scenePhase
    #if os(iOS)
    @State private var protectedAvailable = UIApplication.shared.isProtectedDataAvailable
    #else
    private let protectedAvailable = true
    #endif
    private var platformAvailable:Bool {
        #if os(iOS)
        return true
        #else
        return false // Native Complete-protection policy is deliberately not claimed by this Mac app.
        #endif
    }
    private var ownsScene:Bool {connection.ownerScene == scene}
    var body:some View {
        #if os(iOS)
        content
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.protectedDataWillBecomeUnavailableNotification)) { _ in
                protectedAvailable = false;if ownsScene {connection.suspend()}
            }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
                protectedAvailable = true;if scenePhase == .active {activate()}
            }
        #else
        content
        #endif
    }
    private var content:some View {
        VStack(spacing:0) {
            HStack {
                Text("The Gaffer · on device").font(.caption)
                Spacer()
                if ownsScene {Button("Account"){showAccount = true}.accessibilityIdentifier("local-native-account")}
            }.padding(8)
            if let badge = connection.badge {
                Text(badge).font(.caption.bold()).foregroundStyle(.orange).frame(maxWidth:.infinity).padding(6)
                    .accessibilityIdentifier("local-development-mode-badge")
            }
            if !platformAvailable {nativeMessage("This on-device build currently needs an iPhone or iPad.")}
            else if !protectedAvailable {nativeMessage("Unlock your device to access saved careers.")}
            else if !ownsScene {
                VStack(spacing:16) {
                    Text("This career is open in another window.")
                    if connection.ownerScene == nil {Button("Open here"){activate()}}
                }.frame(maxWidth:.infinity,maxHeight:.infinity).padding()
            } else if let web = connection.webView,connection.phase == .ready {
                LocalHostedGame(view:web).id(ObjectIdentifier(web))
            } else {
                VStack(spacing:16) {
                    if connection.phase == .working {ProgressView("Opening local profile…")}
                    else {Text(message).multilineTextAlignment(.center);accountControls}
                }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(24)
            }
        }
        .background(Color.black).foregroundStyle(.green).preferredColorScheme(.dark)
        .background(LocalAnchorReceiver(anchor:anchor).frame(width:0,height:0))
        .sheet(isPresented:$showAccount) {
            VStack(spacing:20) {
                Text("On-device profile").font(.headline)
                Text("Careers and load credits stay on this device.").multilineTextAlignment(.center)
                if let badge = connection.badge {
                    Text(badge).font(.caption.bold()).foregroundStyle(.orange)
                    Text("This development identity does not use Apple authorization. Simulator storage does not prove device protection.").font(.footnote).multilineTextAlignment(.center)
                }
                accountControls
                Button("Close"){showAccount = false}
            }.padding(24).frame(minWidth:280).preferredColorScheme(.dark)
        }
        .onAppear {activate()}
        .onDisappear {showAccount = false;anchor.update(nil);connection.releaseScene(scene)}
        .onChange(of:scenePhase) { _,phase in
            guard ownsScene || connection.ownerScene == nil else {return}
            switch phase {
            case .active:activate()
            case .inactive:if !connection.isAuthorizing {connection.suspend()}
            case .background:connection.suspend();showAccount = false
            @unknown default:connection.suspend()
            }
        }
        .onChange(of:connection.phase) { _,phase in if phase == .signedOut {showAccount = false} }
        .transaction{$0.animation = nil}
    }
    private func nativeMessage(_ text:String)->some View {Text(text).frame(maxWidth:.infinity,maxHeight:.infinity).multilineTextAlignment(.center).padding()}
    private var message:String {
        switch connection.phase {
        case .signedOut:return "Sign in to use your on-device careers. New profiles start with 500 local load credits."
        case .working:return "Opening local profile…"
        case .ready:return "Your local career is ready."
        case let .unavailable(code):
            switch code {
            case "protectedDataUnavailable":return "Unlock your device, then refresh your saved account."
            case "claimUnavailable","uninitializedStore":return "The device’s saved profile could not be verified."
            case "corruptStore":return "Saved career data could not be read safely."
            case "recoveryFailed","persistenceUnknown":return "The last local change needs a safe check."
            case "sqliteMigrationRequired":return "This saved profile is preserved in its original format. SQLite activation needs a separately authorized migration decision."
            case "sqliteInitializationRequired":return "No verified SQLite profile is ready. Existing careers, archives and credits have not been changed."
            case "sqliteOriginalResumeRequired","sqliteRecoveryRequired":return "The original SQLite transition needs a separately authorized recovery decision. Saved data has not been replaced."
            case "disposableInitializationRequired":return "The isolated simulator profile is empty. Initialize its disposable 500-credit account explicitly."
            case "backendResourcesUnavailable":return "The verified offline game resources are unavailable."
            default:return "The local game is unavailable."
            }
        }
    }
    @ViewBuilder private var accountControls:some View {
        if connection.phase == .working {ProgressView("Checking local profile…")}
        else if connection.needsSignOutRepair {
            Button("Complete sign-out"){connection.signOut(scene:scene)}.accessibilityIdentifier("local-complete-signout")
        } else {
            if connection.canRefreshLocalRead {
                Button("Refresh saved account"){Task {await connection.refreshLocalRead(scene:scene)}}.accessibilityIdentifier("local-refresh-saved-account")
            }
            if connection.canInitializeDisposable {
                Button("Initialize disposable account"){connection.initializeDisposable(scene:scene)}.accessibilityIdentifier("local-initialize-disposable-account")
            }
            if connection.phase == .ready || connection.canRefreshLocalRead {
                Button("Sign out"){connection.signOut(scene:scene)}.accessibilityIdentifier("local-native-signout")
            }
            if connection.canSignIn {
                if connection.badge != nil {
                    Button("Continue with development identity") {
                        if let window = anchor.window {connection.signIn(anchor:window,scene:scene)}
                    }.disabled(!anchor.attached).accessibilityIdentifier("local-development-signin")
                } else {
                    LocalAppleSignInButton {window in connection.signIn(anchor:window,scene:scene)}.frame(width:240,height:44)
                        .accessibilityIdentifier("local-official-apple-signin")
                }
            }
        }
    }
    private func activate() {
        guard scenePhase == .active,platformAvailable,protectedAvailable else {return}
        connection.sceneActive(scene)
    }
}

#if os(macOS)
@MainActor private struct LocalHostedGame:NSViewRepresentable {
    let view:WKWebView
    func makeNSView(context:Context)->WKWebView {view.underPageBackgroundColor = .black;return view}
    func updateNSView(_ view:WKWebView,context:Context) {}
    static func dismantleNSView(_ view:WKWebView,coordinator:()) {view.stopLoading()}
}
@MainActor private struct LocalAnchorReceiver:NSViewRepresentable {
    @ObservedObject var anchor:LocalWindowAnchor
    func makeNSView(context:Context)->AnchorView {let v = AnchorView();v.report = {[weak anchor] window in DispatchQueue.main.async{anchor?.update(window)}};return v}
    func updateNSView(_ view:AnchorView,context:Context) {}
    final class AnchorView:NSView {var report:((NSWindow?)->Void)?;override func viewDidMoveToWindow(){super.viewDidMoveToWindow();report?(window)}}
}
#else
@MainActor private struct LocalHostedGame:UIViewRepresentable {
    let view:WKWebView
    func makeUIView(context:Context)->WKWebView {view.isOpaque = false;view.backgroundColor = .black;view.scrollView.backgroundColor = .black;view.underPageBackgroundColor = .black;return view}
    func updateUIView(_ view:WKWebView,context:Context) {}
    static func dismantleUIView(_ view:WKWebView,coordinator:()) {view.stopLoading()}
}
@MainActor private struct LocalAnchorReceiver:UIViewRepresentable {
    @ObservedObject var anchor:LocalWindowAnchor
    func makeUIView(context:Context)->AnchorView {let v = AnchorView();v.report = {[weak anchor] window in DispatchQueue.main.async{anchor?.update(window)}};return v}
    func updateUIView(_ view:AnchorView,context:Context) {}
    final class AnchorView:UIView {var report:((UIWindow?)->Void)?;override func didMoveToWindow(){super.didMoveToWindow();report?(window)}}
}
#endif
