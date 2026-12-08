import Foundation

public enum LocalCareerContinuation: String { case office, matchPresentation, weeklyDue, weeklyPresentation, requiredChoices }
public struct LocalCareerRecord: Equatable {
    public let careerID: String, name: String
    public let world: LocalWorldState
    public let selection: LocalJSONValue?, report: LocalJSONValue?, compact: LocalJSONValue?, weekly: LocalJSONValue?
    public let continuation: LocalCareerContinuation
    public static let worldLimit = 16*1024*1024, reportLimit = 8*1024*1024, compactLimit = 4*1024*1024, detailLimit = 64*1024
    public init(careerID: String, name: String, world: LocalWorldState, selection: LocalJSONValue? = nil, report: LocalJSONValue? = nil, compact: LocalJSONValue? = nil, weekly: LocalJSONValue? = nil, continuation: LocalCareerContinuation = .office) throws {
        guard LocalStoreCodec.isID(careerID), !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, name.utf8.count <= 128 else { throw LocalStoreFailure.invalidInput }
        for (value,cap) in [(world.state,Self.worldLimit),(selection,Self.detailLimit),(report,Self.reportLimit),(compact,Self.compactLimit),(weekly,Self.detailLimit)] {
            if let value = value { guard value.object != nil else { throw LocalStoreFailure.invalidInput }; _ = try LocalStoreCodec.bytes(value,maximumBytes:cap) }
        }
        self.careerID = careerID; self.name = name; self.world = world; self.selection = selection; self.report = report; self.compact = compact; self.weekly = weekly; self.continuation = continuation
    }
    var json: LocalJSONValue { .object(["schema_version":.integer(1),"career_id":.string(careerID),"name":.string(name),"world":world.state,"selection":selection ?? .null,"report":report ?? .null,"compact":compact ?? .null,"weekly":weekly ?? .null,"continuation":.string(continuation.rawValue)]) }
    init(json: LocalJSONValue) throws {
        let d = try LocalStoreCodec.object(json,keys:["schema_version","career_id","name","world","selection","report","compact","weekly","continuation"])
        guard d["schema_version"] == .integer(1), let continuation = LocalCareerContinuation(rawValue:try LocalStoreCodec.string(d,"continuation")) else { throw LocalStoreFailure.corrupt }
        func optional(_ key: String) -> LocalJSONValue? { d[key] == .null ? nil : d[key] }
        try self.init(careerID:LocalStoreCodec.string(d,"career_id"),name:LocalStoreCodec.string(d,"name"),world:LocalWorldState(state:d["world"]!),selection:optional("selection"),report:optional("report"),compact:optional("compact"),weekly:optional("weekly"),continuation:continuation)
    }
}

// Strict private persistence codec. Integers never pass through Foundation number coercion.
enum LocalStoreCodec {
    static let maximumRevision: Int64 = 9_007_199_254_740_991
    static func isHash(_ value: String) -> Bool { value.utf8.count == 64 && value.range(of:"^[a-f0-9]{64}$",options:.regularExpression) != nil }
    static func isID(_ value: String) -> Bool { value.utf8.count == 36 && UUID(uuidString:value)?.uuidString.lowercased() == value }
    static func object(_ value: LocalJSONValue, keys: Set<String>) throws -> [String:LocalJSONValue] { guard let d = value.object, Set(d.keys) == keys else { throw LocalStoreFailure.corrupt }; return d }
    static func string(_ d: [String:LocalJSONValue], _ key: String) throws -> String { guard let v = d[key]?.string else { throw LocalStoreFailure.corrupt }; return v }
    static func integer(_ d: [String:LocalJSONValue], _ key: String, minimum: Int64 = 0) throws -> Int64 { guard let v = d[key]?.integer, v >= minimum, v <= maximumRevision else { throw LocalStoreFailure.corrupt }; return v }
    static func bytes(_ value: LocalJSONValue, maximumBytes: Int) throws -> Data {
        do { return try value.encoded(maximumBytes:maximumBytes) } catch LocalJSONValue.Failure.oversized { throw LocalStoreFailure.unsupportedSize }
    }
    static func wrap(_ value: LocalJSONValue, maximumBytes: Int = LocalGameStore.headLimit) throws -> Data {
        let payload = try bytes(value,maximumBytes:maximumBytes)
        return try bytes(.object(["schema_version":.integer(1),"payload":value,"sha256":.string(GameDataBundle.hash(payload))]),maximumBytes:maximumBytes)
    }
    static func unwrap(_ data: Data, maximumBytes: Int) throws -> LocalJSONValue {
        let d = try object(LocalJSONValue.decode(data,maximumBytes:maximumBytes),keys:["schema_version","payload","sha256"])
        guard d["schema_version"] == .integer(1), let hash = d["sha256"]?.string, isHash(hash), try GameDataBundle.hash(bytes(d["payload"]!,maximumBytes:maximumBytes)) == hash else { throw LocalStoreFailure.corrupt }; return d["payload"]!
    }
}
