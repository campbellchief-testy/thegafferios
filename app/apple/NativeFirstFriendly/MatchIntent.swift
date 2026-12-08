import Foundation
import CoreFoundation

public enum MatchCoreFailure: Error { case invalidInput, invalidReceipt, pending, staleObservation }

// Positional PHP JSON uses ASCII Unicode escapes, including surrogate pairs, and unescaped slashes.
enum MatchJSON {
    static let max = 9_007_199_254_740_991
    static func integer(_ value: Any?, min: Int = 0, max: Int = max) throws -> Int {
        guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
              !["f", "d"].contains(String(cString: n.objCType)),
              n.doubleValue >= Double(min), n.doubleValue <= Double(max),
              n.int64Value >= Int64(min), n.int64Value <= Int64(max) else { throw MatchCoreFailure.invalidInput }
        return n.intValue
    }
    static func object(_ value: Any?) throws -> [String: Any] {
        if let value = value as? [String: Any] { return value }
        if let value = value as? [Any], value.isEmpty { return [:] }
        throw MatchCoreFailure.invalidInput
    }
    static func keys(_ object: [String: Any], _ allowed: [String], exact: Bool = false) throws {
        guard Set(object.keys).isSubset(of: Set(allowed)), !exact || Set(object.keys) == Set(allowed) else { throw MatchCoreFailure.invalidInput }
    }
    static func choice(_ value: Any?, _ allowed: [String]) throws -> String {
        guard let s = value as? String, allowed.contains(s) else { throw MatchCoreFailure.invalidInput }; return s
    }
    static func array(_ value: Any?) throws -> [Any] {
        guard let a = value as? [Any] else { throw MatchCoreFailure.invalidInput }; return a
    }
    static func ascii(_ value: Any) throws -> String {
        if value is NSNull { return "null" }
        if let a = value as? [Any] { return "[" + (try a.map(ascii)).joined(separator: ",") + "]" }
        if let s = value as? String {
            var result = "\""
            for u in s.utf16 {
                switch u {
                case 34: result += "\\\""
                case 92: result += "\\\\"
                case 8: result += "\\b"
                case 9: result += "\\t"
                case 10: result += "\\n"
                case 12: result += "\\f"
                case 13: result += "\\r"
                case 0...31, 128...65535: result += String(format: "\\u%04x", u)
                default: result += String(UnicodeScalar(u)!)
                }
            }
            return result + "\""
        }
        return String(try integer(value, min: -max))
    }
    // Foundation keeps only the last duplicate object key; reject aliases before decoding authority.
    static func parse(_ data: Data) throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw MatchCoreFailure.invalidInput }
        let bytes = Array(data); var offset = 0
        func space() { while offset < bytes.count && [9, 10, 13, 32].contains(bytes[offset]) { offset += 1 } }
        func string() throws -> String {
            let start = offset; offset += 1
            while offset < bytes.count {
                if bytes[offset] == 92 { offset += 2; continue }
                if bytes[offset] == 34 {
                    offset += 1
                    guard let s = try JSONSerialization.jsonObject(with: Data(bytes[start..<offset]), options: [.fragmentsAllowed]) as? String else { throw MatchCoreFailure.invalidInput }
                    return s
                }
                offset += 1
            }
            throw MatchCoreFailure.invalidInput
        }
        func value(_ depth: Int) throws {
            guard depth <= 64 else { throw MatchCoreFailure.invalidInput }; space()
            guard offset < bytes.count else { throw MatchCoreFailure.invalidInput }
            if bytes[offset] == 34 { _ = try string(); return }
            if bytes[offset] == 123 {
                offset += 1; space(); var keys = Set<String>()
                if bytes[offset] == 125 { offset += 1; return }
                while true {
                    space(); let key = try string()
                    guard keys.insert(key).inserted else { throw MatchCoreFailure.invalidInput }
                    space(); offset += 1; try value(depth + 1); space()
                    if bytes[offset] == 125 { offset += 1; return }; offset += 1
                }
            }
            if bytes[offset] == 91 {
                offset += 1; space()
                if bytes[offset] == 93 { offset += 1; return }
                while true { try value(depth + 1); space(); if bytes[offset] == 93 { offset += 1; return }; offset += 1 }
            }
            while offset < bytes.count && ![9, 10, 13, 32, 44, 93, 125].contains(bytes[offset]) { offset += 1 }
        }
        try value(0); return object
    }
    static func preimage(_ family: String, _ values: [Any]) throws -> String { family + "\n" + (try ascii(values)) + "\n" }
}

public struct MatchIntent: Equatable {
    public let scope: JournalScope
    public let careerID: Int
    public let operationID: String
    public let expectedVersion: Int
    public let fixtureIndex: Int
    public let preimage: String
    public let digest: String
    public let submissionJSON: Data
    public let effectiveSelectionJSON: Data
    static let fields = ["positioning", "possession", "passing", "aggression", "defence", "offside", "marking"]
    static let defaults = ["stay-back", "keep-ball", "short-passes", "avoid-injury", "half-pitch", "play-safe", "zonal"]
    static let choices = [["push-forward", "stay-back"], ["keep-ball", "pass-quickly"], ["long-passes", "short-passes"], ["go-in-hard", "avoid-injury"], ["full-pitch", "half-pitch"], ["offside-trap", "play-safe"], ["man-to-man", "zonal"]]
    static let formations = ["4-4-2", "4-4-2-standard", "4-4-2-diamond", "4-4-2-wingers", "4-4-2-cf", "4-4-2-dm", "4-4-2-am", "4-2-3-1", "4-2-3-1-cf", "4-3-2-1", "4-3-2-1-cf", "4-3-3", "3-4-3-standard", "3-4-3-diamond", "3-5-2", "3-5-2-cf", "4-5-1", "5-3-2", "5-4-1"]
    static func overrides(_ value: Any) throws -> [String: String] {
        let o = try MatchJSON.object(value); try MatchJSON.keys(o, fields)
        var result: [String: String] = [:]
        for (i, field) in fields.enumerated() where o[field] != nil { result[field] = try MatchJSON.choice(o[field], choices[i]) }
        return result
    }
    public static func supportedFriendlyRound(_ index:Int)->Int? {
        switch index { case -4:return 1;case -3:return 2;case -2:return 3;case -1:return 4;default:return nil }
    }
    public init(scope: JournalScope, careerID: Int, input: [String: Any]) throws {
        guard JournalScope.validID(careerID), JournalScope.validID(scope.accountID),
              let base = URL(string: scope.applicationBase),
              try JournalScope(applicationBase: base, accountID: scope.accountID, allowDebugLoopbackHTTP: true) == scope else { throw MatchCoreFailure.invalidInput }
        try MatchJSON.keys(input, ["operation_id", "expected_version", "fixture_index", "playback_mode", "formation", "starting", "bench", "tactics", "individual_tactics", "planned_substitutions", "mentality"])
        guard let operation = input["operation_id"] as? String, operation.range(of: "^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\\z", options: .regularExpression) != nil else { throw MatchCoreFailure.invalidInput }
        let version = try MatchJSON.integer(input["expected_version"], min: 1)
        let fixture = try MatchJSON.integer(input["fixture_index"], min: -4)
        let mode = try MatchJSON.choice(input["playback_mode"], ["full", "key-actions", "critical-only", "instant"])
        let formation = try MatchJSON.choice(input["formation"], Self.formations)
        func players(_ value: Any?, _ minimum: Int, _ maximum: Int) throws -> [Int] {
            let a = try MatchJSON.array(value); guard (minimum...maximum).contains(a.count) else { throw MatchCoreFailure.invalidInput }
            let keys = try a.map { try MatchJSON.integer($0) }; guard Set(keys).count == keys.count else { throw MatchCoreFailure.invalidInput }; return keys
        }
        let starting = try players(input["starting"], 11, 11), bench = try players(input["bench"], 0, 5)
        if let mentality = input["mentality"] { _ = try MatchJSON.choice(mentality, ["defensive", "cautious", "balanced", "attacking", "all-out"]) }
        let overrides = try Self.overrides(input["tactics"] ?? [:])
        let values = Self.fields.enumerated().map { overrides[$0.element] ?? Self.defaults[$0.offset] }
        let team = Dictionary(uniqueKeysWithValues: zip(Self.fields, values))
        let personalValue = input["individual_tactics"] ?? [:]
        let personalObject: [String: Any]
        if let a = personalValue as? [Any] { personalObject = Dictionary(uniqueKeysWithValues: a.enumerated().map { (String($0.offset), $0.element) }) }
        else { personalObject = try MatchJSON.object(personalValue) }
        var personal: [Int: [String: String]] = [:]
        for (key, value) in personalObject {
            guard key.range(of: "^(0|[1-9][0-9]*)\\z", options: .regularExpression) != nil, let k = Int(key), k <= MatchJSON.max else { throw MatchCoreFailure.invalidInput }
            personal[k] = try Self.overrides(value)
        }
        let rows: [Any] = personal.keys.sorted().map { key in [key, Self.fields.map { personal[key]![$0] as Any? ?? NSNull() }] as [Any] }
        let planInputs = try MatchJSON.array(input["planned_substitutions"] ?? [])
        guard planInputs.count <= 3 else { throw MatchCoreFailure.invalidInput }
        var plans: [[String: Any]] = [], planRows: [Any] = [], outs = Set<Int>(), ins = Set<Int>()
        for value in planInputs {
            let p = try MatchJSON.object(value); try MatchJSON.keys(p, ["outgoing_player_key", "incoming_player_key", "earliest_minute", "new_formation", "new_slot_index"])
            let out = try MatchJSON.integer(p["outgoing_player_key"]), incoming = try MatchJSON.integer(p["incoming_player_key"]), minute = try MatchJSON.integer(p["earliest_minute"], min: 1, max: 120)
            guard outs.insert(out).inserted, ins.insert(incoming).inserted else { throw MatchCoreFailure.invalidInput }
            var effective: [String: Any] = ["outgoing_player_key": out, "incoming_player_key": incoming, "earliest_minute": minute]
            if let f = p["new_formation"] { effective["new_formation"] = try MatchJSON.choice(f, Self.formations) }
            if let s = p["new_slot_index"] { effective["new_slot_index"] = try MatchJSON.integer(s, max: 10) }
            plans.append(effective); planRows.append([out, incoming, minute, effective["new_formation"] ?? NSNull(), effective["new_slot_index"] ?? NSNull()])
        }
        let canonical: [Any] = ["career-match", 1, scope.accountID, careerID, operation, version, fixture, mode, formation, starting, bench, values, rows, planRows]
        let preimage = try MatchJSON.preimage("career-match:v1", canonical)
        let attack = (values[0] == "push-forward" ? 2 : 0) + (values[1] == "pass-quickly" ? 1 : 0) + (values[4] == "full-pitch" ? 1 : 0)
        let mentality = attack >= 4 ? "all-out" : attack >= 2 ? "attacking" : attack == 0 ? "cautious" : "balanced"
        let personalWire = Dictionary(uniqueKeysWithValues: personal.map { (String($0.key), $0.value) })
        let selection: [String: Any] = ["starting": starting, "bench": bench, "formation": formation, "mentality": mentality, "tactics": team, "individual_tactics": personalWire, "planned_substitutions": plans]
        var body = selection; body["operation_id"] = operation; body["expected_version"] = version; body["fixture_index"] = fixture; body["playback_mode"] = mode
        self.scope = scope; self.careerID = careerID; operationID = operation; expectedVersion = version; fixtureIndex = fixture
        self.preimage = preimage; digest = journalSHA256(Data(preimage.utf8))
        submissionJSON = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys, .withoutEscapingSlashes])
        effectiveSelectionJSON = try JSONSerialization.data(withJSONObject: selection, options: [.sortedKeys, .withoutEscapingSlashes])
    }
}
