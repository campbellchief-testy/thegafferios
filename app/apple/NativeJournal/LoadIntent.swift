import Foundation
import CryptoKit

public enum JournalFailure: String, Error {
    case invalidIntent, inaccessible, corrupt, persistenceFailed, busy, pendingOutcome, mismatchedIntent, receiptRequired, staleReceipt
}
public struct JournalScope: Codable, Equatable {
    public let applicationBase: String
    public let accountID: Int
    public init(applicationBase: URL, accountID: Int, allowDebugLoopbackHTTP: Bool = false) throws {
        guard Self.validID(accountID), var parts = URLComponents(url: applicationBase, resolvingAgainstBaseURL: false),
              let host = parts.host?.lowercased(), !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil, !parts.percentEncodedPath.contains("%"),
              parts.path.utf8.allSatisfy({ $0 >= 32 && $0 <= 126 }), !parts.path.contains("\\"), !parts.path.contains("//"),
              !parts.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
              parts.port.map({ (1...65535).contains($0) }) ?? true else { throw JournalFailure.invalidIntent }
        let scheme = parts.scheme?.lowercased()
        var debug = false
        #if DEBUG
        debug = allowDebugLoopbackHTTP && scheme == "http" && ["127.0.0.1", "localhost", "::1"].contains(host)
        #endif
        guard scheme == "https" || debug else { throw JournalFailure.invalidIntent }
        parts.scheme = scheme; parts.host = host
        if parts.port == (scheme == "https" ? 443 : 80) { parts.port = nil }
        if parts.path.isEmpty { parts.path = "/" }
        if !parts.path.hasSuffix("/") { parts.path += "/" }
        guard let canonical = parts.url?.absoluteString, canonical.utf8.count <= 2048 else { throw JournalFailure.invalidIntent }
        self.applicationBase = canonical; self.accountID = accountID
    }
    public static func validID(_ id: Int) -> Bool { id > 0 && id <= 9_007_199_254_740_991 }
    public var storageKey: String { journalSHA256(Data("\(applicationBase)\nuser=\(accountID)\n".utf8)) }
}
public struct LoadIntent: Codable, Equatable {
    public let scope: JournalScope
    public let careerID: Int
    public let idempotencyKey: String
    public let digest: String
    public init(scope: JournalScope, careerID: Int, idempotencyKey: String) throws {
        guard JournalScope.validID(careerID), idempotencyKey.utf8.count == 36,
              idempotencyKey.range(of: "^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$", options: .regularExpression) != nil else { throw JournalFailure.invalidIntent }
        self.scope = scope; self.careerID = careerID; self.idempotencyKey = idempotencyKey
        digest = journalSHA256(Data(Self.preimage(accountID: scope.accountID, careerID: careerID, key: idempotencyKey).utf8))
    }
    public static func preimage(accountID: Int, careerID: Int, key: String) -> String {
        "career-load:v1\nuser=\(accountID)\ncareer=\(careerID)\nidempotency_key=\(key)\n"
    }
    func validated(for scope: JournalScope) throws {
        let original = try LoadIntent(scope: scope, careerID: careerID, idempotencyKey: idempotencyKey)
        guard self.scope == scope, digest == original.digest else { throw JournalFailure.corrupt }
    }
}
func journalSHA256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
