import Foundation

internal enum LocalTransferNegotiations {
    typealias Support = LocalEconomyCommandSupport
    typealias Failure = LocalEconomyCommands.Failure
    static func rows(_ s: LocalEconomyState, _ field: String) -> [LocalEconomyObject] { (s.economy[field]?.array ?? []).compactMap(\.object) }
    static func set(_ s: inout LocalEconomyState, _ field: String, _ rows: [LocalEconomyObject]) { s.economy[field] = .array(rows.map(LocalJSONValue.object)) }
    static func concern(_ s: LocalEconomyState, player: LocalEconomyObject) -> Bool { LocalMarketViewRules.concern(s,ability:player.matchInt("ability"),other:s.clubs[player.matchInt("club_key")].matchString("reputation")) }
    static func recommendedRole(_ s: LocalEconomyState, player: LocalEconomyObject) -> String {
        if player["skill"] == .string("Ace") { return "First team" }
        let coverage = s.players.filter{$0.matchInt("club_key") == s.human && $0["position"] == player["position"]}.map{$0.matchInt("ability")}.sorted(by:>)
        guard !coverage.isEmpty else { return "First team" }
        let places = ["Centre back","Centre midfield","Striker"].contains(player.matchString("position")) ? 2:1
        let cutoff = coverage[min(coverage.count,places)-1], ability = player.matchInt("ability")
        if ability >= cutoff { return "First team" }
        if ability >= cutoff-25 || player.matchInt("age",default:25) >= 25 { return "Squad player" }; return "Prospect"
    }
    static func accepts(_ s: LocalEconomyState, player: LocalEconomyObject, demand: Int, offer: Int, role: String) throws -> Bool {
        if offer >= demand { return true }
        guard demand > 0 else { throw Failure.unsupportedState }
        let starter = ["First team","Key player"].contains(role), maximum = player.matchInt("age") > 30 ? (starter ? 15:10):6
        let discount = Double(demand-offer)*100/Double(demand)
        if discount > Double(maximum) { return false }
        let identity: String
        if let key = player["player_key"]?.integer { identity = String(key) }
        else if let key = player["free_agent_key"]?.string { identity = key }
        else { throw Failure.malformedWorld }
        var rng = SeededRandom.named(baseSeed:s.seed,stream:"wage-flexibility-\(s.human)-\(s.calendar.matchInt("season"))-\(identity)")
        return try rng.between(1,100) <= Int64(100-Int(LocalPHPNumber.round(85*discount/Double(maximum))))
    }
    static func rejection(_ s: LocalEconomyState, player: LocalEconomyObject, terms: LocalEconomyObject, wage: Int, role: String, concern: Bool, guaranteed: Bool, persuaded: Bool) throws -> String? {
        let division = s.clubs[s.human].matchString("division"), skill = LocalWorldPlayers.skill(player.matchInt("ability"))
        if ["Ace","Supremo"].contains(skill) && !["Premier League","Euro Super League"].contains(division) { return "league_level" }
        if !persuaded { return "club_reputation" }
        let demand = terms.matchInt("minimum_weekly_wage_minor_units")
        if skill == "Superb" && ["League One","League Two"].contains(division) { return wage*10 >= demand*11 ? nil:"league_wage" }
        if concern && wage < demand { return "club_reputation" }
        if try !guaranteed && !accepts(s,player:player,demand:demand,offer:wage,role:role) { return "contract_wage" }
        return nil
    }
    static func bid(_ s: inout LocalEconomyState, key: Int, amount: Int) throws {
        try Support.number(amount)
        let i = try Support.playerIndex(s,key), p = s.players[i]
        if let reason = LocalMarketViewRules.transferRestriction(s,player:p) { throw Failure.business(reason) }
        var bids = rows(s,"pending_bids")
        if bids.contains(where:{$0.matchInt("player_key") == key && $0.matchInt("market_tick") == s.tick && $0.matchInt("amount_minor_units") == amount}) { throw Failure.business("That identical bid was already considered this market window.") }
        let reserved = LocalMarketViewRules.reserved(s)
        guard amount <= LocalTransferPricing.valuation(p)*3 else { throw Failure.business("A transfer offer cannot exceed 300% of the player valuation.") }
        guard amount > 0 && amount+reserved <= s.economy.matchInt("transfer_budget_minor_units") && amount+reserved <= s.economy.matchInt("cash_minor_units") else { throw Failure.business("The club cannot reserve enough transfer cash for this bid.") }
        let threshold = LocalTransferPricing.asking(p,club:s.clubs[p.matchInt("club_key")],tick:s.calendar.matchInt("contract_tick")), accepted = amount >= threshold, minimum = Support.wage(p)*11/10
        bids.append(["player_key":.integer(Int64(key)),"player_name":p["name"]!,"amount_minor_units":.integer(Int64(amount)),"market_tick":s.economy["market_tick"]!,"status":.string(accepted ? "contract_pending":"rejected"),"rejection_reason":accepted ? .null:.string("transfer_fee"),"minimum_weekly_wage_minor_units":.integer(Int64(minimum)),"minimum_signing_fee_minor_units":.integer(Int64(minimum*13/2)),"agent_fee_minor_units":.integer(Int64(amount/20)),"reputation_concern":.bool(concern(s,player:p)),"requested_years":.integer(3),"recommended_promised_role":.string(recommendedRole(s,player:p))]);set(&s,"pending_bids",bids)
    }
    static func offerTransfer(_ s: inout LocalEconomyState, key: Int, wage: Int, years: Int, fee: Int, agentFee: Int, role: String) throws {
        try Support.key(key);try terms(wage,years,fee,agentFee,role)
        var bids = rows(s,"pending_bids")
        guard let bi = bids.lastIndex(where:{$0.matchInt("player_key") == key && $0["status"] == .string("contract_pending")}) else { throw Failure.business("There is no accepted transfer awaiting contract terms.") }
        try Support.covenant(s,wage:wage)
        var bid = bids[bi];let guaranteed = agentFee >= bid.matchInt("agent_fee_minor_units")*3
        let pi = try Support.playerIndex(s,key);var p = s.players[pi]
        let concerned = bid.matchBool("reputation_concern",default:concern(s,player:p)), persuaded = !concerned || agentFee >= bid.matchInt("agent_fee_minor_units")*2
        let reason = try rejection(s,player:p,terms:bid,wage:wage,role:role,concern:concerned,guaranteed:guaranteed,persuaded:persuaded)
        if reason != nil || (!guaranteed && (fee < bid.matchInt("minimum_signing_fee_minor_units") || agentFee < bid.matchInt("agent_fee_minor_units") || years < 1 || years > 5)) {
            bid["status"] = .string("contract_rejected");bid["rejection_reason"] = .string(reason ?? "contract_terms");bids[bi] = bid;set(&s,"pending_bids",bids);return
        }
        let amount = bid.matchInt("amount_minor_units")
        guard amount <= s.economy.matchInt("transfer_budget_minor_units") && amount+agentFee+fee <= s.economy.matchInt("cash_minor_units") else { throw Failure.business("The club cannot afford the transfer, signing-on fee and agent fee together.") }
        let seller = p.matchInt("club_key"), status = try Support.signingStatus(s)
        p["squad_status"] = .string(status);p["club_key"] = .integer(Int64(s.human));p["listed"] = .bool(false);p["last_transfer_tick"] = s.economy["market_tick"]!;p["contract"] = try contract(s,wage:wage,years:years,role:role);s.players[pi] = p
        s.post("transfer-fee",-amount,"Signed "+p.matchString("name"));s.post("signing-on-fee",-fee,"Signing-on fee for "+p.matchString("name"));s.post("agent-fee",-agentFee,"Agent fee for "+p.matchString("name"));s.economy["transfer_budget_minor_units"] = .integer(Int64(s.economy.matchInt("transfer_budget_minor_units")-amount))
        bid["status"] = .string("completed");bid["resolved_tick"] = .integer(Int64(s.tick));bids[bi] = bid;set(&s,"pending_bids",bids)
        try s.recordTransfer(key:key,from:s.clubs[seller].matchString("name"),to:s.clubs[s.human].matchString("name"),amount:amount)
    }
    static func terms(_ wage: Int,_ years: Int,_ fee: Int,_ agent: Int,_ role: String) throws { try Support.number(wage);try Support.number(years);try Support.number(fee);try Support.number(agent);try Support.text(role) }
    static func contract(_ s: LocalEconomyState, wage: Int, years: Int, role: String) throws -> LocalJSONValue {
        .object(["expires_tick":.integer(Int64(try LocalContractClock.expiryAfterYears(LocalWorldState(state:.object(s.root)),years:years))),"weekly_wage_minor_units":.integer(Int64(wage)),"promised_role":.string(role),"renewal_cooldown_until_tick":.null])
    }
    static func reopen(_ s: inout LocalEconomyState, key: LocalJSONValue, free: Bool) throws {
        let field = free ? "free_agent_negotiations":"pending_bids", id = free ? "free_agent_key":"player_key";var deals = rows(s,field)
        guard let i = deals.lastIndex(where:{$0[id] == key && $0["status"] == .string("contract_rejected")}) else { throw Failure.business(free ? "There is no rejected free-agent contract to renegotiate.":"There is no rejected transfer contract to renegotiate.") }
        var deal = deals[i]
        for field in ["minimum_weekly_wage_minor_units","minimum_signing_fee_minor_units","agent_fee_minor_units"] { deal[field] = .integer(Int64((deal.matchInt(field)*110+99)/100)) }
        deal["status"] = .string("contract_pending");deal["renegotiation_count"] = .integer(Int64(deal.matchInt("renegotiation_count")+1));deal.removeValue(forKey:"rejection_reason");deal.removeValue(forKey:"resolved_tick");deals[i] = deal;set(&s,field,deals)
    }
    static func cancel(_ s: inout LocalEconomyState, key: LocalJSONValue, free: Bool) throws {
        let field = free ? "free_agent_negotiations":"pending_bids", id = free ? "free_agent_key":"player_key", old = rows(s,field)
        let retained = old.filter{$0[id] != key || !["contract_pending","contract_rejected"].contains($0.matchString("status"))}
        guard retained.count != old.count else { throw Failure.business(free ? "There are no pending free-agent talks to cancel.":"There is no pending transfer deal to cancel.") };set(&s,field,retained)
    }
    static func negotiateFree(_ s: inout LocalEconomyState, key: String) throws {
        try Support.text(key)
        guard let agent = rows(s,"free_agents").first(where:{$0["free_agent_key"] == .string(key)}) else { throw Failure.business("The free agent is unavailable.") }
        if let reason = LocalMarketViewRules.freeRestriction(s,player:agent) { throw Failure.business(reason) }
        _ = try Support.signingStatus(s)
        var negotiations = rows(s,"free_agent_negotiations")
        guard !negotiations.contains(where:{$0["free_agent_key"] == .string(key) && ["contract_pending","contract_rejected"].contains($0.matchString("status"))}) else { throw Failure.business("Contract talks with this free agent are already open.") }
        let minimum = agent.matchInt("weekly_wage_minor_units"), concern = agent["former_club_reputation"]?.string.map{LocalMarketViewRules.concern(s,ability:agent.matchInt("ability"),other:$0)} ?? false
        negotiations.append(["free_agent_key":.string(key),"player_name":agent["name"]!,"status":.string("contract_pending"),"minimum_weekly_wage_minor_units":agent["weekly_wage_minor_units"] ?? .integer(0),"minimum_signing_fee_minor_units":.integer(Int64(minimum*13/2)),"agent_fee_minor_units":.integer(Int64(minimum*52/10)),"reputation_concern":.bool(concern),"requested_years":.integer(2),"compensation_minor_units":agent["compensation_minor_units"] ?? .integer(0),"recommended_promised_role":.string(recommendedRole(s,player:agent))]);set(&s,"free_agent_negotiations",negotiations)
    }
    static func offerFree(_ s: inout LocalEconomyState, key: String, wage: Int, years: Int, fee: Int, agentFee: Int, role: String) throws {
        try Support.text(key);try terms(wage,years,fee,agentFee,role)
        var negotiations = rows(s,"free_agent_negotiations")
        guard let ni = negotiations.lastIndex(where:{$0["free_agent_key"] == .string(key) && $0["status"] == .string("contract_pending")}) else { throw Failure.business("There are no open contract talks with this free agent.") }
        try Support.covenant(s,wage:wage)
        var deal = negotiations[ni], agents = rows(s,"free_agents")
        guard let ai = agents.firstIndex(where:{$0["free_agent_key"] == .string(key)}) else { throw Failure.business("The free agent is no longer available.") }
        let agent = agents[ai], guaranteed = agentFee >= deal.matchInt("agent_fee_minor_units")*3, concern = deal.matchBool("reputation_concern"), persuaded = !concern || agentFee >= deal.matchInt("agent_fee_minor_units")*2
        let reason = try rejection(s,player:agent,terms:deal,wage:wage,role:role,concern:concern,guaranteed:guaranteed,persuaded:persuaded)
        if reason != nil || (!guaranteed && (fee < deal.matchInt("minimum_signing_fee_minor_units") || agentFee < deal.matchInt("agent_fee_minor_units") || years < 1 || years > 5)) {
            deal["status"] = .string("contract_rejected");deal["rejection_reason"] = .string(reason ?? "contract_terms");negotiations[ni] = deal;set(&s,"free_agent_negotiations",negotiations);return
        }
        let compensation = deal.matchInt("compensation_minor_units")
        guard compensation+fee+agentFee <= s.economy.matchInt("cash_minor_units") else { throw Failure.business("The club cannot afford the compensation, signing-on fee and agent fee together.") }
        let playerKey = (s.players.map{$0.matchInt("player_key")}.max() ?? -1)+1, status = try Support.signingStatus(s)
        var player: LocalEconomyObject = ["player_key":.integer(Int64(playerKey)),"club_key":.integer(Int64(s.human)),"name":agent["name"]!,"position":agent["position"]!,"proficiency":.string("Natural"),"preferred_foot":.string("Right"),"age":agent["age"]!,"ability":agent["ability"]!,"skill":agent["skill"]!,"potential":.integer(Int64(min(255,agent.matchInt("ability")+15))),"fitness":.integer(230),"form":.integer(128),"confidence":.integer(128),"registered":.bool(true),"squad_status":.string(status),"assessment_seed":Support.coalesce(agent["assessment_seed"],.integer(Int64(playerKey%255))),"contract":try contract(s,wage:wage,years:years,role:role),"transfer_history":.array(LocalPublicViews.history(agent["transfer_history"])),"player_history":.array(LocalPublicViews.history(agent["player_history"])),"listed":.bool(false),"last_transfer_tick":s.economy["market_tick"]!]
        if agent.matchBool("retiring_this_season") { player["retiring_this_season"] = .bool(true) }
        for field in ["development_profile","talent_tag"] { if let value = agent[field], value != .null { player[field] = value } }
        player["skill_variant"] = .integer(Int64(player.matchInt("assessment_seed") & 15))
        let attributes = LocalMatchSkills.attributes(player)
        player["attributes"] = .string("1:"+Data(LocalWorldPlayers.attributes.map{UInt8(attributes[$0]!)}).base64EncodedString());s.players.append(player)
        agents.remove(at:ai);set(&s,"free_agents",agents)
        if compensation > 0 { s.post("release-compensation",-compensation,"Compensation for "+agent.matchString("name")) }
        s.post("signing-on-fee",-fee,"Signing-on fee for "+agent.matchString("name"));s.post("agent-fee",-agentFee,"Agent fee for "+agent.matchString("name"))
        deal["status"] = .string("completed");deal["resolved_tick"] = .integer(Int64(s.tick));negotiations[ni] = deal;set(&s,"free_agent_negotiations",negotiations)
        try s.recordTransfer(key:playerKey,from:"Free agent",to:s.clubs[s.human].matchString("name"),amount:compensation)
    }
}
