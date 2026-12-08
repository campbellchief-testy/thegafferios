import Foundation

internal enum LocalEconomyViews {
    static func project(_ original: LocalWorldState) throws -> LocalJSONValue {
        var state = LocalEconomyState(root:original.state.object!)
        try LocalWeeklyEconomy.ensure(&state) // source view normalization on this copy, never processWeeklyTick
        let world = try LocalWorldState(state:.object(state.root)), counts = LocalPlayerViews.counts(world), human = state.human
        var finance = state.economy
        finance["registration_limit"] = .integer(25); finance["squad_limit"] = .integer(35); finance["main_squad_count"] = .integer(Int64(counts.main)); finance["reserve_squad_count"] = .integer(Int64(counts.reserve)); finance["overall_squad_count"] = .integer(Int64(counts.total))
        let reserved = LocalMarketViewRules.reserved(state), payroll = LocalMarketViewRules.payroll(state,club:human)
        finance["reserved_transfer_funds_minor_units"] = .integer(Int64(reserved)); finance["available_transfer_funds_minor_units"] = .integer(Int64(max(0,min(finance.matchInt("transfer_budget_minor_units")-reserved,finance.matchInt("cash_minor_units")-reserved))))
        var review = finance["budget_review"]!.object!; review["weekly_payroll_minor_units"] = .integer(Int64(payroll)); finance["budget_review"] = .object(review)
        finance["available_wage_budget_minor_units"] = .integer(Int64(finance.matchInt("wage_budget_minor_units")-payroll)); finance["wage_budget_reallocation"] = LocalMarketViewRules.reallocation(state); finance["budget_allocation"] = LocalMarketViewRules.budget(state)
        let projected = try state.players.map { p -> LocalJSONValue in
            let key = p.matchInt("player_key"), owner = p.matchInt("club_key"), owned = owner == human, age = p.matchInt("age"), restriction = LocalMarketViewRules.transferRestriction(state,player:p)
            let remaining = try LocalContractClock.gamesRemaining(world,player:.object(p)); var contract = p["contract"]!.object!; contract["games_remaining"] = .integer(Int64(remaining))
            let attempts = contract.matchInt("renewal_attempts"), wage = LocalWorldPlayers.wage(p.matchInt("ability"),age,p.matchString("skill")), concern = !owned && LocalMarketViewRules.concern(state,ability:p.matchInt("ability"),other:state.clubs[owner].matchString("reputation"))
            return .object(["selection_key":.integer(Int64(key)),"name":p["name"]!,"position":p["position"]!,"age":p["age"]!,"country":.string(p.matchString("country",default:"England")),"skill":p["skill"]!,"club_name":state.clubs[owner]["name"]!,"is_owned":.bool(owned),"listed":.bool(p.matchBool("listed")),"signing_eligibility":.object(["eligible":.bool(restriction == nil),"reason":restriction.map(LocalJSONValue.string) ?? .null,"reputation_concern":.bool(concern)]),"retiring_this_season":.bool(p.matchBool("retiring_this_season") || age+1 >= 36+key%3),"squad_status":.string(owned && LocalPlayerViews.reserve(p) ? "reserve" : "main"),"valuation_minor_units":.integer(Int64(LocalTransferPricing.valuation(p))),"asking_price_minor_units":.integer(Int64(LocalTransferPricing.asking(p,club:state.clubs[owner],tick:LocalContractClock.current(world)))),"contract":.object(contract),"release_cost_minor_units":.integer(Int64(owned ? remaining*contract.matchInt("weekly_wage_minor_units",default:wage) : 0)),"transfer_history":.array(LocalPublicViews.history(p["transfer_history"])),"player_history":.array(LocalPublicViews.history(p["player_history"])),"renewal":.object(["status":.string(contract.matchString("renewal_status",default:"available")),"expired":.bool(age >= 18 && remaining == 0),"attempts":.integer(Int64(attempts)),"attempts_remaining":.integer(Int64(max(0,3-attempts))),"minimum_weekly_wage_minor_units":.integer(Int64(LocalContractDecisions.renewalDemand(state,player:p))),"minimum_signing_fee_minor_units":.integer(Int64(LocalContractDecisions.renewalSigningFee(state,player:p)))]),"projected_weekly_wage_minor_units":.integer(Int64(wage*11/10)),"skills":LocalPlayerViews.skills(p),"scout_report":LocalPlayerViews.scout(p,uncertainPotential:!owned),"statistics":LocalPlayerViews.statistics(world,player:p)])
        }
        let byKey = Dictionary(uniqueKeysWithValues:state.players.map{($0.matchInt("player_key"),$0)})
        let offers = try LocalPublicViews.values(state.economy["incoming_offers"]).map { value -> LocalJSONValue in
            var o = value.object!; guard let p = byKey[o.matchInt("player_key")] else { throw LocalPublicViews.Failure.missingPlayer }
            let buyer = o.matchInt("club_key"), remaining = try LocalContractClock.gamesRemaining(world,player:.object(p))
            o.removeValue(forKey:"player_key"); o.removeValue(forKey:"club_key")
            o["selection_key"] = p["player_key"]!; o["player_name"] = p["name"]!; o["club_name"] = state.clubs[buyer]["name"]!; o["player_age"] = p["age"]!; o["player_position"] = p["position"]!; o["player_skill"] = p["skill"]!; o["valuation_minor_units"] = .integer(Int64(LocalTransferPricing.valuation(p))); o["weekly_wage_minor_units"] = p["contract"]?["weekly_wage_minor_units"] ?? .integer(0); o["contract_years_remaining"] = .integer(Int64((remaining+51)/52)); o["contract_games_remaining"] = .integer(Int64(remaining)); return .object(o)
        }
        var clubFinances: [String:LocalJSONValue] = [:], directory: [LocalJSONValue] = []
        for (key,c) in state.clubs.enumerated() {
            let squad = state.players.filter{$0.matchInt("club_key") == key}, squadValue = squad.reduce(0){$0+LocalTransferPricing.valuation($1)}
            var money: [String:LocalJSONValue]
            if key == human {
                money = ["balance_minor_units":state.economy["cash_minor_units"]!,"transfer_budget_minor_units":state.economy["transfer_budget_minor_units"]!,"available_transfer_funds_minor_units":.integer(Int64(max(0,min(state.economy.matchInt("cash_minor_units")-reserved,state.economy.matchInt("transfer_budget_minor_units")-reserved)))),"wage_budget_minor_units":state.economy["wage_budget_minor_units"]!,"available_wage_budget_minor_units":.integer(Int64(state.economy.matchInt("wage_budget_minor_units")-payroll)),"squad_value_minor_units":.integer(Int64(squadValue)),"overdraft_limit_minor_units":state.economy["overdraft_limit_minor_units"]!]
            } else { money = try LocalClubFinance.package(state,club:key); money.removeValue(forKey:"weekly_payroll_minor_units"); money["squad_value_minor_units"] = .integer(Int64(squadValue)) }
            clubFinances[c.matchString("name")] = .object(money)
            directory.append(.object(["name":c["name"]!,"division":c["division"]!,"country":.string(LocalMarketViewRules.country(c.matchString("country",default:"England"),squad:squad)),"reputation":.string(c.matchString("reputation",default:"National")),"default_formation":.string(c.matchString("default_formation",default:"4-4-2-standard")),"default_tactics":.object(LocalTeamTactics.normalize((c["default_tactics"]?.object ?? [:]).compactMapValues(\.string)).mapValues(LocalJSONValue.string))]))
        }
        let free = LocalPublicViews.values(state.economy["free_agents"]).map { value -> LocalJSONValue in
            let p = value.object!, restriction = LocalMarketViewRules.freeRestriction(state,player:p), concern = p["former_club_reputation"]?.string.map{LocalMarketViewRules.concern(state,ability:p.matchInt("ability"),other:$0)} ?? false
            return .object(["free_agent_key":p["free_agent_key"]!,"name":p["name"]!,"signing_eligibility":.object(["eligible":.bool(restriction == nil),"reason":restriction.map(LocalJSONValue.string) ?? .null,"reputation_concern":.bool(concern)]),"position":p["position"]!,"age":p["age"]!,"country":.string(p.matchString("country",default:"England")),"skill":p["skill"]!,"weekly_wage_minor_units":p["weekly_wage_minor_units"]!,"compensation_minor_units":p["compensation_minor_units"]!,"transfer_history":.array(LocalPublicViews.history(p["transfer_history"])),"player_history":.array(LocalPublicViews.history(p["player_history"])),"skills":LocalPlayerViews.skills(p),"scout_report":LocalPlayerViews.scout(p,uncertainPotential:true)])
        }
        for key in ["free_agents","incoming_offers","rejected_offers","shortlist_keys"] { finance.removeValue(forKey:key) }
        return .object(["finance":.object(finance),"shortlist":LocalMarketViewRules.shortlist(state),"market":.array(projected.filter{$0["is_owned"] == .bool(false) && ($0["age"]?.integer ?? 0) >= 18}),"squad_contracts":.array(projected.filter{$0["is_owned"] == .bool(true)}),"youth_players":.array(projected.filter{$0["is_owned"] == .bool(false) && ($0["age"]?.integer ?? 0) < 18}),"club_finances":.object(clubFinances),"club_directory":.array(directory),"free_agents":.array(free),"incoming_offers":.array(offers)])
    }
}
