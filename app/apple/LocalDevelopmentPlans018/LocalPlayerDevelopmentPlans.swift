import Foundation

/// Exact source plan traversal/retention order, separate from the persisted world schema.
public struct LocalPlayerDevelopmentPlanState: Equatable {
    public let world: LocalWorldState
    public let planOrder: [String]
    public init(world: LocalWorldState, planOrder: [String]) throws {
        let value = world.state["living"]?["development_plans"]
        let keys: Set<String>
        if value == nil || value == .null { keys = [] }
        else if let rows = value?.array {
            let natural = rows.indices.map(String.init)
            guard planOrder == natural else { throw LocalPlayerDevelopmentPlans.Failure.invalidPlanOrder }
            keys = Set(natural)
        }
        else if let rows = value?.object {
            // A raw reordered numeric-contiguous PHP map needs key-type/order information absent here.
            if !rows.isEmpty,Set(rows.keys) == Set((0..<rows.count).map(String.init)) { throw LocalPlayerDevelopmentPlans.Failure.unsupportedPlanShape }
            keys = Set(rows.keys)
        } else { throw LocalPlayerDevelopmentPlans.Failure.malformedWorld }
        guard planOrder.count == Set(planOrder).count,Set(planOrder) == keys else { throw LocalPlayerDevelopmentPlans.Failure.invalidPlanOrder }
        self.world = world; self.planOrder = planOrder
    }
}

/// Source minutes/review tracking only: no ability growth, fixture, fitness, clock or ensure surrogate.
public enum LocalPlayerDevelopmentPlans {
    public enum Failure: Error { case malformedWorld, invalidPlanOrder, unsupportedPlanShape, ineligiblePlayer, invalidGoalOrRole, arithmeticOverflow }
    private typealias V = LocalJSONValue
    private typealias Fields = [String:V]
    private static let initialFeedback = "Plan saved. Your assistant will review progress after four competitive club matches."
    private static func object(_ value: V?) throws -> Fields {
        if let map = value?.object { return map }; if value == nil || value == .null || value == .array([]) { return [:] };throw Failure.malformedWorld
    }
    private static func players(_ world: LocalWorldState) throws -> [V] { guard let rows = world.state["players"]?.array else { throw Failure.malformedWorld };return rows }
    private static func integer(_ value: V?) throws -> Int {
        guard let value = value,value != .null else { return 0 }
        switch value {
        case .integer(let n):guard let n = Int(exactly:n) else { throw Failure.arithmeticOverflow };return n
        case .number(let n):guard n.isFinite,n >= Double(Int.min),n < -Double(Int.min) else { throw Failure.arithmeticOverflow };return Int(n)
        case .bool(let b):return b ? 1 : 0
        case .string(let s):
            let text = s.trimmingCharacters(in:.whitespacesAndNewlines)
            guard let range = text.range(of:"^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?",options:.regularExpression) else { return 0 }
            let prefix = String(text[range]);if let n = Int(prefix) { return n }
            guard let n = Double(prefix),n.isFinite,n >= Double(Int.min),n < -Double(Int.min) else { throw Failure.arithmeticOverflow };return Int(n)
        default:throw Failure.malformedWorld
        }
    }
    private static func add(_ a: Int, _ b: Int) throws -> Int { let(n,o) = a.addingReportingOverflow(b);guard !o else { throw Failure.arithmeticOverflow };return n }
    private static func subtract(_ a: Int, _ b: Int) throws -> Int { let(n,o) = a.subtractingReportingOverflow(b);guard !o else { throw Failure.arithmeticOverflow };return n }
    private static func n(_ value: Int) -> V { .integer(Int64(value)) }
    private static func truth(_ value: V?) -> Bool {
        guard let v = value else { return false }
        switch v { case .null:return false;case .bool(let b):return b;case .integer(let n):return n != 0;case .number(let n):return n != 0;case .string(let s):return !s.isEmpty && s != "0";case .array(let a):return !a.isEmpty;case .object(let o):return !o.isEmpty }
    }
    private static func string(_ value: V?) throws -> String {
        guard let value = value else { return "" }
        switch value {
        case .null:return ""
        case .string(let s):return s
        case .integer(let n):return String(n)
        case .bool(let b):return b ? "1" : ""
        case .number(let n):
            guard n.isFinite else { throw Failure.malformedWorld }
            // PHP scalar interpolation uses precision14, independent of JSON serialize_precision.
            var parts = String(format:"%.14G",locale:Locale(identifier:"en_US_POSIX"),n).split(separator:"E",omittingEmptySubsequences:false).map(String.init)
            if parts.count == 2 { if !parts[0].contains(".") { parts[0] += ".0" };guard let exponent = Int(parts[1]) else { throw Failure.malformedWorld };return parts[0]+"E"+(exponent >= 0 ? "+" : "")+String(exponent) };return parts[0]
        default:throw Failure.malformedWorld
        }
    }
    /// PHP arithmetic preserves a finite float counter; integer overflow is an explicit adapter failure.
    private static func numericAdd(_ value: V?, _ delta: Int) throws -> V {
        guard let value = value else { throw Failure.malformedWorld }
        switch value {
        case .integer(let x):return n(try add(Int(x),delta))
        case .number(let x):let result = x+Double(delta);guard result.isFinite else { throw Failure.arithmeticOverflow };return .number(result)
        case .string(let s):
            let text = s.trimmingCharacters(in:.whitespacesAndNewlines)
            guard text.range(of:"^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?$",options:.regularExpression) != nil else { throw Failure.malformedWorld }
            if let value = Int(text),!text.contains("."),!text.lowercased().contains("e") { return n(try add(value,delta)) }
            guard let number = Double(text),number.isFinite else { throw Failure.malformedWorld };let result = number+Double(delta);guard result.isFinite else { throw Failure.arithmeticOverflow };return .number(result)
        default:throw Failure.malformedWorld
        }
    }
    private static func plans(_ input: LocalPlayerDevelopmentPlanState) throws -> Fields {
        let value = input.world.state["living"]?["development_plans"]
        if let list = value?.array { return Dictionary(uniqueKeysWithValues:list.enumerated().map{(String($0.offset),$0.element)}) };return try object(value)
    }
    private static func employed(_ world: LocalWorldState) -> Bool {
        let status = world.state["living"]?["manager"]?["status"]
        return status == nil || status == .null || status == .string("employed")
    }
    private static func result(_ input: LocalPlayerDevelopmentPlanState, plans: Fields, order: [String]) throws -> LocalPlayerDevelopmentPlanState {
        var world = try object(input.world.state),living = try object(world["living"])
        let value: V
        if order == (0..<order.count).map(String.init) { value = .array(order.map{plans[$0]!}) }
        else { value = .object(plans) }
        living["development_plans"] = value;world["living"] = .object(living)
        return try LocalPlayerDevelopmentPlanState(world:LocalWorldState(state:.object(world)),planOrder:order)
    }
    public static func set(state input: LocalPlayerDevelopmentPlanState, playerKey: Int, role: String, minutesGoal: Int) throws -> LocalPlayerDevelopmentPlanState {
        let human = try integer(input.world.state["human_club_key"])
        let player = try players(input.world).first{try integer($0["player_key"]) == playerKey}
        guard employed(input.world),let player = player,try integer(player["club_key"]) == human,try integer(player["age"]) <= 23 else { throw Failure.ineligiblePlayer }
        guard LocalWorldPlayers.positions.contains(role),(90...6000).contains(minutesGoal),(player["position"] == .string("Goalkeeper")) == (role == "Goalkeeper") else { throw Failure.invalidGoalOrRole }
        let key = "\(human)-\(playerKey)",season = try integer(input.world.state["calendar"]?["season"])
        var values = try plans(input),order = input.planOrder,previous = try object(values[key])
        if previous["season"] != n(season) {
            previous = ["player_key":n(playerKey),"club_key":n(human),"season":n(season),"minutes":n(0),"matches_reviewed":n(0),"baseline_skill":.string(try string(player["skill"])),"feedback":.string(initialFeedback)]
        }
        previous["role"] = .string(role);previous["minutes_goal"] = n(minutesGoal)
        if values[key] == nil { order.append(key) };values[key] = .object(previous)
        if order.count > 100 { let remove = order.count-100;for old in order.prefix(remove) { values.removeValue(forKey:old) };order = Array(order.dropFirst(remove)) }
        return try result(input,plans:values,order:order)
    }
    private enum PlayerKey: Hashable { case integer(Int64), text(String) }
    private static func arrayKey(_ value: V?) throws -> PlayerKey {
        guard let value = value else { throw Failure.malformedWorld }
        switch value {
        case .integer(let n):return .integer(n)
        case .string(let s):if let n = Int64(s),String(n) == s { return .integer(n) };return .text(s)
        case .bool(let b):return .integer(b ? 1 : 0)
        default:throw Failure.malformedWorld
        }
    }
    // array_fill_keys coerces false to text empty, unlike array_column(index_key)'s integer0.
    private static func participantKey(_ value: V?) throws -> PlayerKey? {
        guard let value = value else { return nil } // array_column skips a missing member.
        if value == .null || value == .bool(false) { return .text("") }
        return try arrayKey(value)
    }
    private static func review(_ plan: inout Fields) throws {
        guard try integer(plan["matches_reviewed"]) % 4 == 0 else { return }
        plan["feedback"] = .string("After \(try string(plan["matches_reviewed"])) competitive club matches: \(try string(plan["minutes"])) minutes towards the \(try string(plan["minutes_goal"]))-minute target. Review the next few team selections with this role focus in mind.")
    }
    public static func recordMatch(state input: LocalPlayerDevelopmentPlanState, result raw: LocalJSONValue, fixtureIndex: Int) throws -> LocalPlayerDevelopmentPlanState {
        guard let ratings = raw["ratings"]?.array else { throw Failure.malformedWorld }
        var participants = Set<PlayerKey>();for rating in ratings { if let key = try participantKey(rating["player_key"]) { participants.insert(key) } }
        if input.planOrder.isEmpty { return input }
        let duration = truth(raw["extra_time"]) ? 120 : 90,human = try integer(input.world.state["human_club_key"]),season = try integer(input.world.state["calendar"]?["season"]),roster = try players(input.world)
        let substitutions = raw["substitutions"] == nil || raw["substitutions"] == .null ? [] : raw["substitutions"]!.array
        let cards = raw["cards"] == nil || raw["cards"] == .null ? [] : raw["cards"]!.array
        guard let substitutions = substitutions,let cards = cards else { throw Failure.malformedWorld }
        var values = try plans(input)
        for key in input.planOrder {
            var plan = try object(values[key])
            if try integer(plan["club_key"]) != human || integer(plan["season"]) != season || plan["last_fixture_index"] == n(fixtureIndex) { continue }
            let playerKey = try integer(plan["player_key"])
            guard let player = try roster.first(where:{try integer($0["player_key"]) == playerKey}),try integer(player["club_key"]) == integer(plan["club_key"]) else { continue }
            var entry = 0,exit = duration
            for substitution in substitutions {
                if try integer(substitution["player_key"]) == playerKey { entry = try integer(substitution["minute"]) }
                if substitution["replaced_player_key"] == n(playerKey) { exit = min(exit,try integer(substitution["minute"])) }
            }
            for card in cards {
                if try integer(card["player_key"]) == playerKey && card["outcome"] == .string("red-card") { exit = min(exit,try integer(card["minute"])) }
            }
            let minutes = participants.contains(.integer(Int64(playerKey))) ? max(0,try subtract(min(duration,exit),entry)) : 0
            plan["minutes"] = try numericAdd(plan["minutes"],minutes)
            plan["matches_reviewed"] = try numericAdd(plan["matches_reviewed"],1)
            plan["last_fixture_index"] = n(fixtureIndex);plan["last_match_minutes"] = n(minutes);plan["last_entry_minute"] = n(entry)
            try review(&plan);values[key] = .object(plan)
        }
        return try result(input,plans:values,order:input.planOrder)
    }
    public static func recordSubstitution(state input: LocalPlayerDevelopmentPlanState, fixtureIndex: Int, season: Int, minute: Int, duration: Int, outgoing: Int, incoming: Int) throws -> LocalPlayerDevelopmentPlanState {
        if fixtureIndex < 0 || input.planOrder.isEmpty { return input }
        let human = try integer(input.world.state["human_club_key"])
        var values = try plans(input)
        for key in input.planOrder {
            var plan = try object(values[key])
            if try integer(plan["club_key"]) != human || integer(plan["season"]) != season || plan["last_fixture_index"] != n(fixtureIndex) { continue }
            let playerKey = try integer(plan["player_key"])
            if playerKey != outgoing && playerKey != incoming { continue }
            let minutes = playerKey == incoming ? max(0,try subtract(duration,minute)) : max(0,try subtract(minute,integer(plan["last_entry_minute"])))
            let delta = try subtract(minutes,integer(plan["last_match_minutes"]))
            plan["minutes"] = try numericAdd(plan["minutes"],delta);plan["last_match_minutes"] = n(minutes)
            if playerKey == incoming { plan["last_entry_minute"] = n(minute) }
            try review(&plan);values[key] = .object(plan)
        }
        return try result(input,plans:values,order:input.planOrder)
    }
    public static func view(state input: LocalPlayerDevelopmentPlanState) throws -> LocalJSONValue {
        let human = try integer(input.world.state["human_club_key"]),season = try integer(input.world.state["calendar"]?["season"])
        var owned: [PlayerKey:V] = [:],ownedOrder: [PlayerKey] = []
        for player in try players(input.world) where try integer(player["club_key"]) == human {
            let key = try arrayKey(player["player_key"]);if owned[key] == nil { ownedOrder.append(key) };owned[key] = player
        }
        var candidates: [V] = [],rows: [V] = []
        if employed(input.world) {
            for key in ownedOrder {
                let player = owned[key]!
                if try integer(player["age"]) <= 23 {
                    guard let name = player["name"],let position = player["position"] else { throw Failure.malformedWorld }
                    candidates.append(.object(["player_key":n(try integer(player["player_key"])),"name":name,"position":position]))
                }
            }
            let values = try plans(input)
            for key in input.planOrder {
                let plan = try object(values[key]);guard let rawKey = plan["player_key"],let player = owned[try arrayKey(rawKey)],try integer(plan["club_key"]) == human else { continue }
                guard let name = player["name"],let role = plan["role"],let feedback = plan["feedback"],let currentSkill = player["skill"] else { throw Failure.malformedWorld }
                let adult = try integer(player["age"]) >= 18
                let baseline = plan["baseline_skill"] ?? .null
                rows.append(.object(["player_key":n(try integer(rawKey)),"name":name,"role":role,"season":n(try integer(plan["season"])),"minutes":n(try integer(plan["minutes"])),"minutes_goal":n(try integer(plan["minutes_goal"])),"completed":.bool(try integer(plan["season"]) < season),"target_met":.bool(try integer(plan["minutes"]) >= integer(plan["minutes_goal"])),"feedback":feedback,"baseline_skill":adult ? baseline : .null,"current_skill":adult ? currentSkill : .null]))
            }
        }
        return .object(["candidates":.array(candidates),"plans":.array(rows),"role_options":.array(LocalWorldPlayers.positions.map(V.string))])
    }
}
