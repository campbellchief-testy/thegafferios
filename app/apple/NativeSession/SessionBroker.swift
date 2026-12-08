import Foundation
import CoreFoundation

public struct VerifiedAccount: Codable, Equatable {
    public let id: Int
    public let email: String?
    enum CodingKeys: String, CodingKey { case id, email, role, account_state }
    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        if let email { try values.encode(email, forKey: .email) } else { try values.encodeNil(forKey: .email) }
        try values.encode(role, forKey: .role); try values.encode(account_state, forKey: .account_state)
    }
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

public enum NativeLoadFailure: Error { case beforeDispatch, unknown }
public enum NativeLoadResult { case responseReceived, explicitRejection }
public enum NativeAppleFailure: String, Error { case beforeDispatch, knownRejected, uncertain }
private enum RequestPurpose { case read, weeklyRead, decisionRead, offerReviewRead, authenticationPreparation, authentication, careerLoad, careerMatch, careerWeekly, careerDecision, careerOfferReview }

public actor NativeSessionBroker {
    public let configuration: SessionConfiguration
    private let http: SessionHTTPClient
    private let store: SessionSecretStore
    private var jar = PrivateCookieJar()
    private var account: VerifiedAccount?
    private var pending = false
    private var authDispatched = false
    private var domainDispatched = false
    private var uncertainAuthentication = false
    private var epoch = 0
    private var appleChallenge: AppleChallenge?
    private var appleUserID: String?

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
    private func request(path: String?, method: String = "GET", body: [String: String]? = nil,
                         purpose: RequestPurpose = .read) async throws -> SessionHTTPResponse {
        let url = try path.map { try configuration.apiURL(path: $0, method: method) } ?? configuration.applicationBase
        return try await send(url: url, bootstrap: path == nil, method: method, body: body, purpose: purpose)
    }
    private func send(url: URL, bootstrap: Bool = false, method: String = "GET", body: [String: String]? = nil, nativeBody: Data? = nil,
                      purpose: RequestPurpose, authorize: (() async throws -> Void)? = nil) async throws -> SessionHTTPResponse {
        let read = purpose == .read || purpose == .weeklyRead || purpose == .decisionRead || purpose == .offerReviewRead
        guard (read && method == "GET") || (!read && method == "POST") else { throw SessionFailure.forbiddenRequest }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: configuration.timeout)
        request.httpMethod = method
        request.setValue(bootstrap ? "text/html" : "application/json", forHTTPHeaderField: "Accept")
        if let cookie = try jar.header(for: url, configuration: configuration) { request.setValue(cookie, forHTTPHeaderField: "Cookie") }
        if method == "POST" {
            _ = try jar.session(configuration: configuration)
            request.setValue(try jar.csrfToken(), forHTTPHeaderField: "X-XSRF-TOKEN")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            guard nativeBody == nil || ([RequestPurpose.careerMatch,.careerWeekly,.careerDecision,.careerOfferReview].contains(purpose) && body == nil) else { throw SessionFailure.forbiddenRequest }
            request.httpBody = try nativeBody ?? JSONSerialization.data(withJSONObject: body ?? [:], options: [.sortedKeys])
            guard request.httpBody!.count <= 16 * 1024 else { throw SessionFailure.forbiddenRequest }
        }
        try Task.checkCancellation()
        if purpose == .careerLoad || purpose == .careerMatch || purpose == .careerWeekly || purpose == .careerDecision || purpose == .careerOfferReview {
            guard let authorize else { throw NativeLoadFailure.beforeDispatch }
            try await authorize()
            domainDispatched = true
        } else if purpose == .authentication { authDispatched = true }
        let result: SessionHTTPResponse
        let budget:SessionReplyBudget
        if purpose == .careerWeekly || purpose == .weeklyRead{budget = .nativeWeeklyAccounts}
        else if purpose == .careerDecision || purpose == .decisionRead{budget = .nativeClubDecision}
        else if purpose == .careerOfferReview || purpose == .offerReviewRead{budget = .nativeOfferReview}
        else{budget = .configured}
        do { result = try await http.send(request,budget:budget) }
        catch { throw SessionFailure.unknownOutcome }
        if (300...399).contains(result.response.statusCode) { throw SessionFailure.forbiddenRequest }
        try jar.ingest(result.response, configuration: configuration)
        if method == "POST", result.response.statusCode >= 500 { throw SessionFailure.unknownOutcome }
        return result
    }
    private func resetVerifiedIdentity() { account = nil; appleChallenge = nil; epoch += 1 }
    private func discardLocalSession() throws {
        resetVerifiedIdentity()
        jar.clear(); appleUserID = nil
        try store.clear(scope: configuration.scope)
    }
    private func saveSession(accountID: Int) throws {
        var record = SavedSession(scope: configuration.scope, accountID: accountID, session: try jar.session(configuration: configuration))
        record.appleUserID = appleUserID
        try store.save(record)
    }
    private static func validAppleUserID(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 255 && !value.unicodeScalars.contains(where: { $0.value < 32 || $0.value == 127 })
    }
    // Native provider lifecycle only; never part of a status or WebKit reply.
    public func savedNativeAppleUserID() throws -> String {
        guard !pending, let saved = try store.load(scope: configuration.scope), saved.scope == configuration.scope,
              saved.accountID > 0, saved.accountID <= 9_007_199_254_740_991,
              let userID = saved.appleUserID, Self.validAppleUserID(userID),
              account.map({ $0.id == saved.accountID }) ?? true else { throw SessionFailure.savedSessionInvalid }
        return userID
    }
    public func bindNativeAppleUserID(_ userID: String, accountID: Int, expectedEpoch: Int) throws {
        guard !pending, account?.id == accountID, epoch == expectedEpoch, !uncertainAuthentication,
              Self.validAppleUserID(userID) else { throw SessionFailure.staleReply }
        appleUserID = userID
        do { try saveSession(accountID: accountID) }
        catch { appleUserID = nil; resetVerifiedIdentity(); uncertainAuthentication = true; throw SessionFailure.secureStorageUnavailable }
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
    private func verifyIdentity(expectedID: Int? = nil, expectedEmail: String? = nil, strictApple: Bool = false) async throws -> BrokerReply {
        _ = try jar.session(configuration: configuration)
        let result = try await request(path: "/auth/me")
        // Apple parsing must precede Foundation's general envelope coercion.
        let checked = strictApple ? try nativeAppleData(result) : nil
        let reply = try apiReply(result)
        if result.response.statusCode == 401, let checked, !appleRejection(checked, status: 401) { throw SessionFailure.unreadableResponse }
        guard result.response.statusCode == 200 else {
            resetVerifiedIdentity()
            if result.response.statusCode == 401 { try discardLocalSession(); uncertainAuthentication = false }
            else if authDispatched { throw SessionFailure.unknownOutcome }
            return BrokerReply(status: reply.status, headers: reply.headers, body: reply.body, epoch: epoch)
        }
        guard let envelope = try? AppleAuthWire.envelope(result.data, contentType: result.response.value(forHTTPHeaderField: "Content-Type"), maximumBytes: 4096),
              let data = envelope["data"] as? [String: Any], let decoded = try? AppleAccount(object: data) else { throw SessionFailure.unreadableResponse }
        let id = decoded.id; let email = decoded.email
        guard expectedID.map({ $0 == id }) ?? true,
              expectedEmail.map({ expected in email.map { $0.lowercased() == expected.lowercased() } ?? false }) ?? true else {
            try discardLocalSession()
            throw SessionFailure.accountMismatch
        }
        let verified = VerifiedAccount(id: id, email: email, role: decoded.role, account_state: decoded.accountState)
        try saveSession(accountID: id)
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

    private func nativeAppleData(_ result: SessionHTTPResponse) throws -> [String: Any] {
        try AppleAuthWire.envelope(result.data, contentType: result.response.value(forHTTPHeaderField: "Content-Type"), maximumBytes: 4096, requireMetadata: true)
    }
    private func appleRejection(_ envelope: [String: Any], status: Int) -> Bool {
        guard let error = envelope["error"] as? [String: Any], let code = error["code"] as? String,
              let message = error["message"] as? String, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              message.utf8.count <= 4096 else { return false }
        let expected: [Int: Set<String>] = [401: ["unauthenticated"], 403: ["forbidden"], 422: ["validation_failed", "apple_sign_in_failed"], 429: ["too_many_requests"]]
        return expected[status]?.contains(code) == true
    }
    // These typed methods are deliberately absent from SessionAction and the WebKit message policy.
    public func prepareNativeApple(expectedEpoch: Int) async throws -> AppleChallenge {
        guard !pending, account == nil, !uncertainAuthentication, epoch == expectedEpoch,
              let clientID = configuration.appleClientID else { throw NativeAppleFailure.beforeDispatch }
        pending = true; appleChallenge = nil
        defer { pending = false }
        let result = try await send(url: configuration.nativeAppleURL(exchange: false), method: "POST", body: ["client_id": clientID], purpose: .authenticationPreparation)
        let envelope = try nativeAppleData(result)
        guard result.response.statusCode == 201, let data = envelope["data"] as? [String: Any] else {
            if appleRejection(envelope, status: result.response.statusCode) { throw NativeAppleFailure.knownRejected }
            throw SessionFailure.unreadableResponse
        }
        let challenge = try AppleChallenge(object: data)
        try challenge.requireLive(at: Date())
        guard epoch == expectedEpoch, account == nil else { throw SessionFailure.staleReply }
        appleChallenge = challenge
        return challenge
    }
    public func signInWithApple(challengeID: String, credential: AppleCredential, expectedEpoch: Int) async throws -> VerifiedAccount {
        guard !pending, account == nil, !uncertainAuthentication, epoch == expectedEpoch,
              let challenge = appleChallenge, challenge.id == challengeID else { throw NativeAppleFailure.beforeDispatch }
        pending = true; authDispatched = false
        defer { pending = false; authDispatched = false; appleChallenge = nil }
        do {
            let object = try credential.exchangeObject(challenge: challenge, now: Date())
            guard let body = object as? [String: String] else { throw NativeAppleFailure.beforeDispatch }
            // Consume locally before dispatch. A new explicit authorization is required after any failure.
            appleUserID = nil
            resetVerifiedIdentity()
            let result = try await send(url: configuration.nativeAppleURL(exchange: true), method: "POST", body: body, purpose: .authentication)
            let envelope = try nativeAppleData(result)
            guard result.response.statusCode == 200, let data = envelope["data"] as? [String: Any] else {
                if result.response.statusCode == 422, appleRejection(envelope, status: 422) { throw NativeAppleFailure.knownRejected }
                throw SessionFailure.unknownOutcome
            }
            let exchange = try AppleExchange(object: data)
            let identity = try await verifyIdentity(expectedID: exchange.accountID, strictApple: true)
            // A missing app session does not prove that registration/grant rolled back.
            if identity.status == 401 { throw SessionFailure.unknownOutcome }
            guard identity.status == 200, let account else { throw SessionFailure.unknownOutcome }
            return account
        } catch {
            if (error as? NativeAppleFailure) == .knownRejected { uncertainAuthentication = false; throw NativeAppleFailure.knownRejected }
            if authDispatched { resetVerifiedIdentity(); uncertainAuthentication = true; throw NativeAppleFailure.uncertain }
            throw NativeAppleFailure.beforeDispatch
        }
    }

    public func readNativeAppleWallet(accountID: Int, expectedEpoch: Int) async throws -> AppleWallet {
        guard !pending, account?.id == accountID, epoch == expectedEpoch, !uncertainAuthentication else { throw SessionFailure.staleReply }
        pending = true; defer { pending = false }
        let result = try await request(path: "/me/credits")
        let envelope = try AppleAuthWire.envelope(result.data, contentType: result.response.value(forHTTPHeaderField: "Content-Type"), maximumBytes: configuration.maximumReplyBytes, requireMetadata: true)
        if result.response.statusCode == 401, appleRejection(envelope, status: 401) { try discardLocalSession(); throw SessionFailure.notSignedIn }
        guard result.response.statusCode == 200, account?.id == accountID, epoch == expectedEpoch,
              let data = envelope["data"] as? [String: Any] else { throw SessionFailure.unreadableResponse }
        let wallet = try AppleWallet(object: data)
        try saveSession(accountID: accountID)
        return wallet
    }

    // Admission holds the authoritative account/epoch stable across the atomic native journal ack.
    // No HTTP or generic command is exposed by this native-only entry point.
    public func acknowledgeNativeLoad(accountID: Int, expectedEpoch: Int, action: () async throws -> Void) async throws {
        guard !pending, account?.id == accountID, epoch == expectedEpoch, !uncertainAuthentication else { throw SessionFailure.staleReply }
        pending = true; defer { pending = false }
        try await action()
        guard account?.id == accountID, epoch == expectedEpoch, !uncertainAuthentication else { throw SessionFailure.staleReply }
    }

    private func normalizedLoadError(_ envelope: [String: Any], status: Int) -> Bool {
        guard let error = envelope["error"] as? [String: Any], let code = error["code"] as? String,
              code.range(of: "^[a-z][a-z0-9_]{0,99}$", options: .regularExpression) != nil,
              let message = error["message"] as? String, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              message.utf8.count <= 4096 else { return false }
        if status == 401 { return code == "unauthenticated" }
        if status == 402 { return code == "load_credits_exhausted" }
        return true
    }
    private func validateNativeLoad(_ target: NativeLoadTarget) throws {
        guard account?.id == target.accountID, epoch == target.epoch, !uncertainAuthentication else { throw SessionFailure.staleReply }
    }
    // This entry point is native-only: no SessionAction or WebKit message maps to it.
    public func performNativeLoad(_ target: NativeLoadTarget, authorize: @escaping () async throws -> Void) async throws -> NativeLoadResult {
        guard !pending else { throw NativeLoadFailure.beforeDispatch }
        pending = true; domainDispatched = false
        defer { pending = false; domainDispatched = false }
        do {
            try validateNativeLoad(target)
            let url = try configuration.nativeLoadURL(target, receipt: false)
            let result = try await send(url: url, method: "POST", body: ["idempotency_key": target.idempotencyKey], purpose: .careerLoad) {
                // Admission remains held while the adapter checks the real durable journal.
                try await authorize()
                try self.validateNativeLoad(target)
            }
            let reply = try apiReply(result)
            if reply.status == 401 {
                guard let envelope = try JSONSerialization.jsonObject(with: reply.body) as? [String: Any], normalizedLoadError(envelope, status: 401) else { throw SessionFailure.unreadableResponse }
                try discardLocalSession(); return .explicitRejection
            }
            try validateNativeLoad(target)
            guard let envelope = try JSONSerialization.jsonObject(with: reply.body) as? [String: Any] else { throw SessionFailure.unreadableResponse }
            if reply.status == 200 {
                guard let data = envelope["data"] as? [String: Any], wireBoolean(data["loaded"], equals: true),
                      let balance = data["balance"] as? NSNumber, CFGetTypeID(balance) != CFBooleanGetTypeID(),
                      balance.doubleValue >= 0, balance.doubleValue <= 9_007_199_254_740_991,
                      balance.doubleValue.rounded() == balance.doubleValue,
                      wireBoolean(data["unlimited"], equals: true) || wireBoolean(data["unlimited"], equals: false) else { throw SessionFailure.unreadableResponse }
                if let account { try saveSession(accountID: account.id) }
                return .responseReceived
            }
            guard [402, 403, 404, 409, 419, 422, 429].contains(reply.status), normalizedLoadError(envelope, status: reply.status) else { throw SessionFailure.unreadableResponse }
            return .explicitRejection
        } catch {
            // Domain outcome belongs to the durable journal, never to authDispatched/uncertainAuthentication.
            throw domainDispatched ? NativeLoadFailure.unknown : NativeLoadFailure.beforeDispatch
        }
    }
    public func readNativeLoadReceipt(_ target: NativeLoadTarget) async throws -> BrokerReply {
        guard !pending else { throw SessionFailure.busy }
        pending = true; defer { pending = false }
        try validateNativeLoad(target)
        let result = try await send(url: configuration.nativeLoadURL(target, receipt: true), purpose: .read)
        let reply = try apiReply(result)
        if reply.status == 401 { try discardLocalSession(); throw SessionFailure.notSignedIn }
        try validateNativeLoad(target)
        if (200...299).contains(reply.status), let account {
            try saveSession(accountID: account.id)
        }
        return reply
    }

    private func validateNativeMatch(_ target: NativeMatchTarget) throws {
        guard account?.id == target.accountID, epoch == target.epoch, !uncertainAuthentication else { throw SessionFailure.staleReply }
    }
    // Exactly first-friendly submission; no route/method/body proxy is exposed to JavaScript.
    public func performNativeFirstFriendly(_ target: NativeMatchTarget, submission: Data,
                                           authorize: @escaping () async throws -> Void) async throws -> BrokerReply {
        guard !pending else { throw NativeMatchFailure.beforeDispatch }
        pending = true; domainDispatched = false
        defer { pending = false; domainDispatched = false }
        do {
            try validateNativeMatch(target); try target.validateSubmission(submission)
            let result = try await send(url: configuration.nativeMatchURL(target), method: "POST", nativeBody: submission, purpose: .careerMatch) {
                try await authorize()
                try self.validateNativeMatch(target)
            }
            let reply = try apiReply(result)
            if reply.status == 401 { try discardLocalSession(); throw SessionFailure.notSignedIn }
            try validateNativeMatch(target)
            // Even a normalized command rejection does not release the persisted match intent.
            guard reply.status == 200 else { throw SessionFailure.unknownOutcome }
            if let account { try saveSession(accountID: account.id) }
            return reply
        } catch { throw domainDispatched ? NativeMatchFailure.unknown : NativeMatchFailure.beforeDispatch }
    }
    public func readNativeFirstFriendly(_ target: NativeMatchTarget, kind: NativeMatchRead) async throws -> BrokerReply {
        guard !pending else { throw SessionFailure.busy }
        pending = true; defer { pending = false }
        try validateNativeMatch(target)
        let result = try await send(url: configuration.nativeMatchURL(target, read: kind), purpose: .read)
        let reply = try apiReply(result)
        if reply.status == 401 { try discardLocalSession(); throw SessionFailure.notSignedIn }
        try validateNativeMatch(target)
        return reply
    }
    private func validateNativeWeekly(_ target:NativeWeeklyTarget) throws {
        guard account?.id == target.accountID,epoch == target.epoch,!uncertainAuthentication else { throw SessionFailure.staleReply }
    }
    public func performNativeWeekly(_ target:NativeWeeklyTarget,submission:Data,authorize:@escaping ()async throws->Void) async throws -> BrokerReply {
        guard !pending else { throw NativeWeeklyFailure.beforeDispatch }
        pending = true;domainDispatched = false;defer { pending = false;domainDispatched = false }
        do {
            try validateNativeWeekly(target);try target.validate(submission)
            let result = try await send(url:configuration.nativeWeeklyURL(target,receipt:false),method:"POST",nativeBody:submission,purpose:.careerWeekly) {
                try await authorize();try self.validateNativeWeekly(target)
            }
            let reply = try apiReply(result)
            if reply.status == 401 { try discardLocalSession();throw SessionFailure.notSignedIn }
            try validateNativeWeekly(target)
            guard reply.status == 200 else { throw SessionFailure.unknownOutcome }
            if let account { try saveSession(accountID:account.id) };return reply
        } catch { throw domainDispatched ? NativeWeeklyFailure.unknown:NativeWeeklyFailure.beforeDispatch }
    }
    public func readNativeWeeklyReceipt(_ target:NativeWeeklyTarget) async throws -> BrokerReply {
        guard !pending else { throw SessionFailure.busy };pending = true;defer { pending = false }
        try validateNativeWeekly(target)
        let result = try await send(url:configuration.nativeWeeklyURL(target,receipt:true),purpose:.weeklyRead)
        let reply = try apiReply(result)
        if reply.status == 401 { try discardLocalSession();throw SessionFailure.notSignedIn }
        try validateNativeWeekly(target);return reply
    }
    private func validateNativeDecision(_ target:NativeDecisionTarget)throws{
        guard account?.id==target.accountID,epoch==target.epoch,!uncertainAuthentication else{throw SessionFailure.staleReply}
    }
    public func performNativeDecision(_ target:NativeDecisionTarget,submission:Data,authorize:@escaping ()async throws->Void)async throws->BrokerReply{
        guard !pending else{throw NativeDecisionFailure.beforeDispatch};pending=true;domainDispatched=false;defer{pending=false;domainDispatched=false}
        do{
            try validateNativeDecision(target);try target.validate(submission)
            let result=try await send(url:configuration.nativeDecisionURL(target,receipt:false),method:"POST",nativeBody:submission,purpose:.careerDecision){
                try await authorize();try self.validateNativeDecision(target)
            }
            let reply=try apiReply(result);if reply.status==401{try discardLocalSession();throw SessionFailure.notSignedIn}
            try validateNativeDecision(target);guard reply.status==200 else{throw SessionFailure.unknownOutcome}
            if let account{try saveSession(accountID:account.id)};return reply
        }catch{throw domainDispatched ? NativeDecisionFailure.unknown:NativeDecisionFailure.beforeDispatch}
    }
    public func readNativeDecisionReceipt(_ target:NativeDecisionTarget)async throws->BrokerReply{
        guard !pending else{throw SessionFailure.busy};pending=true;defer{pending=false};try validateNativeDecision(target)
        let result=try await send(url:configuration.nativeDecisionURL(target,receipt:true),purpose:.decisionRead);let reply=try apiReply(result)
        if reply.status==401{try discardLocalSession();throw SessionFailure.notSignedIn};try validateNativeDecision(target);return reply
    }

    private func validateNativeOfferReview(_ target:NativeOfferReviewTarget)throws {
        guard account?.id==target.accountID,epoch==target.epoch,!uncertainAuthentication else { throw SessionFailure.staleReply }
    }
    public func performNativeOfferReview(_ target:NativeOfferReviewTarget,submission:Data,authorize:@escaping ()async throws->Void)async throws->BrokerReply {
        guard !pending else { throw NativeOfferReviewFailure.beforeDispatch };pending=true;domainDispatched=false;defer { pending=false;domainDispatched=false }
        do {
            try validateNativeOfferReview(target);try target.validate(submission)
            let result=try await send(url:configuration.nativeOfferReviewURL(target,receipt:false),method:"POST",nativeBody:submission,purpose:.careerOfferReview) {
                try await authorize();try self.validateNativeOfferReview(target)
            }
            let reply=try apiReply(result);if reply.status==401 { try discardLocalSession();throw SessionFailure.notSignedIn }
            try validateNativeOfferReview(target);guard reply.status==200 else { throw SessionFailure.unknownOutcome }
            if let account { try saveSession(accountID:account.id) };return reply
        } catch { throw domainDispatched ? NativeOfferReviewFailure.unknown:NativeOfferReviewFailure.beforeDispatch }
    }
    public func readNativeOfferReviewReceipt(_ target:NativeOfferReviewTarget)async throws->BrokerReply {
        guard !pending else { throw SessionFailure.busy };pending=true;defer { pending=false };try validateNativeOfferReview(target)
        let result=try await send(url:configuration.nativeOfferReviewURL(target,receipt:true),purpose:.offerReviewRead);let reply=try apiReply(result)
        if reply.status==401 { try discardLocalSession();throw SessionFailure.notSignedIn };try validateNativeOfferReview(target);return reply
    }
    private func performCurrent(_ action: SessionAction) async throws -> BrokerReply {
        switch action {
        case .bootstrap:
            return try await bootstrap()
        case .signIn(let email, let password):
            guard account == nil, !email.isEmpty, email.utf8.count <= 254,
                  !password.isEmpty, password.utf8.count <= 4096, !uncertainAuthentication else { throw SessionFailure.forbiddenRequest }
            appleUserID = nil
            resetVerifiedIdentity()
            let result = try await request(path: "/auth/login", method: "POST", body: ["email": email, "password": password], purpose: .authentication)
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
            return try await verifyIdentity(expectedID: expected, strictApple: appleUserID != nil)
        case .restore:
            guard account == nil else { throw SessionFailure.forbiddenRequest }
            guard let saved = try store.load(scope: configuration.scope) else { return try localReply(["restored": false]) }
            guard saved.scope == configuration.scope, saved.accountID > 0 else {
                try discardLocalSession(); throw SessionFailure.savedSessionInvalid
            }
            guard saved.appleUserID.map(Self.validAppleUserID) ?? true else { try discardLocalSession(); throw SessionFailure.savedSessionInvalid }
            appleUserID = saved.appleUserID
            do { try jar.restore(saved.session, configuration: configuration) }
            catch { try discardLocalSession(); throw SessionFailure.savedSessionInvalid }
            _ = try await bootstrap()
            return try await verifyIdentity(expectedID: saved.accountID, strictApple: saved.appleUserID != nil)
        case .logout:
            resetVerifiedIdentity()
            let result = try await request(path: "/auth/logout", method: "POST", purpose: .authentication)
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
                try saveSession(accountID: account.id)
            }
            return BrokerReply(status: reply.status, headers: reply.headers, body: reply.body, epoch: epoch)
        }
    }
}
