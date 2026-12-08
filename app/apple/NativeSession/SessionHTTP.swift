import Foundation

public struct SessionHTTPResponse {
    public let response: HTTPURLResponse
    public let data: Data
}
public enum SessionReplyBudget { case configured, nativeWeeklyAccounts, nativeClubDecision, nativeOfferReview }
public final class SessionHTTPClient: NSObject, URLSessionTaskDelegate {
    private var session: URLSession!
    private let maximumReplyBytes: Int

    public init(configuration: SessionConfiguration, protocolClasses: [AnyClass]? = nil) {
        maximumReplyBytes = configuration.maximumReplyBytes
        super.init()
        let settings = URLSessionConfiguration.ephemeral
        settings.httpCookieStorage = nil
        settings.httpShouldSetCookies = false
        settings.urlCache = nil
        settings.urlCredentialStorage = nil
        settings.requestCachePolicy = .reloadIgnoringLocalCacheData
        settings.timeoutIntervalForRequest = configuration.timeout
        settings.timeoutIntervalForResource = configuration.timeout
        if let protocolClasses { settings.protocolClasses = protocolClasses }
        session = URLSession(configuration: settings, delegate: self, delegateQueue: nil)
    }
    public func close() { session.invalidateAndCancel() }
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                           newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
    public func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                           completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        completionHandler(challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust ? .performDefaultHandling : .cancelAuthenticationChallenge, nil)
    }
    public func send(_ request: URLRequest, budget: SessionReplyBudget = .configured) async throws -> SessionHTTPResponse {
        let limit:Int
        switch budget{
        case .configured:limit=maximumReplyBytes
        case .nativeWeeklyAccounts:limit=16*1024*1024
        case .nativeClubDecision:limit=128*1024
        case .nativeOfferReview:limit=512*1024
        }
        let (bytes, response) = try await session.bytes(for: request)
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse, http.url == request.url else { throw SessionFailure.unreadableResponse }
        guard http.expectedContentLength <= limit else { throw SessionFailure.responseTooLarge }
        var data = Data()
        data.reserveCapacity(min(limit, max(0, Int(http.expectedContentLength))))
        for try await byte in bytes {
            guard data.count < limit else { throw SessionFailure.responseTooLarge }
            data.append(byte)
        }
        return SessionHTTPResponse(response: http, data: data)
    }
}
