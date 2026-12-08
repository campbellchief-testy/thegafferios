import Foundation
import Security

public struct LocalAccountClaim: Equatable {
    public enum Phase: String { case initializing, ready }
    public let accountKey: String, genesisID: String
    public let phase: Phase
    public let revision: Int64
    public let headHash: String?
    public init(accountKey: String, genesisID: String, phase: Phase, revision: Int64, headHash: String?) throws {
        guard LocalStoreCodec.isHash(accountKey), LocalStoreCodec.isID(genesisID), revision >= 0, revision <= LocalStoreCodec.maximumRevision,
              (phase == .initializing && revision == 0 && headHash == nil) || (phase == .ready && revision > 0 && headHash.map(LocalStoreCodec.isHash) == true) else { throw LocalStoreFailure.claimUnavailable }
        self.accountKey = accountKey; self.genesisID = genesisID; self.phase = phase; self.revision = revision; self.headHash = headHash
    }
    var json: LocalJSONValue { .object(["schema_version":.integer(1),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"phase":.string(phase.rawValue),"revision":.integer(revision),"head_hash":headHash.map(LocalJSONValue.string) ?? .null]) }
    init(data: Data) throws {
        let d = try LocalStoreCodec.object(LocalJSONValue.decode(data,maximumBytes:4096),keys:["schema_version","account_key","genesis_id","phase","revision","head_hash"])
        guard d["schema_version"] == .integer(1), let phase = Phase(rawValue:try LocalStoreCodec.string(d,"phase")), d["head_hash"] == .null || d["head_hash"]?.string != nil else { throw LocalStoreFailure.claimUnavailable }
        try self.init(accountKey:LocalStoreCodec.string(d,"account_key"),genesisID:LocalStoreCodec.string(d,"genesis_id"),phase:phase,revision:LocalStoreCodec.integer(d,"revision"),headHash:d["head_hash"]?.string)
    }
}
public protocol LocalAccountClaimStore {
    func load(accountKey: String) throws -> LocalAccountClaim?
    func addInitializing(_ claim: LocalAccountClaim) throws
    /// Called only while holding the account's native fixed-root file lock.
    func replace(expected: LocalAccountClaim, with next: LocalAccountClaim) throws
}

/// Dedicated local account anchor. Never clear-then-save, delete on signout, or sync to iCloud.
public final class LocalKeychainAccountClaims: LocalAccountClaimStore {
    private let service = "uk.co.thegaffer.local-account.v1"
    public init() {}
    private func query(_ key: String) -> [String:Any] { [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:key,kSecAttrSynchronizable as String:false] }
    public func load(accountKey: String) throws -> LocalAccountClaim? {
        guard LocalStoreCodec.isHash(accountKey) else { throw LocalStoreFailure.claimUnavailable }
        var q = query(accountKey); q[kSecReturnData as String] = true; q[kSecReturnAttributes as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?; let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let rows = result as? [[String:Any]], rows.count == 1, rows[0][kSecAttrAccount as String] as? String == accountKey, let data = rows[0][kSecValueData as String] as? Data else { throw LocalStoreFailure.claimUnavailable }
        do { let claim = try LocalAccountClaim(data:data); guard claim.accountKey == accountKey else { throw LocalStoreFailure.claimUnavailable }; return claim } catch { throw LocalStoreFailure.claimUnavailable }
    }
    public func addInitializing(_ claim: LocalAccountClaim) throws {
        guard claim.phase == .initializing else { throw LocalStoreFailure.claimUnavailable }
        var q = query(claim.accountKey); q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly; q[kSecValueData as String] = try claim.json.encoded(maximumBytes:4096)
        guard SecItemAdd(q as CFDictionary,nil) == errSecSuccess else { throw LocalStoreFailure.claimUnavailable }
    }
    public func replace(expected: LocalAccountClaim, with next: LocalAccountClaim) throws {
        guard expected.accountKey == next.accountKey, expected.genesisID == next.genesisID, next.phase == .ready, next.revision > expected.revision, try load(accountKey:expected.accountKey) == expected else { throw LocalStoreFailure.claimUnavailable }
        let attributes = [kSecValueData as String:try next.json.encoded(maximumBytes:4096)]
        guard SecItemUpdate(query(expected.accountKey) as CFDictionary,attributes as CFDictionary) == errSecSuccess,
              try load(accountKey:next.accountKey) == next else { throw LocalStoreFailure.claimUnavailable }
    }
}
