import Foundation

/// Explicit owned expired-senior decisions. Every successful return is a new value to commit.
public enum LocalContractDecisions {
    public enum Failure: Error, Equatable { case invalidWorld, invalidTerms, noPendingTarget, talksEnded, insufficientFunds }
    private static let maximum = 9_007_199_254_740_991
    private static func target(_ world: LocalWorldState, _ key: Int) throws -> LocalEconomyObject {
        guard key >= 0 && key <= maximum else { throw Failure.invalidTerms }
        guard let human = world.state["human_club_key"]?.integer, let players = world.state["players"]?.array,
              let tick = world.state["calendar"]?["contract_tick"]?.integer, tick >= 0 && tick <= maximum else { throw Failure.invalidWorld }
        guard let player = players.first(where:{$0["player_key"]?.integer == Int64(key)})?.object, player["club_key"]?.integer == human else { throw Failure.noPendingTarget }
        guard let age = player["age"]?.integer, age >= 0 && age <= maximum, let expiry = player["contract"]?["expires_tick"]?.integer, expiry >= 0 && expiry <= maximum else { throw Failure.invalidWorld }
        guard age >= 18 && expiry <= tick else { throw Failure.noPendingTarget }
        return player
    }
    private static func prepared(_ world: LocalWorldState) throws -> LocalEconomyState {
        guard let root = world.state.object, let players = root["players"]?.array, let clubs = root["clubs"]?.array,
              players.allSatisfy({$0.object != nil}), clubs.allSatisfy({$0.object != nil}),
              let human = root["human_club_key"]?.integer, human >= 0 && human < clubs.count else { throw Failure.invalidWorld }
        var state = LocalEconomyState(root:root); try LocalWeeklyEconomy.ensure(&state); return state
    }
    private static func wage(_ p: LocalEconomyObject) -> Int { LocalWorldPlayers.wage(p.matchInt("ability"),p.matchInt("age"),p.matchString("skill",default:LocalWorldPlayers.skill(p.matchInt("ability")))) }
    internal static func renewalDemand(_ state: LocalEconomyState, player p: LocalEconomyObject) -> Int {
        let c = p["contract"]?.object ?? [:]
        if let value = c["renewal_minimum_wage_minor_units"]?.integer { return Int(value) }
        let age = p.matchInt("age"), remaining = max(0,c.matchInt("expires_tick",default:state.calendar.matchInt("contract_tick"))-state.calendar.matchInt("contract_tick")), expiring = remaining <= 52
        let premium = expiring && age >= 24 && age <= 29 ? 140 : expiring && age >= 21 && age <= 31 ? 125 : expiring ? 115 : age >= 24 && age <= 29 ? 115 : 105
        return wage(p)*premium/100
    }
    internal static func renewalSigningFee(_ state: LocalEconomyState, player p: LocalEconomyObject) -> Int {
        let remaining = max(0,(p["contract"]?.object ?? [:]).matchInt("expires_tick",default:state.calendar.matchInt("contract_tick"))-state.calendar.matchInt("contract_tick"))
        return remaining >= 52 ? 0 : renewalDemand(state,player:p)*13/2
    }
    public static func quote(world: LocalWorldState, playerKey: Int) throws -> LocalJSONValue {
        _ = try target(world,playerKey)
        let state = try prepared(world), p = state.players[try state.playerIndex(playerKey)], c = p["contract"]!.object!
        return .object(["status":(c["renewal_status"] == nil || c["renewal_status"] == .null) ? .string("available") : c["renewal_status"]!,"expired":.bool(true),"attempts":.integer(Int64(c.matchInt("renewal_attempts"))),"attempts_remaining":.integer(Int64(max(0,3-c.matchInt("renewal_attempts")))),"minimum_weekly_wage_minor_units":.integer(Int64(renewalDemand(state,player:p))),"minimum_signing_fee_minor_units":.integer(Int64(renewalSigningFee(state,player:p)))])
    }
    private static func compact(_ state: inout LocalEconomyState) {
        func report(_ value: LocalJSONValue) -> LocalJSONValue { guard var row = value.object else { return value }; row.removeValue(forKey:"frames"); return .object(row) }
        func collection(_ value: LocalJSONValue) -> LocalJSONValue {
            if let rows = value.array { return .array(rows.map(report)) }
            if let rows = value.object { return .object(rows.mapValues(report)) }; return value
        }
        var root = state.root
        if let reports = root["match_reports"] { root["match_reports"] = collection(reports) }
        if var calendar = root["calendar"]?.object, let reports = calendar["friendly_match_reports"] { calendar["friendly_match_reports"] = collection(reports); root["calendar"] = .object(calendar) }
        state.root = root
    }
    private static func accepts(_ state: LocalEconomyState, _ p: LocalEconomyObject, minimum: Int, offer: Int) throws -> Bool {
        if offer >= minimum { return true }
        let role = (p["contract"]?.object ?? [:]).matchString("promised_role",default:"Squad player"), starter = ["First team","Key player"].contains(role)
        let maximumDiscount = p.matchInt("age") > 30 ? (starter ? 15 : 10) : 6
        let discount = Double((minimum-offer)*100)/Double(minimum)
        if discount > Double(maximumDiscount) { return false }
        var rng = SeededRandom.named(baseSeed:state.seed,stream:"wage-flexibility-\(state.human)-\(state.calendar.matchInt("season"))-\(p.matchInt("player_key"))")
        return try rng.between(1,100) <= Int64(100-Int((85*discount/Double(maximumDiscount)).rounded(.toNearestOrAwayFromZero)))
    }
    private static func available(_ state: LocalEconomyState) -> Int {
        let reserved = (state.economy["pending_bids"]?.array ?? []).filter { ["pending","contract_pending"].contains($0["status"]?.string ?? "") }.reduce(0) { $0+Int($1["amount_minor_units"]?.integer ?? 0) }
        return max(0,min(state.economy.matchInt("transfer_budget_minor_units")-reserved,state.economy.matchInt("cash_minor_units")-reserved))
    }
    public static func renewExpired(world: LocalWorldState, playerKey: Int, weeklyWage: Int, years: Int, signingFee: Int) throws -> LocalWorldState {
        // The app validates explicit terms before any source rejection/normalization, as the source app guard does.
        guard weeklyWage >= 1 && weeklyWage <= maximum && (1...5).contains(years) && signingFee >= 0 && signingFee <= maximum else { throw Failure.invalidTerms }
        _ = try target(world,playerKey)
        var state = try prepared(world); compact(&state)
        let index = try state.playerIndex(playerKey); var p = state.players[index], c = p["contract"]!.object!
        let prior = c.matchInt("renewal_attempts")
        guard c.matchString("renewal_status") != "failed" && prior < 3 else { throw Failure.talksEnded }
        let minimum = renewalDemand(state,player:p), minimumFee = renewalSigningFee(state,player:p), attempts = prior+1
        if try !accepts(state,p,minimum:minimum,offer:weeklyWage) || signingFee < minimumFee {
            let final = attempts >= 3, expired = c.matchInt("expires_tick") <= state.calendar.matchInt("contract_tick")
            c["renewal_attempts"] = .integer(Int64(attempts)); c["renewal_status"] = .string(final ? "failed" : "rejected"); c["renewal_minimum_wage_minor_units"] = .integer(Int64(minimum*21/20))
            if final && !expired { c["renewal_cooldown_until_tick"] = .integer(Int64(state.tick+4)) }
            p["contract"] = .object(c); state.players[index] = p
            state.economy["last_contract_outcome"] = .object(["player_key":.integer(Int64(playerKey)),"player_name":p["name"]!,"status":.string(final ? "failed" : "rejected"),"attempts":.integer(Int64(attempts)),"attempts_remaining":.integer(Int64(3-attempts)),"minimum_weekly_wage_minor_units":c["renewal_minimum_wage_minor_units"]!,"minimum_signing_fee_minor_units":.integer(Int64(renewalSigningFee(state,player:p))),"message":.string(final ? (expired ? "Contract talks have broken down. The player will leave the club." : "Contract talks have broken down. The player will not negotiate again for several weeks.") : "The player rejected the offer and has increased their demands.")])
            if final && expired { try release(&state,index:index) }
            return try LocalWorldState(state:.object(state.root))
        }
        guard signingFee <= available(state) else { throw Failure.insufficientFunds }
        if signingFee > 0 { state.post("signing-on-fee",-signingFee,"Renewal signing-on fee for "+p.matchString("name")); state.economy["transfer_budget_minor_units"] = .integer(Int64(state.economy.matchInt("transfer_budget_minor_units")-signingFee)) }
        c["weekly_wage_minor_units"] = .integer(Int64(weeklyWage)); c["expires_tick"] = .integer(Int64(state.calendar.matchInt("contract_tick")+years*52)); c["renewal_cooldown_until_tick"] = .null; c["renewal_attempts"] = .integer(0); c["renewal_status"] = .string("agreed"); c["youth_contract"] = .bool(false); c.removeValue(forKey:"renewal_minimum_wage_minor_units")
        p["contract"] = .object(c); state.players[index] = p; clearAlert(&state,name:p.matchString("name"))
        state.economy["last_contract_outcome"] = .object(["player_key":.integer(Int64(playerKey)),"player_name":p["name"]!,"status":.string("agreed"),"attempts":.integer(Int64(attempts)),"attempts_remaining":.integer(0),"minimum_weekly_wage_minor_units":.integer(Int64(minimum)),"minimum_signing_fee_minor_units":.integer(Int64(minimumFee)),"agreed_weekly_wage_minor_units":.integer(Int64(weeklyWage)),"agreed_contract_years":.integer(Int64(years)),"agreed_contract_games":.integer(Int64(years*52)),"message":.string("The player has agreed a new contract.")])
        return try LocalWorldState(state:.object(state.root))
    }
    public static func releaseExpired(world: LocalWorldState, playerKey: Int) throws -> LocalWorldState {
        _ = try target(world,playerKey)
        var state = try prepared(world); compact(&state)
        let index = try state.playerIndex(playerKey), p = state.players[index]
        try release(&state,index:index)
        state.economy["last_contract_outcome"] = .object(["player_key":.integer(Int64(playerKey)),"player_name":p["name"]!,"status":.string("released"),"attempts":.integer(Int64((p["contract"]?.object ?? [:]).matchInt("renewal_attempts"))),"attempts_remaining":.integer(0),"minimum_weekly_wage_minor_units":.integer(Int64(renewalDemand(state,player:p))),"minimum_signing_fee_minor_units":.integer(Int64(renewalSigningFee(state,player:p))),"message":.string("The player has left the club at the end of their contract.")])
        return try LocalWorldState(state:.object(state.root))
    }
    private static func clearAlert(_ state: inout LocalEconomyState, name: String) { var root = state.root, calendar = root["calendar"]!.object!; calendar["expired_contracts"] = .array((calendar["expired_contracts"]?.array ?? []).filter { $0.string != name }); root["calendar"] = .object(calendar); state.root = root }
    private static func release(_ state: inout LocalEconomyState, index: Int) throws {
        var p = state.players[index]; let key = p.matchInt("player_key")
        try state.recordTransfer(key:key,from:state.clubs[state.human].matchString("name"),to:"Free agent",amount:0)
        p = state.players[index]; clearAlert(&state,name:p.matchString("name"))
        var agent: LocalEconomyObject = ["free_agent_key":.string("expired-\(state.calendar.matchInt("season"))-\(key)"),"name":p["name"]!,"country":p["country"] ?? .string("England"),"position":p["position"]!,"age":p["age"]!,"skill":p["skill"]!,"ability":p["ability"]!,"former_club_reputation":state.clubs[state.human]["reputation"]!,"assessment_seed":p["assessment_seed"] ?? .integer(Int64(key)),"weekly_wage_minor_units":.integer(Int64(renewalDemand(state,player:p))),"compensation_minor_units":.integer(0),"transfer_history":.array(LocalEconomyState.history(p["transfer_history"])),"player_history":.array(LocalEconomyState.history(p["player_history"]))]
        if p.matchBool("retiring_this_season") || p.matchInt("age")+1 >= 36+key%3 { agent["retiring_this_season"] = .bool(true) }
        for field in ["development_profile","talent_tag"] { if let value = p[field], value != .null { agent[field] = value } }
        var agents = state.economy["free_agents"]?.array ?? []; agents.append(.object(agent)); state.economy["free_agents"] = .array(agents); state.players.remove(at:index)
    }
}
