import Foundation
private final class Store: SessionSecretStore {
 func load(scope: String) throws -> SavedSession? { nil }
 func save(_ record: SavedSession) throws {}
 func clear(scope: String) throws {}
}
private final class ProbeProtocol: URLProtocol {
 static var fault = "login"
 static var dispatches = 0
 override class func canInit(with request: URLRequest) -> Bool { true }
 override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
 override func startLoading() {
  Self.dispatches += 1
  let bootstrap=request.url!.path=="/", failed=request.url!.path.hasSuffix("/auth/"+(Self.fault == "identityAfterLogin" ? "me" : Self.fault))
  var headers=["Content-Type":bootstrap ? "text/html" : "application/json"]
  if bootstrap { headers["Set-Cookie"]="gaffer_session=synthetic; Path=/; Secure; HttpOnly, XSRF-TOKEN=synthetic; Path=/; Secure" }
  let body: String
  if bootstrap { body="bootstrap" }
  else if failed { body="{\"error\":{\"code\":\"server_error\"}}" }
  else if request.url!.path.hasSuffix("/auth/me") { body="{\"data\":{\"id\":1,\"email\":\"synthetic@example.test\",\"role\":\"player\",\"account_state\":\"active\"}}" }
  else { body="{\"data\":{\"authenticated\":true}}" }
  client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:failed ? 500 : 200,httpVersion:nil,headerFields:headers)!,cacheStoragePolicy:.notAllowed)
  client?.urlProtocol(self,didLoad:Data(body.utf8));client?.urlProtocolDidFinishLoading(self)
 }
 override func stopLoading() {}
}
@main struct Probe {
 static func main() async throws {
  var failures=0
  for fault in ["login","logout","identityAfterLogin"] {
   ProbeProtocol.fault=fault;ProbeProtocol.dispatches=0
   let config=try SessionConfiguration(applicationBase:URL(string:"https://example.test/")!,sessionCookieName:"gaffer_session")
   let http=SessionHTTPClient(configuration:config,protocolClasses:[ProbeProtocol.self])
   let broker=NativeSessionBroker(configuration:config,http:http,store:Store())
   _=try await broker.perform(.bootstrap)
   if fault=="logout" { _=try await broker.perform(.signIn(email:"synthetic@example.test",password:"synthetic")) }
   do {
    if fault != "logout" { _=try await broker.perform(.signIn(email:"synthetic@example.test",password:"synthetic")) }
    else { _=try await broker.perform(.logout) }
   } catch { }
   let status=await broker.status(),expectedDispatches=fault=="login" ? 2 : (fault=="logout" ? 4 : 3)
   let pass=status.uncertainAuthentication && status.account==nil && ProbeProtocol.dispatches==expectedDispatches
   print("POST \(fault) JSON500 uncertainAuthentication=\(status.uncertainAuthentication) accountCleared=\(status.account==nil) exactDispatches=\(ProbeProtocol.dispatches==expectedDispatches) pass=\(pass)")
   if !pass { failures += 1 };http.close()
  }
  if failures>0 { exit(1) }
 }
}
