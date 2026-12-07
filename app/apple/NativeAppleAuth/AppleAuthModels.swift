import Foundation
import CoreFoundation
import CryptoKit

public enum AppleAuthFailure: String, Error {
    case invalidDTO, invalidCredential, expiredChallenge, stateMismatch, busy, contextChanged
    case cancelled, preparationFailed, knownRejected, uncertainAuthentication, identityMismatch, walletUnavailable
}

// Object seam only: a future HTTP codec must reject duplicate raw JSON keys and enforce body caps.
private enum AppleFields {
    static let safe = 9_007_199_254_740_991
    static func exact(_ object: [String: Any], _ keys: [String]) throws {
        guard Set(object.keys) == Set(keys) else { throw AppleAuthFailure.invalidDTO }
    }
    static func integer(_ value: Any?, positive: Bool = false) throws -> Int {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              !["f", "d"].contains(String(cString: number.objCType)),
              let result = Int(number.stringValue), result >= (positive ? 1 : -safe), result <= safe else { throw AppleAuthFailure.invalidDTO }
        return result
    }
    static func boolean(_ value: Any?) throws -> Bool {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { throw AppleAuthFailure.invalidDTO }
        return number.boolValue
    }
    static func text(_ value: Any?, max: Int, empty: Bool = false) throws -> String {
        guard let text = value as? String, (empty || !text.isEmpty), text.utf8.count <= max,
              !text.unicodeScalars.contains(where: { $0.value < 32 || $0.value == 127 }) else { throw AppleAuthFailure.invalidDTO }
        return text
    }
    static func nullableText(_ value: Any?, max: Int) throws -> String? {
        if value is NSNull { return nil }
        return try text(value, max: max)
    }
    static func displayText(_ value: Any?, nullable: Bool = false, empty: Bool = false) throws -> String? {
        if nullable, value is NSNull { return nil }
        guard let text = value as? String, (empty || !text.isEmpty), text.utf8.count <= 32 * 1024 * 1024 else { throw AppleAuthFailure.invalidDTO }
        return text
    }
    static func date(_ text: String, secondsZOnly: Bool = false) throws -> Date {
        let pattern = secondsZOnly ? "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" : "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]{1,9})?(Z|[+-][0-9]{2}:[0-9]{2})$"
        guard text.range(of: pattern, options: .regularExpression) != nil else { throw AppleAuthFailure.invalidDTO }
        let fields = text.prefix(19).split(whereSeparator: { "-T:".contains($0) }).compactMap { Int($0) }
        guard fields.count == 6, fields[0] > 0, (0...23).contains(fields[3]), (0...59).contains(fields[4]), (0...59).contains(fields[5]) else { throw AppleAuthFailure.invalidDTO }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = DateComponents(year: fields[0], month: fields[1], day: fields[2], hour: fields[3], minute: fields[4], second: fields[5])
        guard let candidate = calendar.date(from: components), calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: candidate) == components else { throw AppleAuthFailure.invalidDTO }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions.insert(.withFractionalSeconds)
        guard !secondsZOnly, let date = formatter.date(from: text) else { throw AppleAuthFailure.invalidDTO }
        return date
    }
}

public struct AppleChallenge: CustomStringConvertible, CustomDebugStringConvertible {
    public let id: String
    let nonce: String
    let state: String
    public let expiresAt: Date
    public var description: String { "AppleChallenge(redacted)" }
    public var debugDescription: String { description }
    public init(object: [String: Any]) throws {
        try AppleFields.exact(object, ["challenge_id", "nonce", "state", "expires_at"])
        id = try AppleFields.text(object["challenge_id"], max: 36)
        guard id.range(of: "^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", options: .regularExpression) != nil else { throw AppleAuthFailure.invalidDTO }
        nonce = try AppleFields.text(object["nonce"], max: 43)
        state = try AppleFields.text(object["state"], max: 43)
        guard Self.canonicalRandomText(nonce), Self.canonicalRandomText(state) else { throw AppleAuthFailure.invalidDTO }
        expiresAt = try AppleFields.date(AppleFields.text(object["expires_at"], max: 20), secondsZOnly: true)
    }
    public static func canonicalRandomText(_ text: String) -> Bool {
        guard text.utf8.count == 43, text.range(of: "^[A-Za-z0-9_-]{43}$", options: .regularExpression) != nil,
              let bytes = Data(base64Encoded: text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + "="), bytes.count == 32 else { return false }
        return bytes.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") == text
    }
    public var requestNonceSHA256: String { SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined() }
    public func requireLive(at now: Date) throws { guard expiresAt > now else { throw AppleAuthFailure.expiredChallenge } }
}

public struct AppleCredential: CustomStringConvertible, CustomDebugStringConvertible {
    let state: String
    let identityToken: String
    let authorizationCode: String
    let givenName: String?
    let familyName: String?
    public var description: String { "AppleCredential(redacted)" }
    public var debugDescription: String { description }
    public init(state: String, identityToken: Data, authorizationCode: Data, givenName: String? = nil, familyName: String? = nil) throws {
        guard AppleChallenge.canonicalRandomText(state), let token = String(data: identityToken, encoding: .utf8),
              let code = String(data: authorizationCode, encoding: .utf8) else { throw AppleAuthFailure.invalidCredential }
        do {
            self.identityToken = try AppleFields.text(token, max: 12_288)
            self.authorizationCode = try AppleFields.text(code, max: 1_024)
            self.givenName = try givenName.map { try AppleFields.text($0, max: 256, empty: true) }
            self.familyName = try familyName.map { try AppleFields.text($0, max: 256, empty: true) }
        } catch { throw AppleAuthFailure.invalidCredential }
        let pieces = token.split(separator: ".", omittingEmptySubsequences: false)
        guard pieces.count == 3, pieces.allSatisfy({ !$0.isEmpty && $0.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil }) else { throw AppleAuthFailure.invalidCredential }
        self.state = state
    }
    public func exchangeObject(challenge: AppleChallenge, now: Date) throws -> [String: Any] {
        try challenge.requireLive(at: now)
        guard state == challenge.state else { throw AppleAuthFailure.stateMismatch }
        var result: [String: Any] = ["challenge_id": challenge.id, "state": state, "identity_token": identityToken, "authorization_code": authorizationCode]
        if let givenName { result["given_name"] = givenName }
        if let familyName { result["family_name"] = familyName }
        guard try JSONSerialization.data(withJSONObject: result).count <= 16_384 else { throw AppleAuthFailure.invalidCredential }
        return result
    }
}

public struct AppleExchange {
    public let accountID: Int
    public init(object: [String: Any]) throws {
        try AppleFields.exact(object, ["authenticated", "account_id"])
        guard try AppleFields.boolean(object["authenticated"]) else { throw AppleAuthFailure.invalidDTO }
        accountID = try AppleFields.integer(object["account_id"], positive: true)
    }
}

public struct AppleAccount: Equatable {
    public let id: Int
    public let email: String?
    public let role: String
    public let accountState: String
    public init(object: [String: Any]) throws {
        try AppleFields.exact(object, ["id", "email", "role", "account_state"])
        id = try AppleFields.integer(object["id"], positive: true)
        email = try AppleFields.nullableText(object["email"], max: 254)
        if let email, !email.contains("@") { throw AppleAuthFailure.invalidDTO }
        role = try AppleFields.text(object["role"], max: 32)
        accountState = try AppleFields.text(object["account_state"], max: 32)
        guard ["player", "administrator"].contains(role), accountState == "active" else { throw AppleAuthFailure.invalidDTO }
    }
}

public struct AppleWallet: Equatable {
    public struct Entry: Equatable {
        public let type: String
        public let amount: Int
        public let balanceAfter: Int
        public let reason: String?
        public let createdAt: Date
    }
    public let balance: Int
    public let purchasableDebt: Int
    public let unlimited: Bool
    public let history: [Entry]
    public init(object: [String: Any]) throws {
        try AppleFields.exact(object, ["balance", "purchasable_debt", "unlimited", "history"])
        balance = try AppleFields.integer(object["balance"])
        purchasableDebt = try AppleFields.integer(object["purchasable_debt"])
        unlimited = try AppleFields.boolean(object["unlimited"])
        guard let rows = object["history"] as? [[String: Any]], rows.count <= 50 else { throw AppleAuthFailure.invalidDTO }
        history = try rows.map { row in
            try AppleFields.exact(row, ["type", "amount", "balance_after", "reason", "created_at"])
            return try Entry(type: AppleFields.displayText(row["type"])!, amount: AppleFields.integer(row["amount"]), balanceAfter: AppleFields.integer(row["balance_after"]), reason: AppleFields.displayText(row["reason"], nullable: true, empty: true), createdAt: AppleFields.date(AppleFields.text(row["created_at"], max: 64)))
        }
    }
}
