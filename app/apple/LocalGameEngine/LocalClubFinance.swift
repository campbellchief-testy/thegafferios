import Foundation

internal enum LocalClubFinance {
    static func limit(_ state: LocalEconomyState, club: Int) throws -> Int {
        let reputation = state.clubs[club].matchString("reputation")
        return try LocalWorldClubRules.overdraft(state.seed,club,LocalWorldClubRules.reputations.contains(reputation) ? reputation : "Minnow")
    }
    static func interest(_ cash: Int) -> Int { cash >= 0 ? 0 : (abs(cash)*15+999)/1000 }
    static func financialStanding(_ club: LocalEconomyObject) -> [Int] {
        [LocalWorldClubRules.reputations.firstIndex(of:club.matchString("reputation")) ?? 6,-club.matchInt("strength"),club.matchInt("club_key")]
    }
    static func initialRank(_ state: LocalEconomyState, club: Int, division: String? = nil) -> Int {
        let sorted = state.clubs.filter { division == nil || $0.matchString("division") == division }.sorted { financialStanding($0).lexicographicallyPrecedes(financialStanding($1)) }
        return (sorted.firstIndex { $0.matchInt("club_key") == club } ?? sorted.count-1)+1
    }
    static func transferBudget(division: String, rank inputRank: Int, size: Int, overall inputOverall: Int, total: Int) -> Int {
        let bounds = ["Euro Super League":[12000000000,4000000000],"Premier League":[9000000000,1500000000],"Championship":[2800000000,600000000],"League One":[900000000,150000000]][division] ?? [250000000,20000000]
        let rank = min(max(1,inputRank),max(1,size)), remaining = max(0,size-rank), value: Int
        if division == "Premier League" && rank <= 4 { value = bounds[0]*[100,92,84,76][rank-1]/100 }
        else { let span = max(1,size-(division == "Premier League" ? 5 : 1)), top = division == "Premier League" ? bounds[0]*52/100 : bounds[0]; value = bounds[1]+(top-bounds[1])*remaining*remaining/(span*span) }
        if total < 2 { return value*2 }
        let overall = min(max(1,inputOverall),total), percent = 92+16*(total-overall)/(total-1)
        return (value*percent/100)*2
    }
    static func package(_ state: LocalEconomyState, club key: Int) throws -> LocalEconomyObject {
        let club = state.clubs[key], division = club.matchString("division")
        let divisions = state.root["divisions"]?.array ?? [], row = divisions.first { $0["name"]?.string == division }
        let size = row?["clubs"]?.array?.count ?? 1, rank = max(1,(LocalEconomyState.indexed(state.tables,key)?.object ?? [:]).matchInt("rank",default:initialRank(state,club:key,division:division)))
        let budget: Int
        if state.calendar.matchInt("tick") != 0 { budget = transferBudget(division:division,rank:rank,size:size,overall:initialRank(state,club:key),total:state.clubs.count) }
        else if let opening = club["opening_transfer_budget_minor_units"]?.integer { budget = Int(opening) }
        else { budget = transferBudget(division:division,rank:rank,size:size,overall:initialRank(state,club:key),total:state.clubs.count)*25/100 }
        let payroll = state.players.filter { $0.matchInt("club_key") == key }.reduce(0) { $0+($1["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units") }, wage = max(500000,payroll*23/20)
        return ["balance_minor_units":.integer(Int64(budget*3/2)),"transfer_budget_minor_units":.integer(Int64(budget)),"available_transfer_funds_minor_units":.integer(Int64(budget)),"wage_budget_minor_units":.integer(Int64(wage)),"available_wage_budget_minor_units":.integer(Int64(wage-payroll)),"weekly_payroll_minor_units":.integer(Int64(payroll)),"overdraft_limit_minor_units":.integer(Int64(try limit(state,club:key)))]
    }
    static func ensureSupport(_ state: inout LocalEconomyState) throws {
        let support = state.economy["chairman_support"]?.object
        if support == nil || support!.matchInt("club_key",default:-1) != state.human {
            state.economy["chairman_support"] = .object(["club_key":.integer(Int64(state.human)),"next_review_tick":.integer(Int64(state.tick + (try interval(state,tick:state.tick)))),"last_review_tick":.null,"last_contribution_minor_units":.integer(0)])
        }
    }
    static func interval(_ state: LocalEconomyState, tick: Int) throws -> Int {
        var rng = SeededRandom.named(baseSeed:state.seed,stream:"chairman-review-\(state.human)-\(tick)"); return Int(try rng.between(4,8))
    }
    static func contribution(_ state: inout LocalEconomyState) throws -> Int {
        try ensureSupport(&state)
        var support = state.economy["chairman_support"]!.object!
        if state.tick < support.matchInt("next_review_tick") { return 0 }
        support["last_review_tick"] = .integer(Int64(state.tick)); support["next_review_tick"] = .integer(Int64(state.tick + (try interval(state,tick:state.tick)))); support["last_contribution_minor_units"] = .integer(0)
        state.economy["chairman_support"] = .object(support)
        let cash = state.economy.matchInt("cash_minor_units"); if cash >= 0 { return 0 }
        let profile = state.board["chairman_profile"]?.object ?? state.clubs[state.human]["chairman_profile"]?.object ?? [:], wealth = profile.matchString("wealth",default:"Modest")
        var chance = ["Mega rich":78,"Rich":60,"Comfortable":42,"Modest":24][wealth] ?? 7
        chance += (profile.matchInt("ambition",default:50)-50)/2; chance += (50-profile.matchInt("prudence",default:50))/4
        var rng = SeededRandom.named(baseSeed:state.seed,stream:"chairman-support-\(state.human)-\(state.tick)")
        if try rng.between(1,100) > Int64(max(2,min(95,chance))) { return 0 }
        let maximum = (["Mega rich":4000000000,"Rich":2000000000,"Comfortable":1000000000,"Modest":300000000][wealth] ?? 50000000)*max(50,min(150,50+profile.matchInt("ambition",default:50)))/100
        let amount = min(-cash,maximum)/1000000*1000000
        if amount <= 0 { return 0 }
        support["last_contribution_minor_units"] = .integer(Int64(amount)); state.economy["chairman_support"] = .object(support); return amount
    }
    static func allocate(_ state: inout LocalEconomyState, proposed: Int) -> LocalEconomyObject {
        let previous = state.economy.matchInt("cash_minor_units"), proposed = max(0,proposed), club = state.clubs[state.human]
        var budget = proposed, input = 0, decision = "existing-funds"
        if previous < proposed {
            let rawReputation = club.matchString("reputation",default:"Local"), rep = LocalWorldClubRules.reputations.contains(rawReputation) ? rawReputation : "Local"
            let sourceName = club.matchString("source_name",default:club.matchString("name",default:"Unknown"))
            let profile: LocalEconomyObject
            if let actual = club["chairman_profile"]?.object { profile = actual }
            else if club["chairman_profile"]?.array != nil { profile = [:] }
            else {
                let generated = LocalWorldClubRules.chairman(sourceName,"National",LocalWorldClubRules.crc(sourceName))
                profile = generated.mapValues { value -> LocalJSONValue in if let number = value as? Int { return .integer(Int64(number)) }; return .string(value as! String) }
            }
            let advantage = ["National":0,"Regional":15,"Local":25,"Obscure":35,"Minnow":45][rep] ?? 25
            if ["World","Continental"].contains(rep) || profile.matchInt("ambition",default:50)-profile.matchInt("prudence",default:50) >= advantage {
                input = proposed-previous; state.economy["cash_minor_units"] = .integer(Int64(proposed)); decision = "chairman-cash-injection"
                state.appendLedger(category:"chairman-cash-injection",amount:input,balance:proposed,description:"Chairman cash input to fund the new-season transfer budget",truncate:false)
            } else {
                budget = max(0,previous); decision = "budget-reduced"
                state.appendLedger(category:"board-budget-reduction",amount:0,balance:previous,description:"The board reduced the new-season transfer budget to match available club funds",truncate:false)
            }
        }
        state.economy["transfer_budget_minor_units"] = .integer(Int64(budget))
        return ["budget_minor_units":.integer(Int64(budget)),"proposed_budget_minor_units":.integer(Int64(proposed)),"chairman_cash_input_minor_units":.integer(Int64(input)),"decision":.string(decision)]
    }
}
