import Foundation
import CoreFoundation

public struct NativeOfferReviewTarget {
    public let careerID:Int
    public let sourceMatchOperationID:String
    public let weeklyOperationID:String
    public let operationID:String
    public let accountID:Int
    public let epoch:Int
    public init(careerID:Int,sourceMatchOperationID:String,weeklyOperationID:String,operationID:String,accountID:Int,epoch:Int)throws {
        for key in [sourceMatchOperationID,weeklyOperationID,operationID] { _=try NativeLoadTarget(careerID:careerID,idempotencyKey:key,accountID:accountID,epoch:epoch) }
        self.careerID=careerID;self.sourceMatchOperationID=sourceMatchOperationID;self.weeklyOperationID=weeklyOperationID;self.operationID=operationID;self.accountID=accountID;self.epoch=epoch
    }
    func validate(_ data:Data)throws {
        let o=try AppleAuthWire.object(data,maximumBytes:16384)
        guard Set(o.keys)==Set(["operation_id","expected_version","source_match_operation_id","weekly_operation_id","offer_keys"]),
              o["operation_id"] as? String==operationID,o["source_match_operation_id"] as? String==sourceMatchOperationID,o["weekly_operation_id"] as? String==weeklyOperationID,
              let version=o["expected_version"] as? NSNumber,CFGetTypeID(version) != CFBooleanGetTypeID(),
              version.doubleValue>=1,version.doubleValue<=9_007_199_254_740_990,version.doubleValue.rounded()==version.doubleValue,
              let keys=o["offer_keys"] as? [String],(1...10).contains(keys.count),Set(keys).count==keys.count,
              keys.allSatisfy({$0.range(of:"^[A-Za-z0-9._-]{1,50}\\z",options:.regularExpression) != nil}) else { throw SessionFailure.forbiddenRequest }
    }
}
public enum NativeOfferReviewFailure:Error { case beforeDispatch,unknown }
extension SessionConfiguration {
    public func nativeOfferReviewURL(_ target:NativeOfferReviewTarget,receipt:Bool)throws->URL {
        let path="careers/\(target.careerID)/offer-reviews"+(receipt ? "/"+target.operationID:"")
        guard let url=URL(string:path,relativeTo:apiBase)?.absoluteURL,matchesOrigin(url),url.path.hasPrefix(apiBase.path) else { throw SessionFailure.forbiddenRequest };return url
    }
}
