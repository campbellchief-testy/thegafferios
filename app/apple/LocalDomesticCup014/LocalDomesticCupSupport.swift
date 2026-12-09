import Foundation

/// Private source-specific array access and exact CupScheduler/ClubRecords helper closure.
/// Malformed adapters throw; these failures are not asserted to be PHP exception parity.
internal struct LocalDomesticCupSupport {
    typealias Value = LocalJSONValue
    var state: [String:Value]
    init(_ world: LocalWorldState) throws {
        guard let state = world.state.object else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
        self.state = state
    }
    static func object(_ value: Value?) throws -> [String:Value] {
        if let object = value?.object { return object }
        if value?.array == [] { return [:] }
        throw LocalDomesticCupRuntime.Failure.malformedWorld
    }
    static func values(_ value: Value?) throws -> [Value] {
        if let array = value?.array { return array }
        if let object = value?.object { return object.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.map { object[$0]! } }
        throw LocalDomesticCupRuntime.Failure.malformedWorld
    }
    static func integers(_ value: Value?) throws -> [Int64] {
        try values(value).map { value in
            guard let n = value.integer else { throw LocalDomesticCupRuntime.Failure.malformedWorld }; return n
        }
    }
    static func at(_ value: Value?, _ key: Int64) throws -> Value {
        if let array = value?.array, key >= 0, key < array.count { return array[Int(key)] }
        if let value = value?.object?[String(key)] { return value }
        throw LocalDomesticCupRuntime.Failure.malformedWorld
    }
    static func set(_ original: Value, key: Int64, value: Value) throws -> Value {
        if var array = original.array, key >= 0, key <= array.count {
            if key == array.count { array.append(value) } else { array[Int(key)] = value }
            return .array(array)
        }
        var object: [String:Value]
        if let array = original.array { object = Dictionary(uniqueKeysWithValues:array.enumerated().map { (String($0.offset),$0.element) }) }
        else { object = try self.object(original) }
        object[String(key)] = value; return .object(object)
    }
    static func unique(_ values: [Int64]) -> [Int64] {
        var seen = Set<Int64>(); return values.filter { seen.insert($0).inserted }
    }
    static func array(_ values: [Int64]) -> Value { .array(values.map { .integer($0) }) }
    static func integer(_ value: Value?, fallback: Int64 = 0) throws -> Int64 {
        guard let value = value, value != .null else { return fallback }
        switch value {
        case .integer(let n): return n
        case .bool(let b): return b ? 1 : 0
        case .number(let n):
            guard n.isFinite, n >= Double(Int64.min), n < Double(Int64.max) else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
            return Int64(n)
        case .string(let s):
            let text = s.trimmingCharacters(in:.whitespacesAndNewlines)
            guard let range = text.range(of:"^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?",options:.regularExpression) else { return 0 }
            let prefix = String(text[range])
            if let n = Int64(prefix) { return n }
            guard let n = Double(prefix),n.isFinite,n >= Double(Int64.min),n < Double(Int64.max) else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
            return Int64(n)
        default: throw LocalDomesticCupRuntime.Failure.malformedWorld
        }
    }
    func cup(_ competition: String) throws -> [String:Value] {
        guard let value = try Self.object(state["cups"])[competition] else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
        return try Self.object(value)
    }
    mutating func putCup(_ competition: String, _ cup: [String:Value]) throws {
        var cups = try Self.object(state["cups"]); cups[competition] = .object(cup); state["cups"] = .object(cups)
    }
    func fixture(_ index: Int64) throws -> [String:Value] {
        let row = try Self.object(Self.at(state["fixtures"],index))
        guard row["home_goals"] != nil else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
        return row
    }
    mutating func putFixture(_ index: Int64, _ value: [String:Value]) throws {
        guard let fixtures = state["fixtures"] else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
        state["fixtures"] = try Self.set(fixtures,key:index,value:.object(value))
    }
    func world() throws -> LocalWorldState { try LocalWorldState(state:.object(state)) }
    mutating func recordCupWinner(_ competition: String, _ key: Int64) throws {
        var records = state["club_records"] ?? .array([])
        if records == .null { records = .array([]) }
        _ = try Self.values(records)
        for club in try Self.values(state["clubs"]) {
            guard let clubKey = club["club_key"]?.integer else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
            var row: [String:Value]
            let existing = try? Self.at(records,clubKey)
            if existing == nil || existing == .null {
                row = [:]
                for name in ["league_wins","fa_cup_wins","league_cup_wins","longest_winning_run","longest_unbeaten_run","longest_winless_run","longest_losing_run","most_goals_scored","most_goals_conceded","current_winning_run","current_unbeaten_run","current_winless_run","current_losing_run"] { row[name] = .integer(0) }
                row["honours"] = .array([]); row["season_history"] = .array([])
            } else { row = try Self.object(existing) }
            if row["season_history"] == nil || row["season_history"] == .null { row["season_history"] = .array([]) }
            records = try Self.set(records,key:clubKey,value:.object(row))
        }
        var record = try Self.object(Self.at(records,key))
        let season = try Self.integer(state["calendar"]?["season"])
        let honour = Value.string("\(season):\(competition)")
        guard var honours = record["honours"]?.array else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
        if !honours.contains(honour) {
            let field = competition == "FA Cup" ? "fa_cup_wins" : "league_cup_wins"
            let count = try Self.integer(record[field]); guard count < Int64.max else { throw LocalDomesticCupRuntime.Failure.malformedWorld }
            record[field] = .integer(count+1); honours.append(honour); record["honours"] = .array(honours)
            records = try Self.set(records,key:key,value:.object(record))
        }
        state["club_records"] = records
    }
}
