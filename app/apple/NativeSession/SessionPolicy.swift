import Foundation

public enum SessionFailure: String, Error {
    case unconfigured, invalidConfiguration, forbiddenRequest, untrustedFrame, busy
    case cookiePolicy, bootstrapRequired, responseTooLarge, unreadableResponse, unknownOutcome
    case notSignedIn, accountMismatch, secureStorageUnavailable, savedSessionInvalid, staleReply
}

// Native-only typed target; this does not add a route to the WebKit/general read policy.
public struct NativeLoadTarget {
    public let careerID: Int
    public let idempotencyKey: String
    public let accountID: Int
    public let epoch: Int
    public init(careerID: Int, idempotencyKey: String, accountID: Int, epoch: Int) throws {
        guard careerID > 0, careerID <= 9_007_199_254_740_991, accountID > 0, accountID <= 9_007_199_254_740_991,
              epoch >= 0, epoch <= 9_007_199_254_740_991, idempotencyKey.utf8.count == 36,
              idempotencyKey.range(of: "^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$", options: .regularExpression) != nil else { throw SessionFailure.forbiddenRequest }
        self.careerID = careerID; self.idempotencyKey = idempotencyKey; self.accountID = accountID; self.epoch = epoch
    }
}

public struct SessionConfiguration {
    public let applicationBase: URL
    public let apiBase: URL
    public let sessionCookieName: String
    public let appleClientID: String?
    public let timeout: TimeInterval
    public let maximumReplyBytes: Int
    public let allowsInsecureLoopback: Bool
    public var scope: String { applicationBase.absoluteString }

    public init(applicationBase: URL, sessionCookieName: String, allowDebugLoopbackHTTP: Bool = false,
                appleClientID: String? = nil, timeout: TimeInterval = 30, maximumReplyBytes: Int = 8 * 1024 * 1024) throws {
        guard var parts = URLComponents(url: applicationBase, resolvingAgainstBaseURL: false),
              let host = parts.host?.lowercased(), !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              !parts.percentEncodedPath.contains("%"), !parts.path.contains("\\"), !parts.path.contains("//"),
              !parts.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
              applicationBase.absoluteString.utf8.count <= 2048,
              !sessionCookieName.isEmpty, sessionCookieName.utf8.count <= 100,
              sessionCookieName.utf8.allSatisfy({ $0 >= 33 && $0 <= 126 }),
              sessionCookieName.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil,
              sessionCookieName != "XSRF-TOKEN", timeout > 0, timeout <= 120,
              maximumReplyBytes > 0, maximumReplyBytes <= 32 * 1024 * 1024 else { throw SessionFailure.invalidConfiguration }
        let scheme = parts.scheme?.lowercased()
        var debugHTTP = false
        #if DEBUG
        debugHTTP = allowDebugLoopbackHTTP && scheme == "http" && ["127.0.0.1", "localhost", "::1"].contains(host)
        #endif
        guard scheme == "https" || debugHTTP, parts.port.map({ (1...65535).contains($0) }) ?? true else { throw SessionFailure.invalidConfiguration }
        parts.scheme = scheme
        parts.host = host
        if parts.path.isEmpty { parts.path = "/" }
        if !parts.path.hasSuffix("/") { parts.path += "/" }
        guard let base = parts.url, let api = URL(string: "api/v1/", relativeTo: base)?.absoluteURL else { throw SessionFailure.invalidConfiguration }
        if let appleClientID {
            guard !appleClientID.isEmpty, appleClientID.utf8.count <= 255, appleClientID.utf8.allSatisfy({ $0 >= 33 && $0 <= 126 }) else { throw SessionFailure.invalidConfiguration }
        }
        self.appleClientID = appleClientID
        self.applicationBase = base
        self.apiBase = api
        self.sessionCookieName = sessionCookieName
        self.timeout = timeout
        self.maximumReplyBytes = maximumReplyBytes
        self.allowsInsecureLoopback = debugHTTP
    }

    public func apiURL(path: String, method: String) throws -> URL {
        guard path.utf8.count <= 512, path.utf8.allSatisfy({ $0 >= 33 && $0 <= 126 }), path.hasPrefix("/"), !path.contains("%"), !path.contains("?"),
              !path.contains("#"), !path.contains("\\"), !path.contains(".."), !path.contains("//") else { throw SessionFailure.forbiddenRequest }
        let auth = method == "POST" && ["/auth/login", "/auth/logout"].contains(path)
        let reads = ["^/auth/me$", "^/career-setup$", "^/careers$", "^/careers/[1-9][0-9]*$",
                     "^/careers/[1-9][0-9]*/(economy|living-career)$",
                     "^/careers/[1-9][0-9]*/football/(club|squad|divisions|fixtures|calendar)$",
                     "^/me/credits$", "^/commerce/(catalogue|chairmen)$"]
        guard auth || (method == "GET" && reads.contains(where: { path.range(of: $0, options: .regularExpression) != nil })),
              let url = URL(string: String(path.dropFirst()), relativeTo: apiBase)?.absoluteURL,
              matchesOrigin(url), url.path.hasPrefix(apiBase.path) else { throw SessionFailure.forbiddenRequest }
        return url
    }

    public func nativeLoadURL(_ target: NativeLoadTarget, receipt: Bool) throws -> URL {
        let path = "careers/\(target.careerID)/loads" + (receipt ? "/" + target.idempotencyKey : "")
        guard let url = URL(string: path, relativeTo: apiBase)?.absoluteURL,
              matchesOrigin(url), url.path.hasPrefix(apiBase.path) else { throw SessionFailure.forbiddenRequest }
        return url
    }

    public func nativeAppleURL(exchange: Bool) throws -> URL {
        guard appleClientID != nil,
              let url = URL(string: "auth/apple/" + (exchange ? "exchange" : "challenges"), relativeTo: apiBase)?.absoluteURL,
              matchesOrigin(url), url.path.hasPrefix(apiBase.path) else { throw SessionFailure.forbiddenRequest }
        return url
    }

    public func matchesOrigin(_ url: URL) -> Bool {
        func port(_ value: URL) -> Int { value.port ?? (value.scheme == "https" ? 443 : 80) }
        return url.scheme?.lowercased() == applicationBase.scheme && url.host?.lowercased() == applicationBase.host &&
            port(url) == port(applicationBase) && url.user == nil && url.password == nil
    }
}

public struct TrustedGameFrame {
    public let mainFrame: Bool
    public let matchesView: Bool
    public let requestURL: URL?
    public let originProtocol: String
    public let originHost: String
    public let originPort: Int
    public let suppliedBinding: String
    public func validate(expectedBinding: String) throws {
        guard mainFrame, matchesView, suppliedBinding == expectedBinding, !expectedBinding.isEmpty,
              originProtocol == "gaffer", originHost == "app", originPort == 0,
              let url = requestURL, url.scheme == "gaffer", url.host == "app", url.port == nil,
              url.user == nil, url.password == nil, url.path == "/index.html", url.query == nil else { throw SessionFailure.untrustedFrame }
    }
}
