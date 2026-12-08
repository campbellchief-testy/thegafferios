import Foundation

public enum CareerWeeklyFailure: String, Error {
    case forbidden = "weekly_forbidden",busy = "weekly_busy",contextChanged = "weekly_context_changed"
    case unresolved = "weekly_unresolved",unavailable = "weekly_unavailable",staleConfirmation = "weekly_stale_confirmation",versionChanged = "weekly_version_changed"
}
public enum CareerWeeklyAction: String {
    case status = "careerWeeklyStatus",begin = "beginWeeklyAccounts",check = "checkWeeklyAccountsReceipt"
    case confirm = "confirmWeeklyAccounts",resume = "resumeWeeklyWithoutSubmission"
}
public struct CareerWeeklyBridgeRequest {
    public let action: CareerWeeklyAction
    public let accountID: Int
    public let epoch: Int
    public let careerID: Int
    public let expectedVersion: Int?
    public let confirmationID: String?
    public static func recognizes(_ body:Any) -> Bool {
        guard let o = body as? [String:Any],let name = o["action"] as? String else { return false };return CareerWeeklyAction(rawValue:name) != nil
    }
    public init(body:Any,binding:String) throws {
        guard let o = body as? [String:Any],CareerLoadBridgeRequest.integer(o["version"]) == 1,!binding.isEmpty,o["binding"] as? String == binding,
              let name = o["action"] as? String,let action = CareerWeeklyAction(rawValue:name),
              let account = CareerLoadBridgeRequest.integer(o["accountID"]),account > 0,
              let epoch = CareerLoadBridgeRequest.integer(o["epoch"]),let career = CareerLoadBridgeRequest.integer(o["careerID"]),career > 0 else { throw CareerWeeklyFailure.forbidden }
        var keys: Set<String> = ["version","binding","action","accountID","epoch","careerID"]
        if action == .begin { keys.insert("expected_version") };if action == .confirm { keys.insert("confirmationID") }
        guard Set(o.keys) == keys,JSONSerialization.isValidJSONObject(o),let data = try? JSONSerialization.data(withJSONObject:o),
              data.count <= (action == .begin ? 8192:2048) else { throw CareerWeeklyFailure.forbidden }
        let expected = CareerLoadBridgeRequest.integer(o["expected_version"])
        if action == .begin,expected == nil || expected! < 1 || expected! >= MatchJSON.max { throw CareerWeeklyFailure.forbidden }
        let token = o["confirmationID"] as? String
        if action == .confirm,!CareerLoadBridgeRequest.validConfirmation(token ?? "") { throw CareerWeeklyFailure.forbidden }
        self.action = action;accountID = account;self.epoch = epoch;careerID = career;expectedVersion = expected;confirmationID = token
    }
}
public struct CareerWeeklyBridgeReply {
    public let object: [String:Any]
    init(request:CareerWeeklyBridgeRequest,phase:String,reason:String? = nil,confirmation:String? = nil,result:[String:Any]? = nil) {
        var o: [String:Any] = ["accountID":request.accountID,"epoch":request.epoch,"careerID":request.careerID,"phase":phase,
            "reason":reason as Any? ?? NSNull(),"canCheckReceipt":phase == "unknown","canContinue":confirmation != nil,"canResume":phase == "confirmed"]
        if let confirmation { o["confirmationID"] = confirmation };if let result { o["result"] = result };object = o
    }
}
