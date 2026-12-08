import Foundation
import CoreFoundation

public struct NativeDecisionTarget {
    public let careerID:Int;public let sourceMatchOperationID:String;public let weeklyOperationID:String
    public let operationID:String;public let accountID:Int;public let epoch:Int
    public init(careerID:Int,sourceMatchOperationID:String,weeklyOperationID:String,operationID:String,accountID:Int,epoch:Int)throws{
        for key in [sourceMatchOperationID,weeklyOperationID,operationID]{_=try NativeLoadTarget(careerID:careerID,idempotencyKey:key,accountID:accountID,epoch:epoch)}
        self.careerID=careerID;self.sourceMatchOperationID=sourceMatchOperationID;self.weeklyOperationID=weeklyOperationID;self.operationID=operationID;self.accountID=accountID;self.epoch=epoch
    }
    func validate(_ data:Data)throws{
        let o=try AppleAuthWire.object(data,maximumBytes:8192)
        guard o["operation_id"] as? String==operationID,o["weekly_operation_id"] as? String==weeklyOperationID,
              let action=o["action"] as? String,["renew","release-expired-player","sign-trialist","retain-trialist","release-trialist"].contains(action) else{throw SessionFailure.forbiddenRequest}
        var keys:Set<String>=["operation_id","weekly_operation_id","expected_version","action"]
        if ["renew","release-expired-player"].contains(action){keys.insert("player_key")}else{keys.insert("trialist_key")}
        if action=="renew"{keys.formUnion(["weekly_wage_minor_units","years","signing_fee_minor_units"])}
        guard Set(o.keys)==keys else{throw SessionFailure.forbiddenRequest}
        func integer(_ key:String,_ minimum:Int=0,_ maximum:Int=9_007_199_254_740_991)throws{
            guard let n=o[key] as? NSNumber,CFGetTypeID(n) != CFBooleanGetTypeID(),n.doubleValue>=Double(minimum),n.doubleValue<=Double(maximum),
                  n.doubleValue.rounded()==n.doubleValue else{throw SessionFailure.forbiddenRequest}
        }
        try integer("expected_version",1,9_007_199_254_740_990)
        if keys.contains("player_key"){try integer("player_key")}else{
            guard let key=o["trialist_key"] as? String,key.range(of:"^[A-Za-z0-9._-]{1,50}\\z",options:.regularExpression) != nil else{throw SessionFailure.forbiddenRequest}
        }
        if action=="renew"{try integer("weekly_wage_minor_units",1);try integer("years",1,5);try integer("signing_fee_minor_units")}
    }
}
public enum NativeDecisionFailure:Error{case beforeDispatch,unknown}
extension SessionConfiguration{
    public func nativeDecisionURL(_ target:NativeDecisionTarget,receipt:Bool)throws->URL{
        let path="careers/\(target.careerID)/matches/\(target.sourceMatchOperationID)/club-decisions"+(receipt ? "/"+target.operationID:"")
        guard let url=URL(string:path,relativeTo:apiBase)?.absoluteURL,matchesOrigin(url),url.path.hasPrefix(apiBase.path)else{throw SessionFailure.forbiddenRequest};return url
    }
}
