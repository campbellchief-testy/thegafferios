import Foundation
import CryptoKit
import Security

// Host-only errors are fixed categories. Never export provider/Keychain error strings.
enum LocalHostFailure: Error, Equatable {
    case invalidConfiguration, identityUnavailable, corruptIdentity, identityOutcomeUnknown
    case staleTransition, cancelled, busy, protectionUnavailable, ruleManifestUnavailable, invalidRequest, untrustedDocument
}
enum LocalHostMode: Equatable, Sendable {
    case official
    #if DEBUG && targetEnvironment(simulator)
    case simulatorDevelopment
    #endif
    static let officialScope = "uk.co.thegafferfootballgame.local-profile.v1"
    static func configured() throws -> LocalHostMode {
        #if DEBUG && targetEnvironment(simulator)
        switch ProcessInfo.processInfo.environment["GAFFER_LOCAL_SIMULATOR_DEVELOPMENT"] {
        case nil,"0":return .official
        case "1":return .simulatorDevelopment
        default:throw LocalHostFailure.invalidConfiguration
        }
        #else
        return .official
        #endif
    }
    var scope:String {
        #if DEBUG && targetEnvironment(simulator)
        if self == .simulatorDevelopment { return "uk.co.thegafferfootballgame.local-profile.simulator-development.v1" }
        #endif
        return Self.officialScope
    }
    var markerService:String {
        #if DEBUG && targetEnvironment(simulator)
        if self == .simulatorDevelopment { return "uk.co.thegaffer.local-identity.simulator-development.v1" }
        #endif
        return "uk.co.thegaffer.local-identity.v1"
    }
    var rootComponents:String {
        #if DEBUG && targetEnvironment(simulator)
        if self == .simulatorDevelopment { return "TheGaffer/LocalGame/SimulatorDevelopment/v1" }
        #endif
        return "TheGaffer/LocalGame/v1"
    }
    var badge:String? {
        #if DEBUG && targetEnvironment(simulator)
        if self == .simulatorDevelopment { return "DEVELOPMENT LOCAL IDENTITY · SIMULATOR STORAGE" }
        #endif
        return nil
    }
    var simulatedUserID:String? {
        #if DEBUG && targetEnvironment(simulator)
        if self == .simulatorDevelopment { return "thegaffer.local.simulator-development.player" }
        #endif
        return nil
    }
    func accountKey(userID:String) throws -> String {
        guard Self.validUser(userID), !scope.isEmpty else { throw LocalHostFailure.corruptIdentity }
        #if DEBUG && targetEnvironment(simulator)
        if self == .simulatorDevelopment, userID != simulatedUserID { throw LocalHostFailure.corruptIdentity }
        #endif
        return SHA256.hash(data:Data((scope+"|"+userID).utf8)).map{String(format:"%02x",$0)}.joined()
    }
    static func validUser(_ value:String) -> Bool {
        !value.isEmpty && value.utf8.count <= 2048 && value.utf8.allSatisfy{$0 >= 0x20 && $0 != 0x7f}
    }
    /// WebKit presentation cache namespace, not an account selector or native protected store.
    func websiteStoreID(draftScope:String) throws -> UUID {
        guard draftScope.utf8.count == 64, draftScope.range(of:"^[a-f0-9]{64}$",options:.regularExpression) != nil else { throw LocalHostFailure.invalidConfiguration }
        var bytes = Array(SHA256.hash(data:Data(("local-webkit-drafts:v1|"+scope+"|"+draftScope).utf8)).prefix(16))
        // Custom hash-derived UUID version8 / RFC variant; no claim of SHA1 UUIDv5.
        bytes[6] = (bytes[6] & 0x0f) | 0x80; bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid:(bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]))
    }
}
struct LocalIdentityTicket: Equatable, Sendable { let id:UUID }
struct LocalNativeIdentityRecord: Equatable, Sendable {
    enum Mode:String, Sendable { case active, signedOut }
    let mode:Mode, userID:String?, transitionID:UUID
    init(mode:Mode,userID:String?,transitionID:UUID) throws {
        guard mode == .active ? userID.map(LocalHostMode.validUser) == true : userID == nil else { throw LocalHostFailure.corruptIdentity }
        self.mode = mode;self.userID = userID;self.transitionID = transitionID
    }
    var json:LocalJSONValue { .object(["schema_version":.integer(1),"mode":.string(mode.rawValue),"user_id":userID.map(LocalJSONValue.string) ?? .null,"transition_id":.string(transitionID.uuidString.lowercased())]) }
    init(data:Data) throws {
        guard let value = try? LocalJSONValue.decode(data,maximumBytes:4096), let d = value.object, Set(d.keys) == ["schema_version","mode","user_id","transition_id"],
              d["schema_version"] == .integer(1), let raw = d["mode"]?.string, let mode = Mode(rawValue:raw), let id = d["transition_id"]?.string,
              let ticket = UUID(uuidString:id), ticket.uuidString.lowercased() == id,
              d["user_id"] == .null || d["user_id"]?.string != nil else { throw LocalHostFailure.corruptIdentity }
        try self.init(mode:mode,userID:d["user_id"]?.string,transitionID:ticket)
    }
}
protocol LocalNativeIdentityStoring {
    func read() throws -> LocalNativeIdentityRecord?
    func write(_ next:LocalNativeIdentityRecord,expected:LocalNativeIdentityRecord?) throws
}
/// From the actual SecItem attempt onward, failed status/readback can never claim known no-write.
/// Prewrite read, validation and encoding stay outside this boundary.
enum LocalIdentityWriteVerification {
    static func perform(next:LocalNativeIdentityRecord,attempt:()->OSStatus,readBack:()throws->LocalNativeIdentityRecord?)throws {
        let status = attempt()
        do {
            guard status == errSecSuccess,try readBack() == next else {throw LocalHostFailure.identityOutcomeUnknown}
        } catch {throw LocalHostFailure.identityOutcomeUnknown}
    }
}
/// Single app-owned serialized worker is the only writer. Device-only current marker, never a game/wallet anchor.
final class LocalKeychainNativeIdentity:LocalNativeIdentityStoring {
    private let service:String
    init(mode:LocalHostMode) { service = mode.markerService }
    private var query:[String:Any] { [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"current-profile",kSecAttrSynchronizable as String:false] }
    func read() throws -> LocalNativeIdentityRecord? {
        var q = query;q[kSecReturnData as String] = true;q[kSecReturnAttributes as String] = true;q[kSecMatchLimit as String] = kSecMatchLimitAll
        var result:CFTypeRef?;let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let rows = result as? [[String:Any]],rows.count == 1,let data = rows[0][kSecValueData as String] as? Data,
              rows[0][kSecAttrAccount as String] as? String == "current-profile",
              rows[0][kSecAttrAccessible as String] as? String == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String else { throw LocalHostFailure.identityUnavailable }
        return try LocalNativeIdentityRecord(data:data)
    }
    func write(_ next:LocalNativeIdentityRecord,expected:LocalNativeIdentityRecord?) throws {
        guard try read() == expected else { throw LocalHostFailure.identityOutcomeUnknown }
        let bytes = try next.json.encoded(maximumBytes:4096)
        try LocalIdentityWriteVerification.perform(next:next,attempt:{
            if expected == nil {
                var q = query;q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly;q[kSecValueData as String] = bytes
                return SecItemAdd(q as CFDictionary,nil)
            }
            return SecItemUpdate(query as CFDictionary,[kSecValueData as String:bytes] as CFDictionary)
        },readBack:{try self.read()})
    }
}
/// Immediate native transition invalidation; UI never waits on the marker worker's IO.
final class LocalIdentityAuthority:@unchecked Sendable {
    private let mutex = NSLock();private var current = LocalIdentityTicket(id:UUID())
    func begin() -> LocalIdentityTicket { mutex.lock();defer{mutex.unlock()};current = LocalIdentityTicket(id:UUID());return current }
    func require(_ ticket:LocalIdentityTicket) throws { mutex.lock();defer{mutex.unlock()};guard current == ticket else { throw LocalHostFailure.staleTransition } }
    func isCurrent(_ ticket:LocalIdentityTicket) -> Bool { mutex.lock();defer{mutex.unlock()};return current == ticket }
}
final class LocalNativeIdentityWorker:@unchecked Sendable {
    let authority:LocalIdentityAuthority
    private let store:LocalNativeIdentityStoring
    private let queue = DispatchQueue(label:"uk.co.thegaffer.local-identity",qos:.userInitiated)
    init(store:LocalNativeIdentityStoring,authority:LocalIdentityAuthority = LocalIdentityAuthority()) { self.store = store;self.authority = authority }
    func read(ticket:LocalIdentityTicket) async throws -> LocalNativeIdentityRecord? {
        try await withCheckedThrowingContinuation { continuation in queue.async {
            do { try self.authority.require(ticket);let value = try self.store.read();try self.authority.require(ticket);continuation.resume(returning:value) }
            catch { continuation.resume(throwing:error) }
        } }
    }
    func write(_ next:LocalNativeIdentityRecord,expected:LocalNativeIdentityRecord?,ticket:LocalIdentityTicket) async throws {
        try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<Void,Error>) in queue.async {
            do {
                guard next.transitionID == ticket.id else { throw LocalHostFailure.staleTransition }
                // Admission is a short check. Once admitted, IO may finish; publication still checks the original ticket.
                try self.authority.require(ticket)
                try self.store.write(next,expected:expected)
                try self.authority.require(ticket);continuation.resume()
            } catch { continuation.resume(throwing:error) }
        } }
    }
}
