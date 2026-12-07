import Foundation

public struct StoredCookie: Codable {
    public let name: String
    public let value: String
    public let domain: String
    public let path: String
    public let secure: Bool
    public let httpOnly: Bool
    public let expiresAt: Date?

    public init(_ cookie: HTTPCookie) {
        name = cookie.name; value = cookie.value; domain = cookie.domain; path = cookie.path
        secure = cookie.isSecure; httpOnly = cookie.isHTTPOnly; expiresAt = cookie.expiresDate
    }
    public func cookie() throws -> HTTPCookie {
        var properties: [HTTPCookiePropertyKey: Any] = [.name: name, .value: value, .domain: domain, .path: path]
        if secure { properties[.secure] = "TRUE" }
        if httpOnly { properties[HTTPCookiePropertyKey("HttpOnly")] = "TRUE" }
        if let expiresAt { properties[.expires] = expiresAt }
        guard let cookie = HTTPCookie(properties: properties) else { throw SessionFailure.savedSessionInvalid }
        return cookie
    }
}

public struct PrivateCookieJar {
    private var cookies: [String: HTTPCookie] = [:]
    public init() {}
    public mutating func clear() { cookies.removeAll() }

    private func validate(_ cookie: HTTPCookie, configuration: SessionConfiguration, deleting: Bool = false) throws {
        let domain = cookie.domain.hasPrefix(".") ? String(cookie.domain.dropFirst()) : cookie.domain
        let basePath = configuration.applicationBase.path
        let pathCoversBase = cookie.path == "/" || basePath == cookie.path || basePath.hasPrefix(cookie.path.hasSuffix("/") ? cookie.path : cookie.path + "/")
        guard [configuration.sessionCookieName, "XSRF-TOKEN"].contains(cookie.name),
              domain.lowercased() == configuration.applicationBase.host?.lowercased(), pathCoversBase,
              cookie.path.hasPrefix("/"), !cookie.path.contains(".."), !cookie.path.contains("%"),
              cookie.isSecure || configuration.allowsInsecureLoopback,
              cookie.name != configuration.sessionCookieName || cookie.isHTTPOnly,
              (deleting || !cookie.value.isEmpty), cookie.value.utf8.count <= 8192,
              cookie.value.utf8.allSatisfy({ $0 > 31 && $0 != 127 && $0 != 59 }) else { throw SessionFailure.cookiePolicy }
    }

    public mutating func ingest(_ response: HTTPURLResponse, configuration: SessionConfiguration, now: Date = Date()) throws {
        guard let url = response.url, configuration.matchesOrigin(url) else { throw SessionFailure.cookiePolicy }
        let headers = response.allHeaderFields.reduce(into: [String: String]()) { result, item in
            if let key = item.key as? String { result[key] = String(describing: item.value) }
        }
        let incoming = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
            .filter { [configuration.sessionCookieName, "XSRF-TOKEN"].contains($0.name) }
        guard Set(incoming.map(\.name)).count == incoming.count else { throw SessionFailure.cookiePolicy }
        var next = cookies
        for cookie in incoming {
            let deleting = cookie.expiresDate.map { $0 <= now } ?? false
            try validate(cookie, configuration: configuration, deleting: deleting)
            if deleting { next.removeValue(forKey: cookie.name) }
            else { next[cookie.name] = cookie }
        }
        cookies = next
    }

    public mutating func restore(_ stored: StoredCookie, configuration: SessionConfiguration, now: Date = Date()) throws {
        let cookie = try stored.cookie()
        try validate(cookie, configuration: configuration)
        guard cookie.name == configuration.sessionCookieName, cookie.expiresDate.map({ $0 > now }) ?? true else { throw SessionFailure.savedSessionInvalid }
        cookies = [cookie.name: cookie]
    }

    public func header(for url: URL, configuration: SessionConfiguration, now: Date = Date()) throws -> String? {
        guard configuration.matchesOrigin(url) else { throw SessionFailure.forbiddenRequest }
        let selected = cookies.values.filter { cookie in
            (cookie.expiresDate.map { $0 > now } ?? true) &&
            (url.path == cookie.path || url.path.hasPrefix(cookie.path.hasSuffix("/") ? cookie.path : cookie.path + "/"))
        }.sorted { $0.name < $1.name }
        return selected.isEmpty ? nil : HTTPCookie.requestHeaderFields(with: selected)["Cookie"]
    }

    public func csrfToken(now: Date = Date()) throws -> String {
        guard let cookie = cookies["XSRF-TOKEN"], cookie.expiresDate.map({ $0 > now }) ?? true,
              let decoded = cookie.value.removingPercentEncoding, !decoded.isEmpty,
              decoded.utf8.allSatisfy({ $0 > 31 && $0 != 127 }) else { throw SessionFailure.bootstrapRequired }
        return decoded
    }

    public func session(configuration: SessionConfiguration, now: Date = Date()) throws -> StoredCookie {
        guard let cookie = cookies[configuration.sessionCookieName], cookie.expiresDate.map({ $0 > now }) ?? true else { throw SessionFailure.bootstrapRequired }
        try validate(cookie, configuration: configuration)
        return StoredCookie(cookie)
    }
}
