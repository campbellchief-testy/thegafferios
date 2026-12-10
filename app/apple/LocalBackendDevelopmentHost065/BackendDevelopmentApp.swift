#if DEBUG && targetEnvironment(simulator) && GAFFER_BACKEND_DEVELOPMENT_HOST
import SwiftUI
import WebKit
import UIKit

@main @MainActor
struct BackendDevelopmentApp:App {
    @StateObject private var session=BackendDevelopmentSession()
    var body:some Scene {WindowGroup {BackendDevelopmentRoot(session:session)}}
}
@MainActor private struct BackendDevelopmentRoot:View {
    @ObservedObject var session:BackendDevelopmentSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var sceneID=UUID()
    private func activate(){guard scenePhase == .active,UIApplication.shared.isProtectedDataAvailable else{return};session.activate(scene:sceneID)}
    var body:some View {
        VStack(spacing:0) {
            VStack(spacing:3) {
                Text("BACKEND DEVELOPMENT · DISPOSABLE DATA · NO KEYCHAIN").font(.caption.bold())
                Text("DEBUG Simulator only. Not Apple authorization or device-protection proof.").font(.caption2)
            }.padding(8).frame(maxWidth:.infinity).foregroundStyle(.yellow).background(.black).accessibilityIdentifier("backend-development-badge")
            if !session.permits(scene:sceneID) {
                Text("This development account is open in another window.").padding().frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            else if session.owns(scene:sceneID),let web=session.webView {BackendDevelopmentWeb(view:web)}
            else {
                VStack(spacing:18) {
                    Text("The Gaffer Backend DEV").font(.title2.bold())
                    switch session.phase {
                    case .checking:ProgressView("Inspecting the fixed disposable account…")
                    case .needsInitialization:
                        Text("No account is initialized here. Create the disposable native500-credit account explicitly. This is not a production profile.")
                        Button("INITIALIZE DISPOSABLE ACCOUNT"){session.initialize(scene:sceneID)}.accessibilityIdentifier("backend-development-initialize")
                    case .needsOriginalInitialization:
                        Text("An original initialization is saved. Continue that identity only; no reset or replacement grant.")
                        Button("RESUME ORIGINAL INITIALIZATION"){session.resumeOriginal(scene:sceneID)}.accessibilityIdentifier("backend-development-resume-initialization")
                    case .unavailable(let text):
                        Text(text).accessibilityIdentifier("backend-development-unavailable")
                        Button("INSPECT SAVED STATE"){session.inspect(scene:sceneID)}
                        Button("RESUME ORIGINAL INITIALIZATION"){session.resumeOriginal(scene:sceneID)}
                    case .ready:Text("Opening the verified local document…")
                    }
                }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity).multilineTextAlignment(.center)
            }
        }
        .onAppear{activate()}
        .onDisappear{session.release(scene:sceneID)}
        .onChange(of:scenePhase){_,next in if next == .active{activate()}else{session.suspend(scene:sceneID)}}
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.protectedDataWillBecomeUnavailableNotification)){_ in session.suspend(scene:sceneID)}
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.protectedDataDidBecomeAvailableNotification)){_ in activate()}
    }
}
@MainActor private struct BackendDevelopmentWeb:UIViewRepresentable {
    let view:WKWebView
    func makeUIView(context:Context)->WKWebView {view}
    func updateUIView(_ uiView:WKWebView,context:Context){}
}
#else
#error("BackendDevelopmentApp requires DEBUG Simulator development target only")
#endif
