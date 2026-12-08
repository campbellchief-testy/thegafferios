import Foundation
import CoreFoundation

public struct NativeWeeklyTarget {
    public let careerID: Int
    public let sourceMatchOperationID: String
    public let operationID: String
    public let accountID: Int
    public let epoch: Int
    public init(careerID:Int,sourceMatchOperationID:String,operationID:String,accountID:Int,epoch:Int) throws {
        _ = try NativeLoadTarget(careerID:careerID,idempotencyKey:operationID,accountID:accountID,epoch:epoch)
        _ = try NativeLoadTarget(careerID:careerID,idempotencyKey:sourceMatchOperationID,accountID:accountID,epoch:epoch)
        self.careerID = careerID;self.sourceMatchOperationID = sourceMatchOperationID;self.operationID = operationID;self.accountID = accountID;self.epoch = epoch
    }
    func validate(_ data:Data) throws {
        let o = try AppleAuthWire.object(data,maximumBytes:8192)
        guard Set(o.keys) == ["operation_id","expected_version"],o["operation_id"] as? String == operationID,
              let n = o["expected_version"] as? NSNumber,CFGetTypeID(n) != CFBooleanGetTypeID(),
              n.doubleValue >= 1,n.doubleValue < 9_007_199_254_740_991,n.doubleValue.rounded() == n.doubleValue else { throw SessionFailure.forbiddenRequest }
    }
}
public enum NativeWeeklyFailure: Error { case beforeDispatch, unknown }
extension SessionConfiguration {
    public func nativeWeeklyURL(_ target:NativeWeeklyTarget,receipt:Bool) throws -> URL {
        let path = "careers/\(target.careerID)/matches/\(target.sourceMatchOperationID)/weekly-accounts" + (receipt ? "/" + target.operationID:"")
        guard let url = URL(string:path,relativeTo:apiBase)?.absoluteURL,matchesOrigin(url),url.path.hasPrefix(apiBase.path) else { throw SessionFailure.forbiddenRequest };return url
    }
}
