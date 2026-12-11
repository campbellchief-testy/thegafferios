import Foundation

public enum LocalIntervalComputationFailure: Error, Equatable {
    case invalidInput(String), invalidEvidence(String), notCurrent(String), arithmeticOverflow
}
internal enum LocalIntervalEffectSupport {
    typealias V = LocalJSONValue
    typealias Fields = [String:V]
    typealias Failure = LocalIntervalComputationFailure
    static let maximum = 9_007_199_254_740_991
    static func integer(_ value: V?, minimum: Int = -LocalIntervalEffectSupport.maximum, maximum: Int = LocalIntervalEffectSupport.maximum, reason: String = "Invalid accounts integer.") throws -> Int {
        guard let raw = value?.integer, let n = Int(exactly:raw), n >= minimum && n <= maximum else { throw Failure.invalidEvidence(reason) }; return n
    }
    static func decisionInteger(_ value: V?, minimum: Int = -LocalIntervalEffectSupport.maximum, maximum: Int = LocalIntervalEffectSupport.maximum) throws -> Int { try integer(value,minimum:minimum,maximum:maximum,reason:"Invalid saved decision integer.") }
    @discardableResult static func text(_ value: V?, maximum: Int, reason: String = "Invalid accounts text.") throws -> String {
        guard let s = value?.string, !s.isEmpty, s.utf8.count <= maximum else { throw Failure.invalidEvidence(reason) }; return s
    }
    static func coalesce(_ value: V?,_ fallback: V) -> V { guard let value, value != .null else { return fallback }; return value }
    static func add(_ a: Int,_ b: Int) throws -> Int { let(n,o) = a.addingReportingOverflow(b); guard !o else { throw Failure.arithmeticOverflow }; return n }
    static func subtract(_ a: Int,_ b: Int) throws -> Int { let(n,o) = a.subtractingReportingOverflow(b); guard !o else { throw Failure.arithmeticOverflow }; return n }
    static func multiply(_ a: Int,_ b: Int) throws -> Int { let(n,o) = a.multipliedReportingOverflow(by:b); guard !o else { throw Failure.arithmeticOverflow }; return n }
    static func truth(_ value: V?) -> Bool {
        guard let v = value else { return false }; switch v { case .null:return false; case let .bool(b):return b; case let .integer(n):return n != 0; case let .number(n):return n != 0; case let .string(s):return !s.isEmpty && s != "0"; case let .array(a):return !a.isEmpty; case let .object(o):return !o.isEmpty }
    }
    static func assertIntervalWorld(_ world: LocalWorldState) throws {
        let w = world.state
        guard w["calendar"]?.object != nil, w["economy"]?.object != nil, w["living"]?["manager"]?.object != nil else { throw Failure.invalidEvidence("Invalid current accounts world shape.") }
        _ = try integer(w["calendar"]?["tick"],minimum:0); _ = try integer(w["calendar"]?["season"],minimum:1); _ = try integer(w["calendar"]?["contract_tick"],minimum:0)
        _ = try integer(w["human_club_key"],minimum:0); _ = try integer(w["economy"]?["market_tick"],minimum:0); _ = try integer(w["economy"]?["cash_minor_units"])
        _ = try integer(w["economy"]?["transfer_budget_minor_units"],minimum:0); _ = try integer(w["economy"]?["wage_budget_minor_units"],minimum:0)
        _ = try text(w["calendar"]?["stage"],maximum:100); _ = try text(w["living"]?["manager"]?["status"],maximum:100)
    }
    static func sameInterval(_ world: LocalWorldState,_ original: LocalWorldState,includeMarket: Bool) -> Bool {
        for field in ["tick","season","contract_tick","stage"] { if world.state["calendar"]?[field] != original.state["calendar"]?[field] { return false } }
        return world.state["human_club_key"] == original.state["human_club_key"] && (!includeMarket || world.state["economy"]?["market_tick"] == original.state["economy"]?["market_tick"])
    }
    static func weeklyContext(_ world: LocalWorldState,_ original: LocalWorldState) throws {
        try assertIntervalWorld(world); try assertIntervalWorld(original)
        let status=world.state["living"]?["manager"]?["status"]?.string
        guard sameInterval(world,original,includeMarket:true), ["employed","unemployed"].contains(status) else { throw Failure.notCurrent("Accounts for this original match are no longer an unsettled current interval.") }
    }
    static func decisionContext(_ world: LocalWorldState,_ settled: LocalWorldState) throws {
        try assertIntervalWorld(world); try assertIntervalWorld(settled)
        guard sameInterval(world,settled,includeMarket:true), world.state["living"]?["manager"]?["status"] == .string("employed") else { throw Failure.notCurrent("This decision no longer belongs to the settled first-friendly interval.") }
    }
    static func assertDomainAdmission(_ world: LocalWorldState) throws {
        // Read-only safety for the real existing rules; never call ensure here or discard a normalized copy.
        try LocalEconomyCommandSupport.integers(world.state)
        guard let players = world.state["players"]?.array, let clubs = world.state["clubs"]?.array, !clubs.isEmpty,
              let human = world.state["human_club_key"]?.integer, human >= 0 && human < clubs.count,
              clubs.allSatisfy({$0.object != nil}), players.allSatisfy({$0.object != nil}) else { throw Failure.invalidEvidence("Unsupported weekly domain shape.") }
        for (index,club) in clubs.enumerated() {
            guard club["club_key"] == .integer(Int64(index)), club["name"]?.string != nil, club["reputation"]?.string != nil, club["division"]?.string != nil, club["stadium_capacity"]?.integer != nil else { throw Failure.invalidEvidence("Unsupported weekly club shape.") }
        }
        guard world.state["base_seed"]?.integer != nil else { throw Failure.invalidEvidence("Unsupported weekly seed shape.") }
        if let divisions = world.state["divisions"]?.array {
            for division in divisions { guard let members = division["clubs"]?.array, division["name"]?.string != nil, members.allSatisfy({guard let key = $0.integer else{return false};return key >= 0 && key < clubs.count}) else { throw Failure.invalidEvidence("Unsupported weekly division shape.") } }
        }
        var keys: Set<Int64> = []
        for player in players {
            guard let key = player["player_key"]?.integer, key >= 0, keys.insert(key).inserted,
                  let club = player["club_key"]?.integer, club >= 0 && club < clubs.count, player["name"]?.string != nil, player["position"]?.string != nil,
                  let age = player["age"]?.integer, (0...255).contains(age), let ability = player["ability"]?.integer, (0...255).contains(ability) else { throw Failure.invalidEvidence("Unsupported weekly player shape.") }
            if let value = player["contract"], value != .null && value != .array([]) {
                guard let contract = value.object else { throw Failure.invalidEvidence("Unsupported domain contract shape.") }
                for field in ["weekly_wage_minor_units","expires_tick","expires_season","renewal_attempts","renewal_minimum_wage_minor_units","renewal_cooldown_until_tick"] { if let value = contract[field], value != .null, value.integer == nil { throw Failure.invalidEvidence("Unsupported domain contract integer.") } }
            }
            try LocalEconomyCommandSupport.supportedHistory(player["transfer_history"])
        }
        if let living = world.state["living"]?.object {
            for field in ["manager","board","youth","stadium","job_search","narrative"] { if let value = living[field], value != .null, value.object == nil { throw Failure.invalidEvidence("Unsupported living domain shape.") } }
            for field in ["ai_managers","unemployed_managers","vacancies","world_history","manager_news"] { if let value = living[field], value != .null { guard let rows = value.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.invalidEvidence("Unsupported living domain rows.") } } }
            for (section,fields) in [("manager",["reputation","reputation_scores","reputation_markers"]),("board",["chairman_profile","assessment"])] { for field in fields { if let value = living[section]?[field], value != .null, value.object == nil { throw Failure.invalidEvidence("Unsupported living domain fields.") } } }
            for (section,fields) in [("manager",["history","employment_history","transfer_history"]),("board",["expectations"]),("job_search",["approaches"]),("youth",["trialists"])] { for field in fields { if let value = living[section]?[field], value != .null { guard let rows = value.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.invalidEvidence("Unsupported living domain history.") } } } }
            if let sequence = living["manager_sequence"]?.integer, sequence < 0 { throw Failure.invalidEvidence("Unsupported living manager sequence.") }
            if let honours = living["manager"]?["reputation_markers"]?["cup_honours"], honours != .null, honours.array == nil { throw Failure.invalidEvidence("Unsupported living honour markers.") }
            if let expectations = living["narrative"]?["expectations"], expectations != .null { guard let rows = expectations.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.invalidEvidence("Unsupported narrative expectations.") } }
            for trial in living["youth"]?["trialists"]?.array ?? [] {
                if let value = trial["review_pending"], value != .null { guard case .bool = value else { throw Failure.invalidEvidence("Unsupported living review flag.") } }
                for field in ["age","ability","trial_matches_remaining","trial_matches_completed"] { if let value = trial[field], value != .null, value.integer == nil { throw Failure.invalidEvidence("Unsupported living trial integer.") } }
            }
        }
        let economy = world.state["economy"]!
        for field in ["pending_bids","incoming_offers","free_agents","free_agent_negotiations","ledger","transfer_history","budget_allocations"] {
            if let value = economy[field], value != .null { guard let rows = value.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.invalidEvidence("Unsupported weekly economy shape.") } }
        }
        for field in ["budget_review","overdraft_review"] { if let value = economy[field], value != .null, value.object == nil { throw Failure.invalidEvidence("Unsupported weekly review shape.") } }
    }
    static func decisionRows(_ value: V?, reason: String) throws -> [V] {
        guard let rows = value?.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.invalidEvidence(reason) }; return rows
    }
    static func admit(_ decision: LocalPendingClubDecision) throws {
        switch decision {
        case let .renew(key,wage,years,fee):
            guard (0...maximum).contains(key) else { throw Failure.invalidInput("Invalid contract decision player.") }
            guard (1...maximum).contains(wage), (1...5).contains(years), (0...maximum).contains(fee) else { throw Failure.invalidInput("Invalid explicit contract offer terms.") }
        case let .releaseExpired(key): guard (0...maximum).contains(key) else { throw Failure.invalidInput("Invalid contract decision player.") }
        case let .signTrialist(key), let .retainTrialist(key), let .releaseTrialist(key): guard LocalAcademyDecisions.validKey(key) else { throw Failure.invalidInput("Invalid academy review target.") }
        }
    }
}
