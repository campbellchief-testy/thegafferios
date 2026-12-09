import Foundation

/// Value access, exact qualification/draw/date helpers; no match simulation or persistent authority.
internal struct LocalEuropeanCompetitionSupport {
    typealias V = LocalJSONValue
    var state: [String:V]
    var competitionOrder: [String]
    init(_ input: LocalEuropeanCompetitionState) throws {
        guard let state = input.world.state.object else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }
        self.state = state; competitionOrder = input.competitionOrder
    }
    /// Read-only helpers do not need or infer an operation traversal order.
    init(reading world: LocalWorldState) throws {
        guard let state = world.state.object else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }
        self.state = state; competitionOrder = []
    }
    static func object(_ value: V?) throws -> [String:V] {
        if let map = value?.object { return map }; if value?.array == [] { return [:] }
        throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld
    }
    static func list(_ value: V?) throws -> [V] {
        guard let list = value?.array else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return list
    }
    static func integer(_ value: V?, fallback: Int = 0) throws -> Int {
        guard let value = value, value != .null else { return fallback }
        switch value {
        case .integer(let n): guard let n = Int(exactly:n) else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return n
        case .bool(let b): return b ? 1 : 0
        case .number(let n): guard n.isFinite,n >= Double(Int.min),n < -Double(Int.min) else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return Int(n)
        case .string(let s):
            let text = s.trimmingCharacters(in:.whitespacesAndNewlines)
            guard let range = text.range(of:"^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?",options:.regularExpression) else { return 0 }
            let prefix = String(text[range]); if let n = Int(prefix) { return n }
            guard let n = Double(prefix),n.isFinite,n >= Double(Int.min),n < -Double(Int.min) else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return Int(n)
        default: throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld
        }
    }
    static func integers(_ value: V?) throws -> [Int] { try list(value).map { try integer($0) } }
    static func text(_ value: V?) throws -> String { guard let s = value?.string else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return s }
    static func add(_ a: Int, _ b: Int) throws -> Int {
        let (value,overflow) = a.addingReportingOverflow(b)
        guard !overflow else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return value
    }
    static func subtract(_ a: Int, _ b: Int) throws -> Int {
        let (value,overflow) = a.subtractingReportingOverflow(b)
        guard !overflow else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return value
    }
    static func n(_ value: Int) -> V { .integer(Int64(value)) }
    static func array(_ values: [Int]) -> V { .array(values.map(n)) }
    static func at(_ value: V?, _ key: Int) throws -> V {
        if let list = value?.array,list.indices.contains(key) { return list[key] }
        if let v = value?.object?[String(key)] { return v }; throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld
    }
    func competition(_ name: String) throws -> [String:V] {
        guard let value = try Self.object(state["european_competitions"])[name] else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return try Self.object(value)
    }
    mutating func put(_ name: String, _ value: [String:V]) throws {
        var all = try Self.object(state["european_competitions"]); all[name] = .object(value); state["european_competitions"] = .object(all)
    }
    func fixture(_ index: Int) throws -> [String:V] {
        let row = try Self.object(Self.at(state["fixtures"],index))
        guard row["home_goals"] != nil else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return row
    }
    mutating func putFixture(_ index: Int, _ value: [String:V]) throws {
        var fixtures = try Self.list(state["fixtures"]); guard fixtures.indices.contains(index) else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; fixtures[index] = .object(value); state["fixtures"] = .array(fixtures)
    }
    mutating func append(_ value: [String:V]) throws -> Int {
        var fixtures = try Self.list(state["fixtures"]); let index = fixtures.count; fixtures.append(.object(value)); state["fixtures"] = .array(fixtures); return index
    }
    func world() throws -> LocalWorldState { try LocalWorldState(state:.object(state)) }
    func result() throws -> LocalEuropeanCompetitionState { try LocalEuropeanCompetitionState(world:world(),competitionOrder:competitionOrder) }
    func seasonDate(_ monthDay: String) throws -> String {
        let season = try Self.integer(state["calendar"]?["season"],fallback:1)
        guard let month = Int(monthDay.prefix(2)) else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }
        let (year,overflow) = (month < 7 ? 2026 : 2025).addingReportingOverflow(season)
        guard !overflow else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }; return "\(year)-\(monthDay)"
    }
    static let knockout = [["09-02","09-09"],["10-07","10-14"],["11-04","11-11"],["12-02","12-09"],["01-13","01-27"]]
    static let groupDates = ["11-04","11-18","12-02","12-16","01-13","01-27"]
    func roundDates(_ round: Int) throws -> [String] {
        guard (1...Self.knockout.count).contains(round) else { throw LocalEuropeanCompetitionRuntime.Failure.unsupportedRound }
        return try Self.knockout[round-1].map { try seasonDate($0) }
    }
    func reserved(_ name: String) throws -> V {
        let last = name == LocalEuropeanCompetitionRuntime.europeanCup ? 2 : name == LocalEuropeanCompetitionRuntime.cupWinnersCup ? 4 : 5
        var rows: [V] = []
        for round in 1...last { for (leg,date) in try roundDates(round).enumerated() { rows.append(.object(["stage":.string("round-\(round)"),"round":Self.n(round),"leg":Self.n(leg+1),"date":.string(date)])) } }
        if name == LocalEuropeanCompetitionRuntime.europeanCup {
            for date in Self.groupDates { rows.append(.object(["stage":.string("group-phase"),"round":Self.n(3),"leg":.null,"date":.string(try seasonDate(date))])) }
            rows.append(.object(["stage":.string("final"),"round":Self.n(4),"leg":.null,"date":.string(try seasonDate("03-13"))]))
        } else if name == LocalEuropeanCompetitionRuntime.cupWinnersCup { rows.append(.object(["stage":.string("final"),"round":Self.n(5),"leg":.null,"date":.string(try seasonDate("01-27"))])) }
        return .array(rows)
    }
    func orderedDivision(_ name: String) throws -> [Int] {
        guard let division = try Self.list(state["divisions"]).first(where:{$0["name"] == .string(name)}) else { return [] }
        let keys = try Self.integers(division["clubs"]); var scores: [Int:[Int]] = [:]
        for key in keys { let row = try Self.object(Self.at(state["tables"],key)); scores[key] = [try Self.integer(row["points"]),try Self.subtract(Self.integer(row["goals_for"]),Self.integer(row["goals_against"])),try Self.integer(row["goals_for"]),try Self.subtract(0,key)] }
        return keys.sorted { scores[$1]!.lexicographicallyPrecedes(scores[$0]!) }
    }
    func shuffled(_ participants: [Int], stream: String) throws -> [Int] {
        guard let seed = state["base_seed"]?.integer else { throw LocalEuropeanCompetitionRuntime.Failure.malformedWorld }
        var values = participants, rng = SeededRandom.named(baseSeed:seed,stream:"european-draw-"+stream)
        if values.count > 1 { for i in stride(from:values.count-1,through:1,by:-1) { values.swapAt(i,Int(try rng.between(0,Int64(i)))) } }; return values
    }
    static func takeUnique(_ values: [Int?], used: inout Set<Int>) -> [Int] { values.compactMap{$0}.filter{used.insert($0).inserted} }
    static func qualifier(_ preferred: Int?, premier: [Int], used: Set<Int>) -> Int? {
        if let preferred = preferred,!used.contains(preferred) { return preferred }; return premier.first{!used.contains($0)}
    }
    static func groupRow() -> [String:V] { Dictionary(uniqueKeysWithValues:["played","won","drawn","lost","goals_for","goals_against","points"].map{($0,n(0))}) }
    static func groupResult(_ input: [String:V], goals: Int, against: Int) throws -> [String:V] {
        var row = input
        for (key,delta) in [("played",1),("goals_for",goals),("goals_against",against)] { row[key] = n(try add(integer(row[key]),delta)) }
        if goals > against { row["won"] = n(try add(integer(row["won"]),1)); row["points"] = n(try add(integer(row["points"]),3)) }
        else if goals == against { row["drawn"] = n(try add(integer(row["drawn"]),1)); row["points"] = n(try add(integer(row["points"]),1)) }
        else { row["lost"] = n(try add(integer(row["lost"]),1)) }; return row
    }
}
