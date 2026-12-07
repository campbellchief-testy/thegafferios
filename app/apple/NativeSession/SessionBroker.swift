import Foundation
import CoreFoundation

public struct VerifiedAccount: Codable, Equatable {
    public let id: Int
    public let email: String
    public let role: String
    public let account_state: String
}
public struct NativeSessionStatus: Codable {
    public let server: String
    public let account: VerifiedAccount?
    public let busy: Bool
    public let uncertainAuthentication: Bool
    public let epoch: Int
    public let domainWritesEnabled: Bool
}
public struct BrokerReply {
    public let status: Int
    public let headers: [String: String]
    public let body: Data
    public let epoch: Int
}
public enum SessionAction {
    case bootstrap
    case signIn(email: String, password: String)
    case identity
    case restore
    case logout
    case clearLocal
    case read(path: String, accountID: Int, epoch: Int)
}

public actor NativeSessionBroker {
    public let configuration: SessionConfiguration
    private let http: SessionHTTPClient
    private let store: SessionSecretStore
    private var jar = PrivateCookieJar()
    private var account: VerifiedAccount?
    private var pending = false
    private var authDispatched = false
    private var uncertainAuthentication = false
    private var epoch = 0

    public init(configuration: SessionConfiguration, http: SessionHTTPClient, store: SessionSecretStore) {
        self.configuration = configuration; self.http = http; self.store = store
    }
    public func status() -> NativeSessionStatus {
        NativeSessionStatus(server: configuration.scope, account: account, busy: pending,
                            uncertainAuthentication: uncertainAuthentication, epoch: epoch, domainWritesEnabled: false)
    }
    public func isCurrent(_ reply: BrokerReply) -> Bool { reply.epoch == epoch }
    public func close() { http.close() }

    private func localReply(_ data: [String: Any]) throws -> BrokerReply {
        BrokerReply(status: 200, headers: ["Content-Type": "application/json"],
                    body: try JSONSerialization.data(withJSONObject: ["data": data], options: [.sortedKeys]), epoch: epoch)
    }
    private func apiReply(_ result: SessionHTTPResponse) throws -> BrokerReply {
        guard let contentType = result.response.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
              contentType.split(separator: ";").first?.trimmingCharacters(in: .whitespaces) == "application/json",
              let payload = try? JSONSerialization.jsonObject(with: result.data) as? [String: Any],
              payload["data"] != nil || payload["error"] != nil else { throw SessionFailure.unreadableResponse }
        var headers = ["Content-Type": "application/json"]
        if let requestID = result.response.value(forHTTPHeaderField: "X-Request-ID"),
           requestID.range(of: "^[A-Za-z0-9._:-]{1,128}$", options: .regularExpression) != nil { headers["X-Request-ID"] = requestID }
        return BrokerReply(status: result.response.statusCode, headers: headers, body: result.data, epoch: epoch)
    }
    private func request(path: String?, method: String = "GET", body: [String: String]? = nil) async throws -> SessionHTTPResponse {
        let url = try path.map { try configuration.apiURL(path: $0, method: method) } ?? configuration.applicationBase
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: configuration.timeout)
        request.httpMethod = method
        request.setValue(path == nil ? "text/html" : "application/json", forHTTPHeaderField: "Accept")
        if let cookie = try jar.header(for: url, configuration: configuration) { request.setValue(cookie, forHTTPHeaderField: "Cookie") }
        if method == "POST" {
            _ = try jar.session(configuration: configuration)
            request.setValue(try jar.csrfToken(), forHTTPHeaderField: "X-XSRF-TOKEN")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body ?? [:], options: [.sortedKeys])
            guard request.httpBody!.count <= 16 * 1024 else { throw SessionFailure.forbiddenRequest }
        }
        let result: SessionHTTPResponse
        if method == "POST" { authDispatched = true }
        do { result = try await http.send(request) }
        catch { throw SessionFailure.unknownOutcome }
        if (300...399).contains(result.response.statusCode) { throw SessionFailure.forbiddenRequest }
        try jar.ingest(result.response, configuration: configuration)
        // A server error can follow a committed authentication change.
        if method == "POST", result.response.statusCode >= 500 { throw SessionFailure.unknownOutcome }
        return result
    }
    private func resetVerifiedIdentity() { account = nil; epoch += 1 }
    private func discardLocalSession() throws {
        resetVerifiedIdentity()
        jar.clear()
        try store.clear(scope: configuration.scope)
    }
    private func bootstrap() async throws -> BrokerReply {
        resetVerifiedIdentity()
        let result = try await request(path: nil)
        guard (200...299).contains(result.response.statusCode) else { throw SessionFailure.unreadableResponse }
        _ = try jar.session(configuration: configuration)
        _ = try jar.csrfToken()
        // The HTML bootstrap body can contain CSRF data and is never forwarded to script.
        return try localReply(["session_ready": true])
    }
    private func wireBoolean(_ value: Any?, equals expected: Bool) -> Bool {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return false }
        return number.boolValue == expected
    }
    private func knownAuthRejection(_ result: SessionHTTPResponse) -> Bool {
        guard [401, 403, 419, 422, 429].contains(result.response.statusCode),
              let payload = try? JSONSerialization.jsonObject(with: result.data) as? [String: Any],
              payload["error"] is [String: Any] else { return false }
        return true
    }
    private func positiveID(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite, number.doubleValue >= 1, number.doubleValue <= 9_007_199_254_740_991,
              number.doubleValue.rounded() == number.doubleValue else { return nil }
        return number.intValue
    }
    private func verifyIdentity(expectedID: Int? = nil, expectedEmail: String? = nil) async throws -> BrokerReply {
        _ = try jar.session(configuration: configuration)
        let result = try await request(path: "/auth/me")
        let reply = try apiReply(result)
        guard result.response.statusCode == 200 else {
            resetVerifiedIdentity()
            if result.response.statusCode == 401 { try discardLocalSession(); uncertainAuthentication = false }
            else if authDispatched { throw SessionFailure.unknownOutcome }
            return BrokerReply(status: reply.status, headers: reply.headers, body: reply.body, epoch: epoch)
        }
        guard let envelope = try JSONSerialization.jsonObject(with: result.data) as? [String: Any],
              let data = envelope["data"] as? [String: Any], let id = positiveID(data["id"]),
              let email = data["email"] as? String, !email.isEmpty, email.utf8.count <= 254,
              let role = data["role"] as? String, ["player", "administrator"].contains(role),
              data["account_state"] as? String == "active" else { throw SessionFailure.unreadableResponse }
        guard expectedID.map({ $0 == id }) ?? true,
              expectedEmail.map({ $0.lowercased() == email.lowercased() }) ?? true else {
            try discardLocalSession()
            throw SessionFailure.accountMismatch
        }
        let verified = VerifiedAccount(id: id, email: email, role: role, account_state: "active")
        try store.save(SavedSession(scope: configuration.scope, accountID: id, session: jar.session(configuration: configuration)))
        account = verified
        uncertainAuthentication = false
        return BrokerReply(status: reply.status, headers: reply.headers, body: reply.body, epoch: epoch)
    }

    public func perform(_ action: SessionAction) async throws -> BrokerReply {
        guard !pending else { throw SessionFailure.busy }
        pending = true
        authDispatched = false
        defer { pending = false; authDispatched = false }
        do { return try await performCurrent(action) }
        catch {
            if authDispatched {
                resetVerifiedIdentity()
                uncertainAuthentication = true
                throw SessionFailure.unknownOutcome
            }
            throw error
        }
    }

    private func performCurrent(_ action: SessionAction) async throws -> BrokerReply {
        switch action {
        case .bootstrap:
            return try await bootstrap()
        case .signIn(let email, let password):
            guard account == nil, !email.isEmpty, email.utf8.count <= 254,
                  !password.isEmpty, password.utf8.count <= 4096, !uncertainAuthentication else { throw SessionFailure.forbiddenRequest }
            resetVerifiedIdentity()
            let result = try await request(path: "/auth/login", method: "POST", body: ["email": email, "password": password])
            let reply = try apiReply(result)
            guard result.response.statusCode == 200 else {
                guard knownAuthRejection(result) else { throw SessionFailure.unknownOutcome }; return reply
            }
            guard let payload = try JSONSerialization.jsonObject(with: result.data) as? [String: Any],
                  let data = payload["data"] as? [String: Any], wireBoolean(data["authenticated"], equals: true) else {
                uncertainAuthentication = true
                throw SessionFailure.unknownOutcome
            }
            return try await verifyIdentity(expectedEmail: email.trimmingCharacters(in: .whitespacesAndNewlines))
        case .identity:
            let expected = account?.id
            resetVerifiedIdentity()
            return try await verifyIdentity(expectedID: expected)
        case .restore:
            guard account == nil else { throw SessionFailure.forbiddenRequest }
            guard let saved = try store.load(scope: configuration.scope) else { return try localReply(["restored": false]) }
            guard saved.scope == configuration.scope, saved.accountID > 0 else {
                try discardLocalSession(); throw SessionFailure.savedSessionInvalid
            }
            do { try jar.restore(saved.session, configuration: configuration) }
            catch { try discardLocalSession(); throw SessionFailure.savedSessionInvalid }
            _ = try await bootstrap()
            return try await verifyIdentity(expectedID: saved.accountID)
        case .logout:
            resetVerifiedIdentity()
            let result = try await request(path: "/auth/logout", method: "POST")
            let reply = try apiReply(result)
            if result.response.statusCode == 200 {
                guard let payload = try JSONSerialization.jsonObject(with: result.data) as? [String: Any],
                      let data = payload["data"] as? [String: Any], wireBoolean(data["authenticated"], equals: false) else {
                    uncertainAuthentication = true; throw SessionFailure.unknownOutcome
                }
                try discardLocalSession()
                uncertainAuthentication = false
            } else {
                guard knownAuthRejection(result) else { throw SessionFailure.unknownOutcome }
                if result.response.statusCode == 401 { try discardLocalSession(); uncertainAuthentication = false }
            }
            return BrokerReply(status: reply.status, headers: reply.headers, body: reply.body, epoch: epoch)
        case .clearLocal:
            try discardLocalSession()
            uncertainAuthentication = false
            return try localReply(["local_cleared": true, "server_revocation_confirmed": false])
        case .read(let path, let expectedAccount, let expectedEpoch):
            guard account?.id == expectedAccount, epoch == expectedEpoch else { throw SessionFailure.staleReply }
            guard path != "/auth/me" else { throw SessionFailure.forbiddenRequest }
            let result = try await request(path: path)
            let reply = try apiReply(result)
            if result.response.statusCode == 401 { try discardLocalSession() }
            else if (200...299).contains(result.response.statusCode), let account {
                try store.save(SavedSession(scope: configuration.scope, accountID: account.id, session: jar.session(configuration: configuration)))
            }
            return BrokerReply(status: reply.status, headers: reply.headers, body: reply.body, epoch: epoch)
        }
    }
}
