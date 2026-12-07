import Foundation
import Security

public struct SavedSession: Codable {
    public let scope: String
    public let accountID: Int
    public let session: StoredCookie
    public var appleUserID: String? = nil
}
public protocol SessionSecretStore {
    func load(scope: String) throws -> SavedSession?
    func save(_ record: SavedSession) throws
    func clear(scope: String) throws
}

public final class KeychainSessionStore: SessionSecretStore {
    private func query(_ scope: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "uk.co.thegaffer.preview.session:" + scope,
         kSecAttrSynchronizable as String: false]
    }
    public init() {}
    public func load(scope: String) throws -> SavedSession? {
        var request = query(scope)
        request[kSecReturnData as String] = true
        request[kSecReturnAttributes as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let rows = result as? [[String: Any]], rows.count == 1,
              let data = rows[0][kSecValueData as String] as? Data,
              let record = try? JSONDecoder().decode(SavedSession.self, from: data),
              record.scope == scope, record.accountID > 0,
              rows[0][kSecAttrAccount as String] as? String == String(record.accountID) else { throw SessionFailure.secureStorageUnavailable }
        return record
    }
    public func save(_ record: SavedSession) throws {
        guard record.accountID > 0 else { throw SessionFailure.savedSessionInvalid }
        try clear(scope: record.scope)
        var request = query(record.scope)
        request[kSecAttrAccount as String] = String(record.accountID)
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        request[kSecValueData as String] = try JSONEncoder().encode(record)
        guard SecItemAdd(request as CFDictionary, nil) == errSecSuccess else { throw SessionFailure.secureStorageUnavailable }
    }
    public func clear(scope: String) throws {
        let status = SecItemDelete(query(scope) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw SessionFailure.secureStorageUnavailable }
    }
}

public enum NativeSecureRandom {
    public static func operationID() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        let status = bytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, $0.count, $0.baseAddress!) }
        guard status == errSecSuccess else { throw SessionFailure.secureStorageUnavailable }
        bytes[6] = (bytes[6] & 0x0f) | 0x40
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7], bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15])).uuidString.lowercased()
    }
}
