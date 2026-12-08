import Foundation

public enum CareerDecisionFailure:String,Error{
    case forbidden="decision_forbidden",busy="decision_busy",contextChanged="decision_context_changed",unresolved="decision_unresolved"
    case unavailable="decision_unavailable",staleConfirmation="decision_stale_confirmation",versionChanged="decision_version_changed",targetChanged="decision_target_changed"
}
public enum CareerDecisionAction:String{
    case status="careerDecisionStatus",begin="beginClubDecision",check="checkClubDecisionReceipt",confirm="confirmClubDecision",resume="resumeDecisionWithoutSubmission"
}
public struct CareerDecisionBridgeRequest{
    public let action:CareerDecisionAction;public let accountID:Int;public let epoch:Int;public let careerID:Int
    public let expectedVersion:Int?;public let confirmationID:String?
    private let command:[String:Any]
    public static func recognizes(_ body:Any)->Bool{guard let o=body as? [String:Any],let a=o["action"] as? String else{return false};return CareerDecisionAction(rawValue:a) != nil}
    public init(body:Any,binding:String)throws{
        guard let o=body as? [String:Any],CareerLoadBridgeRequest.integer(o["version"])==1,!binding.isEmpty,o["binding"] as? String==binding,
              let name=o["action"] as? String,let action=CareerDecisionAction(rawValue:name),
              let account=CareerLoadBridgeRequest.integer(o["accountID"]),account>0,let epoch=CareerLoadBridgeRequest.integer(o["epoch"]),
              let career=CareerLoadBridgeRequest.integer(o["careerID"]),career>0 else{throw CareerDecisionFailure.forbidden}
        var keys:Set<String>=["version","binding","action","accountID","epoch","careerID"];var selected:[String:Any]=[:]
        if action == .begin{
            guard let name=o["decisionAction"] as? String,let decision=ClubDecisionAction(rawValue:name)else{throw CareerDecisionFailure.forbidden}
            keys.formUnion(["decisionAction","expected_version"]);selected["action"]=decision.rawValue
            var numeric=["expected_version"]
            if decision.contractAction{keys.insert("player_key");numeric.append("player_key")}else{keys.insert("trialist_key");selected["trialist_key"]=o["trialist_key"]}
            if decision == .renew{keys.formUnion(["weekly_wage_minor_units","years","signing_fee_minor_units"]);numeric += ["weekly_wage_minor_units","years","signing_fee_minor_units"]}
            for key in numeric{guard let n=CareerLoadBridgeRequest.integer(o[key])else{throw CareerDecisionFailure.forbidden};selected[key]=n}
            var probe=selected;probe["operation_id"]="00000000-0000-0000-0000-000000000000";probe["weekly_operation_id"]=probe["operation_id"]
            let scope=try JournalScope(applicationBase:URL(string:"https://validation.invalid/")!,accountID:account)
            _=try DecisionIntent(scope:scope,careerID:career,sourceMatchOperationID:probe["operation_id"] as! String,input:probe)
        }
        if action == .confirm{keys.insert("confirmationID")}
        guard Set(o.keys)==keys,JSONSerialization.isValidJSONObject(o),let data=try? JSONSerialization.data(withJSONObject:o),data.count <= (action == .begin ? 8192:2048)else{throw CareerDecisionFailure.forbidden}
        let token=o["confirmationID"] as? String
        if action == .confirm,!CareerLoadBridgeRequest.validConfirmation(token ?? ""){throw CareerDecisionFailure.forbidden}
        self.action=action;accountID=account;self.epoch=epoch;careerID=career;expectedVersion=selected["expected_version"] as? Int;confirmationID=token;command=selected
    }
    func intent(scope:JournalScope,source:NativeWeeklySource,operationID:String)throws->DecisionIntent{
        guard action == .begin,scope.accountID==accountID,source.intent.scope==scope,source.intent.careerID==careerID,source.phase == .acknowledged else{throw CareerDecisionFailure.forbidden}
        var body=command;body["operation_id"]=operationID;body["weekly_operation_id"]=source.intent.operationID
        return try DecisionIntent(scope:scope,careerID:careerID,sourceMatchOperationID:source.intent.sourceMatchOperationID,input:body)
    }
}
public struct CareerDecisionBridgeReply{
    public let object:[String:Any]
    init(request:CareerDecisionBridgeRequest,phase:String,reason:String?=nil,confirmation:String?=nil,result:[String:Any]?=nil){
        var o:[String:Any]=["accountID":request.accountID,"epoch":request.epoch,"careerID":request.careerID,"phase":phase,"reason":reason as Any? ?? NSNull(),
            "canCheckReceipt":phase=="unknown","canContinue":confirmation != nil,"canResume":phase=="confirmed"]
        if let confirmation{o["confirmationID"]=confirmation};if let result{o["result"]=result};object=o
    }
}
