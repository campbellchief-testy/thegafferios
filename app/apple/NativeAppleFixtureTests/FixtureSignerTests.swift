#if DEBUG && GAFFER_FIXTURE_TEST
import Foundation
import Security
import CoreFoundation

private enum Failure: Error { case check(String) }
private var checks = 0
private func check(_ value: Bool, _ name: String) throws { checks += 1; if !value { throw Failure.check(name) } }
private func rejects(_ name: String, _ action: () throws -> Void) throws {
    do { try action(); throw Failure.check(name) }
    catch is NativeFixtureFailure { checks += 1 }
    catch is AppleAuthFailure { checks += 1 }
}
private func openssl(_ arguments: [String], input: Data? = nil) throws -> Data {
    let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/bin/openssl"); process.arguments = arguments
    let output = Pipe(); process.standardOutput = output; process.standardError = FileHandle.nullDevice
    if let input {
        let pipe = Pipe(); process.standardInput = pipe
        try process.run(); pipe.fileHandleForWriting.write(input); try pipe.fileHandleForWriting.close()
    } else { process.standardInput = FileHandle.nullDevice; try process.run() }
    let result = output.fileHandleForReading.readDataToEndOfFile(); process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw Failure.check("test key setup") }
    return result
}
private func randomDER(bits: Int) throws -> Data {
    // Test setup only: memory pipes provide foreign PKCS1 DER and avoid host key-generation services.
    let pem = try openssl(["genrsa", String(bits)])
    return try openssl(["rsa", "-outform", "DER"], input: pem)
}
private func importKey(_ der: Data) throws -> SecKey {
    var failure: Unmanaged<CFError>?
    guard let key = SecKeyCreateWithData(der as CFData, [kSecAttrKeyType as String: kSecAttrKeyTypeRSA, kSecAttrKeyClass as String: kSecAttrKeyClassPrivate] as CFDictionary, &failure) else {
        let error = failure?.takeRetainedValue()
        throw Failure.check("test key import " + (error.map { CFErrorGetDomain($0) as String } ?? "unavailable") + "/" + String(error.map { CFErrorGetCode($0) } ?? 0))
    }
    return key
}
private func external(_ key: SecKey) throws -> Data {
    guard let data = SecKeyCopyExternalRepresentation(key, nil) as Data? else { throw Failure.check("test export") }; return data
}
private func configuration(base: String = "http://127.0.0.1:18765/", client: String = "uk.co.thegafferfootballgame.preview", allow: Bool = true) throws -> SessionConfiguration {
    try SessionConfiguration(applicationBase: URL(string: base)!, sessionCookieName: "fixture_session", allowDebugLoopbackHTTP: allow, appleClientID: client)
}
private func environment(_ der: Data) -> [String: String] {
    ["GAFFER_NATIVE_APPLE_FIXTURE_MODE": "signed-loopback-v1", "GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER": der.base64EncodedString(), "GAFFER_NATIVE_APPLE_FIXTURE_SUBJECT": "native.fixture.player", "GAFFER_NATIVE_APPLE_FIXTURE_KID": "fixtureAppleRSA"]
}
private func decode(_ value: Substring) throws -> Data {
    let text = String(value).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    guard let data = Data(base64Encoded: text + String(repeating: "=", count: (4 - text.count % 4) % 4)) else { throw Failure.check("token encoding") }; return data
}
@main private struct Tests {
    static func main() throws {
        let der = try randomDER(bits: 2048)
        let original = try importKey(der)
        let env = environment(der)
        let config = try configuration()
        let parsed = try NativeSignedFixtureConfiguration.parse(environment: env, configuration: config, bundleID: NativeSignedFixtureConfiguration.audience)
        try check(parsed?.privateDER == der, "private DER imported only from explicit in-memory environment")
        try check(try NativeSignedFixtureConfiguration.parse(environment: [:], configuration: config, bundleID: NativeSignedFixtureConfiguration.audience) == nil, "no fixture by default")
        try check(!String(describing: parsed!).contains(der.base64EncodedString()) && !String(reflecting: parsed!).contains(der.base64EncodedString()), "configuration descriptions redacted")
        for (key, value) in [("GAFFER_NATIVE_APPLE_FIXTURE_MODE", "other"), ("GAFFER_NATIVE_APPLE_FIXTURE_SUBJECT", "other.subject"), ("GAFFER_NATIVE_APPLE_FIXTURE_KID", "other-key"), ("GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER", "not-DER"), ("GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER", der.base64EncodedString() + "\n")] {
            var changed = env; changed[key] = value
            try rejects("strict selector " + key) { _ = try NativeSignedFixtureConfiguration.parse(environment: changed, configuration: config, bundleID: NativeSignedFixtureConfiguration.audience) }
        }
        for missing in env.keys {
            var changed = env; changed.removeValue(forKey: missing)
            try rejects("partial fixture environment") { _ = try NativeSignedFixtureConfiguration.parse(environment: changed, configuration: config, bundleID: NativeSignedFixtureConfiguration.audience) }
        }
        for base in ["https://production.invalid/", "https://127.0.0.1:18765/", "http://127.0.0.1:18765/Other/", "http://localhost/"] {
            let changed = try configuration(base: base)
            try rejects("fixture fixed explicit loopback only") { _ = try NativeSignedFixtureConfiguration.parse(environment: env, configuration: changed, bundleID: NativeSignedFixtureConfiguration.audience) }
        }
        try rejects("wrong actual bundle") { _ = try NativeSignedFixtureConfiguration.parse(environment: env, configuration: config, bundleID: "another.bundle") }
        try rejects("wrong configured audience") { _ = try NativeSignedFixtureConfiguration.parse(environment: env, configuration: configuration(client: "another.bundle"), bundleID: NativeSignedFixtureConfiguration.audience) }
        try rejects("invalid private key bytes") { _ = try NativeFixtureRSASigner(der: Data(repeating: 0, count: 1024)) }
        try rejects("RSA1024 not fixture signing key") { _ = try NativeFixtureRSASigner(der: randomDER(bits: 1024)) }
        guard let publicKey = SecKeyCopyPublicKey(original) else { throw Failure.check("test public key") }
        try rejects("public key not private signing key") { _ = try NativeFixtureRSASigner(der: external(publicKey)) }
        let signer = try NativeFixtureRSASigner(der: der)
        try check(!String(describing: signer).contains(der.base64EncodedString()) && !String(reflecting: signer).contains(der.base64EncodedString()), "signer descriptions redacted")
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let formatter = ISO8601DateFormatter()
        let challenge = try AppleChallenge(object: ["challenge_id": "01234567-89ab-4cde-8f01-23456789abcd", "nonce": "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "state": "__________________________________________8", "expires_at": formatter.string(from: now.addingTimeInterval(300))])
        let credential = try signer.credential(challenge: challenge, now: now)
        let exchange = try credential.exchangeObject(challenge: challenge, now: now)
        guard let token = exchange["identity_token"] as? String, let code = exchange["authorization_code"] as? String else { throw Failure.check("token/code") }
        try check(token == code && code.utf8.count <= 1024, "one self-contained code fits frozen native bound")
        let parts = token.split(separator: ".")
        try check(parts.count == 3, "compact signed token")
        let header = try AppleAuthWire.object(decode(parts[0]), maximumBytes: 1024)
        let claims = try AppleAuthWire.object(decode(parts[1]), maximumBytes: 1024)
        try check(Set(header.keys) == ["alg", "kid"] && header["alg"] as? String == "RS256" && header["kid"] as? String == "fixtureAppleRSA", "fixed reviewed algorithm and fixture kid")
        try check(Set(claims.keys) == ["iss", "aud", "sub", "nonce", "iat", "exp"], "exact six claims no profile authority")
        try check(claims["iss"] as? String == "https://appleid.apple.com" && claims["aud"] as? String == NativeSignedFixtureConfiguration.audience && claims["sub"] as? String == "native.fixture.player", "fixed fixture issuer/audience/subject")
        try check(claims["nonce"] as? String == "0f007385b6f9d4b7eeb2748605afe1a984a0a3bfa3f014d09e2a784ce9e5cd1a", "exact actual challenge nonce TEXT digest")
        let issued = claims["iat"] as! NSNumber; let expires = claims["exp"] as! NSNumber
        try check(CFGetTypeID(issued) != CFBooleanGetTypeID() && issued.int64Value == 1_800_000_000 && expires.int64Value - issued.int64Value == 120, "integer clock and exact two-minute expiry")
        let message = Data((parts[0] + "." + parts[1]).utf8)
        let signature = try decode(parts[2])
        try check(SecKeyVerifySignature(publicKey, .rsaSignatureMessagePKCS1v15SHA256, message as CFData, signature as CFData, nil), "actual Security PKCS1 SHA256 signature verifies")
        try check(!SecKeyVerifySignature(publicKey, .rsaSignatureMessagePKCS1v15SHA256, Data((String(decoding: message, as: UTF8.self) + "x").utf8) as CFData, signature as CFData, nil), "tampered signed claims fail")
        try rejects("expired challenge never signed") { _ = try signer.credential(challenge: challenge, now: now.addingTimeInterval(300)) }
        try check(!String(describing: credential).contains(token) && !String(reflecting: credential).contains(code), "credential has no diagnostic secret")
        print("Signed simulator fixture crypto: \(checks) checks passed; test host only, no provider/runtime claim")
    }
}
#endif
