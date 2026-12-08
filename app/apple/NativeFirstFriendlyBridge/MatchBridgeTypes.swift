import Foundation
import CoreFoundation

public enum CareerMatchFailure: String, Error {
    case forbidden = "match_forbidden", busy = "match_busy", contextChanged = "match_context_changed"
    case unresolved = "match_unresolved", unavailable = "match_unavailable", staleConfirmation = "match_stale_confirmation"
    case invalidReport = "match_invalid_report", versionChanged = "match_version_changed"
}
public enum CareerMatchAction: String {
    case status = "careerMatchStatus", begin = "beginFirstFriendly", check = "checkMatchReceipt"
    case confirm = "confirmMatchReceipt", resume = "resumeMatchWithoutSubmission"
    case beginNext = "beginNextFriendly"
    case beginThird = "beginThirdFriendly"
    case beginFourth = "beginFourthFriendly"
    var begins:Bool { self == .begin || self == .beginNext || self == .beginThird || self == .beginFourth }
    var fixtureIndex:Int { switch self { case .beginFourth:return -1;case .beginThird:return -2;case .beginNext:return -3;default:return -4 } }
}
public struct CareerMatchBridgeRequest {
    public let action: CareerMatchAction
    public let accountID: Int
    public let epoch: Int
    public let careerID: Int
    public let confirmationID: String?
    private let selection: [String: Any]
    var expectedVersion: Int? { selection["expected_version"] as? Int }
    public static func recognizes(_ body: Any) -> Bool {
        guard let data = body as? [String: Any], let name = data["action"] as? String else { return false }
        return CareerMatchAction(rawValue: name) != nil
    }
    public init(body: Any, binding: String) throws {
        guard let data = body as? [String: Any], CareerLoadBridgeRequest.integer(data["version"]) == 1,
              !binding.isEmpty, data["binding"] as? String == binding,
              let name = data["action"] as? String, let action = CareerMatchAction(rawValue: name),
              let account = CareerLoadBridgeRequest.integer(data["accountID"]), account > 0,
              let epoch = CareerLoadBridgeRequest.integer(data["epoch"]),
              let career = CareerLoadBridgeRequest.integer(data["careerID"]), career > 0 else { throw CareerMatchFailure.forbidden }
        var required: Set<String> = ["version","binding","action","accountID","epoch","careerID"]
        var optional: Set<String> = []
        if action.begins {
            required.formUnion(["expected_version","starting","bench","formation","tactics","individual_tactics","playback_mode"])
            optional = ["mentality","planned_substitutions"]
        }
        if action == .confirm { required.insert("confirmationID") }
        guard required.isSubset(of: Set(data.keys)), Set(data.keys).isSubset(of: required.union(optional)),
              JSONSerialization.isValidJSONObject(data),
              let encoded = try? JSONSerialization.data(withJSONObject: data), encoded.count <= (action.begins ? 16384 : 2048) else { throw CareerMatchFailure.forbidden }
        let confirmation = data["confirmationID"] as? String
        if action == .confirm, !CareerLoadBridgeRequest.validConfirmation(confirmation ?? "") { throw CareerMatchFailure.forbidden }
        self.action = action; accountID = account; self.epoch = epoch; careerID = career; confirmationID = confirmation
        var selected = data.filter { !["version","binding","action","accountID","epoch","careerID","confirmationID"].contains($0.key) }
        if action.begins {
            selected = try Self.normalize(selected) as! [String: Any]
            // The native DTO is stricter than the server canonicalizer's legacy array compatibility.
            guard selected["tactics"] is [String:Any],
                  let personal = selected["individual_tactics"] as? [String:Any],
                  personal.values.allSatisfy({$0 is [String:Any]}),
                  let starting = selected["starting"] as? [Int], let bench = selected["bench"] as? [Int],
                  Set(starting).isDisjoint(with:Set(bench)) else { throw CareerMatchFailure.forbidden }
            // Validate the real canonicalizer before any operation UUID is minted or journal written.
            var probe = selected; probe["operation_id"] = "00000000-0000-0000-0000-000000000000"; probe["fixture_index"] = action.fixtureIndex
            let scope = try JournalScope(applicationBase: URL(string:"https://validation.invalid/")!, accountID: account)
            _ = try MatchIntent(scope: scope, careerID: career, input: probe)
        }
        selection = selected
    }
    public func intent(scope: JournalScope, operationID: String) throws -> MatchIntent {
        guard action.begins, scope.accountID == accountID else { throw CareerMatchFailure.forbidden }
        var input = selection; input["operation_id"] = operationID; input["fixture_index"] = action.fixtureIndex
        return try MatchIntent(scope: scope, careerID: careerID, input: input)
    }
    private static func normalize(_ value: Any) throws -> Any {
        if let object = value as? [String:Any] { return try object.mapValues(normalize) }
        if let array = value as? [Any] { return try array.map(normalize) }
        if let number = value as? NSNumber {
            guard CFGetTypeID(number) != CFBooleanGetTypeID(), let integer = CareerLoadBridgeRequest.integer(number) else { throw CareerMatchFailure.forbidden }
            return integer
        }
        if value is String { return value }
        throw CareerMatchFailure.forbidden
    }
}

public struct CareerMatchBridgeReply {
    public let object: [String: Any]
    init(request: CareerMatchBridgeRequest, phase: String, reason: String? = nil, confirmation: String? = nil, result: [String:Any]? = nil) {
        let unknown = phase == "unknown"
        var reply: [String:Any] = ["accountID":request.accountID,"epoch":request.epoch,"careerID":request.careerID,"phase":phase,
            "reason":reason as Any? ?? NSNull(),"canCheckReceipt":unknown,"canContinue":confirmation != nil,"canResume":phase == "confirmed"]
        if let confirmation { reply["confirmationID"] = confirmation }
        if let result { reply["result"] = result }
        object = reply
    }
}
