import SwiftUI
import WebKit
import UniformTypeIdentifiers

@main
struct TheGafferApp: App {
    var body: some Scene {
        WindowGroup { NativeGameRoot() }
    }
}

private struct NativeGameRoot: View {
    @StateObject private var connection = NativeConnection()
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("The Gaffer · preview").font(.caption)
                Spacer()
                Button("Account") { connection.showPanel = true }
            }.padding(8)
            if let label = connection.fixtureLabel { Text(label).font(.caption.bold()).foregroundStyle(.orange).padding(4).accessibilityIdentifier("native-fixture-badge") }
            GameWebView(connection: connection).id(connection.revision)
        }
        .sheet(isPresented: $connection.showPanel) { NativeConnectionPanel(connection: connection) }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: connection.sceneChanged(.active)
            case .inactive: connection.sceneChanged(.inactive)
            case .background: connection.sceneChanged(.background)
            @unknown default: connection.sceneChanged(.lost)
            }
        }
        .onDisappear { connection.sceneChanged(.lost) }
    }
}

// Bundled assets only; this handler never proxies a remote URL.
private final class BundledGame: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let requestURL = urlSchemeTask.request.url,
              requestURL.host == "app",
              let root = Bundle.main.resourceURL?.appendingPathComponent("Web").resolvingSymlinksInPath() else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        let relativePath = requestURL.path == "/" ? "index.html" : String(requestURL.path.dropFirst())
        let file = root.appendingPathComponent(relativePath).standardizedFileURL.resolvingSymlinksInPath()
        guard file.path.hasPrefix(root.path + "/") else {
            urlSchemeTask.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }
        do {
            let data = try Data(contentsOf: file)
            let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            urlSchemeTask.didReceive(URLResponse(url: requestURL, mimeType: mime, expectedContentLength: data.count, textEncodingName: "utf-8"))
            urlSchemeTask.didReceive(data)
            urlSchemeTask.didFinish()
        } catch {
            urlSchemeTask.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}

@MainActor
private func makeGameWebView(connection: NativeConnection, bridge: ReadOnlyWebBridge) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .nonPersistent()
    configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
    configuration.setURLSchemeHandler(BundledGame(), forURLScheme: "gaffer")
    configuration.userContentController.addScriptMessageHandler(bridge, contentWorld: .page, name: ReadOnlyWebBridge.handler)
    configuration.userContentController.addUserScript(bridge.injection)
    let view = WKWebView(frame: .zero, configuration: configuration)
    #if DEBUG
    view.isInspectable = true
    #endif
    bridge.view = view
    view.navigationDelegate = bridge
    view.uiDelegate = bridge
    view.load(URLRequest(url: URL(string: "gaffer://app/index.html")!))
    return view
}

@MainActor
private final class WebCoordinator {
    let bridge: ReadOnlyWebBridge?
    var revision = 0
    init(connection: NativeConnection) { bridge = try? ReadOnlyWebBridge(connection: connection); revision = connection.revision }
    func update(_ view: WKWebView, connection: NativeConnection) {
        guard revision != connection.revision else { return }
        revision = connection.revision
        view.reload()
    }
    func dismantle(_ view: WKWebView) {
        bridge?.invalidateView()
        view.stopLoading()
        view.configuration.userContentController.removeScriptMessageHandler(forName: ReadOnlyWebBridge.handler, contentWorld: .page)
        view.navigationDelegate = nil; view.uiDelegate = nil
    }
}
#if os(macOS)
private struct GameWebView: NSViewRepresentable {
    @ObservedObject var connection: NativeConnection
    func makeCoordinator() -> WebCoordinator { WebCoordinator(connection: connection) }
    func makeNSView(context: Context) -> WKWebView {
        guard let bridge = context.coordinator.bridge else { return WKWebView() }
        return makeGameWebView(connection: connection, bridge: bridge)
    }
    func updateNSView(_ view: WKWebView, context: Context) { context.coordinator.update(view, connection: connection) }
    static func dismantleNSView(_ view: WKWebView, coordinator: WebCoordinator) { coordinator.dismantle(view) }
}
#else
private struct GameWebView: UIViewRepresentable {
    @ObservedObject var connection: NativeConnection
    func makeCoordinator() -> WebCoordinator { WebCoordinator(connection: connection) }
    func makeUIView(context: Context) -> WKWebView {
        guard let bridge = context.coordinator.bridge else { return WKWebView() }
        return makeGameWebView(connection: connection, bridge: bridge)
    }
    func updateUIView(_ view: WKWebView, context: Context) { context.coordinator.update(view, connection: connection) }
    static func dismantleUIView(_ view: WKWebView, coordinator: WebCoordinator) { coordinator.dismantle(view) }
}
#endif
