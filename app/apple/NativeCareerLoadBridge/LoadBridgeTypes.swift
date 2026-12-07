import Foundation
import CoreFoundation
import Security

public enum CareerLoadBridgeFailure: String, Error {
    case forbidden = "load_forbidden", busy = "load_busy", contextChanged = "load_context_changed"
    case unresolved = "load_unresolved", unavailable = "load_unavailable", ownership = "load_ownership_unverified", staleConfirmation = "load_stale_confirmation", freeReadUnavailable = "load_free_read_unavailable"
}
public enum CareerLoadAction: String { case status = "careerLoadStatus", begin = "beginCareerLoad", check = "checkCareerLoadReceipt", confirm = "confirmCareerLoad", resume = "resumeCareerWithoutCharge" }
public struct CareerLoadBridgeRequest {
    public let action: CareerLoadAction
    public let accountID: Int
    public let epoch: Int
    public let careerID: Int?
    public let confirmationID: String?
    public init(body: Any, binding: String) throws {
        guard let data = body as? [String: Any],
              Self.integer(data["version"]) == 1, !binding.isEmpty, data["binding"] as? String == binding,
              let name = data["action"] as? String, let action = CareerLoadAction(rawValue: name),
              let account = Self.integer(data["accountID"]), account > 0,
              let epoch = Self.integer(data["epoch"]), epoch >= 0 else { throw CareerLoadBridgeFailure.forbidden }
        var keys: Set<String> = ["action", "version", "binding", "accountID", "epoch"]
        if action != .status { keys.insert("careerID") }
        if action == .confirm { keys.insert("confirmationID") }
        guard Set(data.keys) == keys else { throw CareerLoadBridgeFailure.forbidden }
        let career = Self.integer(data["careerID"])
        if action != .status, career == nil || career! <= 0 { throw CareerLoadBridgeFailure.forbidden }
        let confirmation = data["confirmationID"] as? String
        if action == .confirm, !Self.validConfirmation(confirmation ?? "") { throw CareerLoadBridgeFailure.forbidden }
        guard JSONSerialization.isValidJSONObject(data), let encoded = try? JSONSerialization.data(withJSONObject: data), encoded.count <= 2048 else { throw CareerLoadBridgeFailure.forbidden }
        self.action = action; accountID = account; self.epoch = epoch; careerID = career; confirmationID = confirmation
    }
    public static func recognizes(_ body: Any) -> Bool {
        guard let data = body as? [String: Any], let action = data["action"] as? String else { return false }
        return CareerLoadAction(rawValue: action) != nil
    }
    static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
              number.doubleValue >= 0, number.doubleValue <= 9_007_199_254_740_991,
              number.doubleValue.rounded() == number.doubleValue else { return nil }; return number.intValue
    }
    static func validConfirmation(_ value: String) -> Bool {
        value.utf8.count == 43 && value.range(of: "^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$", options: .regularExpression) != nil
    }
}

// UI/navigation invalidation is synchronous; final dispatch/ack checks need no actor hop.
public final class NativeLoadFence {
    private let lock = NSLock()
    private var valid: Bool
    public init(valid: Bool = true) { self.valid = valid }
    public func invalidate() { lock.lock(); valid = false; lock.unlock() }
    public func requireValid() throws { lock.lock(); defer { lock.unlock() }; guard valid else { throw CareerLoadBridgeFailure.contextChanged } }
}
public struct NativeLoadAccess {
    public let accountID: Int
    public let epoch: Int
    public let viewID: String
    private let fences: [NativeLoadFence]
    public init(accountID: Int, epoch: Int, viewID: String, fences: [NativeLoadFence]) throws {
        guard JournalScope.validID(accountID), epoch >= 0, epoch <= 9_007_199_254_740_991,
              !viewID.isEmpty, viewID.utf8.count <= 128, !fences.isEmpty else { throw CareerLoadBridgeFailure.forbidden }
        self.accountID = accountID; self.epoch = epoch; self.viewID = viewID; self.fences = fences
    }
    public func requireValid() throws { for fence in fences { try fence.requireValid() } }
}
final class NativeLoadDispatchAuthority {
    private let lock = NSLock()
    private var access: NativeLoadAccess?
    func install(_ access: NativeLoadAccess?) { lock.lock(); self.access = access; lock.unlock() }
    func validate() throws {
        lock.lock(); let current = access; lock.unlock()
        guard let current else { throw CareerLoadBridgeFailure.contextChanged }
        try current.requireValid()
    }
}
public struct CareerLoadBridgeReply: Encodable {
    public struct Career: Encodable { public let id: Int; public let version: Int }
    public let accountID: Int
    public let epoch: Int
    public let careerID: Int?
    public let phase: String
    public let reason: String?
    public let canCheckReceipt: Bool
    public let canContinue: Bool
    public let canResume: Bool
    public let confirmationID: String?
    public let career: Career?
    enum CodingKeys: String, CodingKey { case accountID, epoch, careerID, phase, reason, canCheckReceipt, canContinue, canResume, confirmationID, career }
    public func encode(to encoder: Encoder) throws {
        var data = encoder.container(keyedBy: CodingKeys.self)
        try data.encode(accountID, forKey: .accountID); try data.encode(epoch, forKey: .epoch)
        if let careerID { try data.encode(careerID, forKey: .careerID) } else { try data.encodeNil(forKey: .careerID) }
        try data.encode(phase, forKey: .phase)
        if let reason { try data.encode(reason, forKey: .reason) } else { try data.encodeNil(forKey: .reason) }
        try data.encode(canCheckReceipt, forKey: .canCheckReceipt); try data.encode(canContinue, forKey: .canContinue); try data.encode(canResume, forKey: .canResume)
        try data.encodeIfPresent(confirmationID, forKey: .confirmationID); try data.encodeIfPresent(career, forKey: .career)
    }
}
