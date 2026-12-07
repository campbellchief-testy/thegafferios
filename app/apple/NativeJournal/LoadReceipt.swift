import Foundation
import CoreFoundation

public struct CompletedLoadEffect: Codable, Equatable {
    public let creditsConsumed: Int
    public let balanceAfterLoad: Int
    public let unlimited: Bool
}
public struct LoadReceipt: Codable, Equatable {
    public let accountID: Int
    public let careerID: Int
    public let idempotencyKey: String
    public let intentSHA256: String
    public let completed: Bool
    public let effect: CompletedLoadEffect?
    public let completedAt: String?

    public init(data: Data, matching intent: LoadIntent) throws {
        guard data.count <= 4096, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(object.keys) == Set(["schema_version", "family", "account_id", "career_id", "idempotency_key", "intent_sha256", "status", "effect", "completed_at"]),
              Self.integer(object["schema_version"]) == 1, object["family"] as? String == "career-load",
              Self.integer(object["account_id"]) == intent.scope.accountID, Self.integer(object["career_id"]) == intent.careerID,
              object["idempotency_key"] as? String == intent.idempotencyKey, object["intent_sha256"] as? String == intent.digest,
              let status = object["status"] as? String, ["completed", "not_observed"].contains(status) else { throw JournalFailure.receiptRequired }
        accountID = intent.scope.accountID; careerID = intent.careerID
        idempotencyKey = intent.idempotencyKey; intentSHA256 = intent.digest; completed = status == "completed"
        if completed {
            guard let fields = object["effect"] as? [String: Any], Set(fields.keys) == Set(["credits_consumed", "balance_after_load", "unlimited"]),
                  let credits = Self.integer(fields["credits_consumed"]), [0, 1].contains(credits),
                  let balance = Self.integer(fields["balance_after_load"]), let unlimitedNumber = fields["unlimited"] as? NSNumber,
                  CFGetTypeID(unlimitedNumber) == CFBooleanGetTypeID(), unlimitedNumber.boolValue == (credits == 0),
                  let timestamp = object["completed_at"] as? String, Self.validUTC(timestamp) else { throw JournalFailure.receiptRequired }
            effect = CompletedLoadEffect(creditsConsumed: credits, balanceAfterLoad: balance, unlimited: unlimitedNumber.boolValue)
            completedAt = timestamp
        } else {
            guard object["effect"] is NSNull, object["completed_at"] is NSNull else { throw JournalFailure.receiptRequired }
            effect = nil; completedAt = nil
        }
    }
    func validated(matching intent: LoadIntent) throws {
        guard accountID == intent.scope.accountID, careerID == intent.careerID, idempotencyKey == intent.idempotencyKey,
              intentSHA256 == intent.digest else { throw JournalFailure.corrupt }
        if completed {
            guard let effect, let completedAt, Self.validUTC(completedAt), [0, 1].contains(effect.creditsConsumed),
                  effect.unlimited == (effect.creditsConsumed == 0), Self.safeInteger(effect.balanceAfterLoad) else { throw JournalFailure.corrupt }
        } else { guard effect == nil, completedAt == nil else { throw JournalFailure.corrupt }; }
    }
    private static func safeInteger(_ value: Int) -> Bool { value >= -9_007_199_254_740_991 && value <= 9_007_199_254_740_991 }
    private static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
              number.doubleValue >= -9_007_199_254_740_991, number.doubleValue <= 9_007_199_254_740_991,
              number.doubleValue.rounded() == number.doubleValue else { return nil }; return number.intValue
    }
    private static func validUTC(_ value: String) -> Bool {
        guard value.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]{1,9})?(Z|\\+00:00)$", options: .regularExpression) != nil else { return false }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = value.contains(".") ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        guard let date = parser.date(from: value) else { return false }
        let canonical = ISO8601DateFormatter()
        canonical.formatOptions = [.withInternetDateTime]
        return canonical.string(from: date).prefix(19) == value.prefix(19)
    }
}
