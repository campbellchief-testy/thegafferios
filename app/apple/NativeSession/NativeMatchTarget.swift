import Foundation
import CoreFoundation

// Native-only first-friendly capability. Never accepted by the generic WebKit request policy.
public struct NativeMatchTarget {
    public let careerID: Int
    public let operationID: String
    public let accountID: Int
    public let epoch: Int
    public init(careerID: Int, operationID: String, accountID: Int, epoch: Int) throws {
        _ = try NativeLoadTarget(careerID: careerID, idempotencyKey: operationID, accountID: accountID, epoch: epoch)
        self.careerID = careerID; self.operationID = operationID; self.accountID = accountID; self.epoch = epoch
    }
    func validateSubmission(_ body: Data) throws {
        let value = try AppleAuthWire.object(body,maximumBytes:16 * 1024)
        guard Set(value.keys) == Set(["operation_id","expected_version","fixture_index","playback_mode","formation","starting","bench","tactics","individual_tactics","planned_substitutions","mentality"]),
              value["operation_id"] as? String == operationID,
              let fixture = value["fixture_index"] as? NSNumber, CFGetTypeID(fixture) != CFBooleanGetTypeID(), [-4.0,-3.0,-2.0,-1.0].contains(fixture.doubleValue),
              let version = value["expected_version"] as? NSNumber, CFGetTypeID(version) != CFBooleanGetTypeID(),
              version.doubleValue >= 1, version.doubleValue <= 9_007_199_254_740_991, version.doubleValue.rounded() == version.doubleValue else { throw SessionFailure.forbiddenRequest }
    }
}
public enum NativeMatchFailure: Error { case beforeDispatch, unknown }
public enum NativeMatchRead { case receipt, summary }
extension SessionConfiguration {
    public func nativeMatchURL(_ target: NativeMatchTarget, read: NativeMatchRead? = nil) throws -> URL {
        let suffix: String
        switch read {
        case .none: suffix = ""
        case .receipt?: suffix = "/" + target.operationID
        case .summary?: suffix = "/" + target.operationID + "/summary"
        }
        guard let url = URL(string: "careers/\(target.careerID)/matches" + suffix, relativeTo: apiBase)?.absoluteURL,
              matchesOrigin(url), url.path.hasPrefix(apiBase.path) else { throw SessionFailure.forbiddenRequest }
        return url
    }
}
