import SwiftUI
import Foundation

@MainActor
final class NativeConnection: ObservableObject {
    @Published var status: NativeSessionStatus?
    @Published var busy = false
    @Published var message = "No game server is configured. The offline preview remains available."
    @Published var revision = 0
    @Published var showPanel = false
    let broker: NativeSessionBroker?

    init() {
        let info = Bundle.main.infoDictionary ?? [:]
        var base = info["GafferApplicationBase"] as? String
        var cookie = info["GafferSessionCookieName"] as? String
        var loopback = false
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        base = env["GAFFER_NATIVE_BASE"] ?? base
        cookie = env["GAFFER_NATIVE_COOKIE_NAME"] ?? cookie
        loopback = env["GAFFER_NATIVE_ALLOW_LOOPBACK"] == "1"
        #endif
        guard let base, let cookie else { broker = nil; return }
        do {
            guard let url = URL(string: base) else { throw SessionFailure.invalidConfiguration }
            let configuration = try SessionConfiguration(applicationBase: url, sessionCookieName: cookie, allowDebugLoopbackHTTP: loopback)
            broker = NativeSessionBroker(configuration: configuration, http: SessionHTTPClient(configuration: configuration), store: KeychainSessionStore())
            message = "Connection test configured for \(configuration.scope). Changes and purchases remain unavailable."
        } catch {
            broker = nil
            message = "The game connection configuration was rejected. No credentials will be sent."
        }
    }
    func refresh() async { status = await broker?.status() }
    @discardableResult
    func run(_ action: SessionAction) async -> Bool {
        guard let broker, !busy else { return false }
        busy = true
        defer { busy = false; revision += 1 }
        do {
            let reply = try await broker.perform(action)
            status = await broker.status()
            if status?.account != nil { message = "Active account verified. The game is read-only." }
            else if reply.status == 422 { message = "Sign-in was rejected. Check your credentials." }
            else if reply.status == 401 { message = "The saved session is no longer active. Sign in again." }
            else if case .clearLocal = action { message = "Local connection cleared. Server sign-out has not been confirmed." }
            else { message = "No active account is connected. Changes and purchases remain unavailable." }
            return (200...299).contains(reply.status)
        } catch {
            status = await broker.status()
            message = status?.uncertainAuthentication == true
                ? "The sign-in or sign-out result is uncertain. Check identity or clear this local connection before a new sign-in."
                : "The connection test could not complete. No automatic retry was sent."
            return false
        }
    }
}

private final class CredentialForm: ObservableObject {
    @Published var email = ""
    @Published var password = ""
}

struct NativeConnectionPanel: View {
    @ObservedObject var connection: NativeConnection
    @StateObject private var form = CredentialForm()
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Native connection test").font(.headline)
            Text(connection.message).font(.callout)
            if let status = connection.status, let account = status.account {
                Text("Connected: \(account.email ?? "Player")")
                Button("Sign out") { Task { await connection.run(.logout) } }
            } else if connection.broker != nil {
                TextField("Email", text: $form.email).textContentType(.username)
                SecureField("Password", text: $form.password).textContentType(.password)
                Button("Sign in to read-only game") {
                    let submitted = form.password; let submittedEmail = form.email; form.password = ""
                    Task {
                        guard await connection.run(.bootstrap) else { return }
                        // Bootstrap alone does not reconcile an unknown authentication outcome.
                        guard connection.status?.uncertainAuthentication != true else { return }
                        await connection.run(.signIn(email: submittedEmail, password: submitted))
                    }
                }.disabled(form.email.isEmpty || form.password.isEmpty || connection.status?.uncertainAuthentication == true)
                Button("Restore saved session") { Task { await connection.run(.restore) } }
            }
            if connection.broker != nil {
                Button("Check current identity") { Task { await connection.run(.identity) } }
                Button("Clear local connection") { form.password = ""; Task { await connection.run(.clearLocal) } }
            }
            Text("This test does not enable career changes or purchases.").font(.caption)
            Button("Close") { form.password = ""; connection.showPanel = false }
        }
        .padding()
        .frame(maxWidth: 560)
        .disabled(connection.busy)
        .task { await connection.refresh() }
    }
}
