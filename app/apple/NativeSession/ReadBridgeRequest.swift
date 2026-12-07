import Foundation
import CoreFoundation

public enum ReadBridgeRequest {
    case status
    case secureUUID
    case read(path: String, accountID: Int, epoch: Int)

    public init(body: Any, binding: String, configuration: SessionConfiguration) throws {
        guard let data = body as? [String: Any], JSONSerialization.isValidJSONObject(data),
              let encoded = try? JSONSerialization.data(withJSONObject: data), encoded.count <= 2048,
              Self.integer(data["version"]) == 1, data["binding"] as? String == binding, !binding.isEmpty,
              let action = data["action"] as? String else { throw SessionFailure.forbiddenRequest }
        let common: Set<String> = ["version", "binding", "action"]
        switch action {
        case "status", "secureUUID":
            guard Set(data.keys) == common else { throw SessionFailure.forbiddenRequest }
            self = action == "status" ? .status : .secureUUID
        case "read":
            guard Set(data.keys) == common.union(["path", "accountID", "epoch"]),
                  let path = data["path"] as? String, let account = Self.integer(data["accountID"]), account > 0,
                  let epoch = Self.integer(data["epoch"]), epoch >= 0 else { throw SessionFailure.forbiddenRequest }
            _ = try configuration.apiURL(path: path, method: "GET")
            self = .read(path: path, accountID: account, epoch: epoch)
        default: throw SessionFailure.forbiddenRequest
        }
    }
    private static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite, number.doubleValue >= 0, number.doubleValue <= 9_007_199_254_740_991,
              number.doubleValue.rounded() == number.doubleValue else { return nil }
        return number.intValue
    }
}
