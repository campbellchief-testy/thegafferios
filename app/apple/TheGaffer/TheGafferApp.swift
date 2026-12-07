import SwiftUI
import WebKit
import UniformTypeIdentifiers

@main
struct TheGafferApp: App {
    var body: some Scene {
        WindowGroup { GameWebView().ignoresSafeArea() }
    }
}

// This is a packaging spike, not the selected production shell or an API bridge.
private final class BundledGame: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let requestURL = urlSchemeTask.request.url,
              requestURL.host == "app",
              let root = Bundle.main.resourceURL?.appendingPathComponent("Web") else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        let relativePath = requestURL.path == "/" ? "index.html" : String(requestURL.path.dropFirst())
        let file = root.appendingPathComponent(relativePath).standardizedFileURL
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

private func makeGameWebView() -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.setURLSchemeHandler(BundledGame(), forURLScheme: "gaffer")
    let view = WKWebView(frame: .zero, configuration: configuration)
    view.load(URLRequest(url: URL(string: "gaffer://app/index.html")!))
    return view
}

#if os(macOS)
private struct GameWebView: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView { makeGameWebView() }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
private struct GameWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { makeGameWebView() }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif
