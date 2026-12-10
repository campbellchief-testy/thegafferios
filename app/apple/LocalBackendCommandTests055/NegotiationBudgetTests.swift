import Foundation

/// Inputs are fresh generated worlds plus explicitly labelled branch setup; no PHP/golden outputs.
enum NegotiationBudgetTests {
    typealias V = DomainValue
    typealias E = LocalEconomyCommands
    static func cash(_ state: LocalEconomyCommandState) -> Int64 { state.world.state["economy"]!["cash_minor_units"]!.integer! }
    static func rows(_ state: LocalEconomyCommandState, _ key: String) -> [V] { state.world.state["economy"]![key]!.array! }
    static func solvent(_ t: BackendDomainTestSupport) throws -> LocalEconomyCommandState {
        var w = try t.normal()
        for field in ["cash_minor_units", "transfer_budget_minor_units"] { w = try t.patch(w,["economy",field],.integer(50_000_000_000)) }
        for field in ["base_wage_budget_minor_units", "wage_budget_minor_units"] { w = try t.patch(w,["economy",field],.integer(1_000_000_000)) }
        return try E.apply(state:t.economy(w),command:.removeShortlistPlayer(key:"input-normalization"))
    }
    static func bid(_ t: BackendDomainTestSupport, _ state: LocalEconomyCommandState) throws -> (LocalEconomyCommandState,Int) {
        let s = LocalEconomyState(root:state.world.state.object!)
        // Production quote/restriction helpers select an eligible INPUT; no expected-price formula is copied.
        guard let player = s.players.first(where:{LocalMarketViewRules.transferRestriction(s,player:$0) == nil}) else { throw BackendDomainTestFailure(description:"No eligible generated transfer input") }
        let key = player.matchInt("player_key")
        let amount = LocalTransferPricing.asking(player,club:s.clubs[player.matchInt("club_key")],tick:s.calendar.matchInt("contract_tick"))
        return (try E.apply(state:state,command:.bid(playerKey:key,amount:amount)),key)
    }
    static func offer(_ state:LocalEconomyCommandState,_ key:Int,_ wage:Int,_ fee:Int,_ agent:Int)throws->LocalEconomyCommandState {
        try E.apply(state:state,command:.offerTransferContract(playerKey:key,weeklyWage:wage,years:3,signingFee:fee,agentFee:agent,promisedRole:"Squad player"))
    }
    static func salePair(_ state:LocalEconomyCommandState)throws->(V,Int64) {
        let s = LocalEconomyState(root:state.world.state.object!)
        for player in s.players where player.matchInt("club_key") == s.human && player.matchInt("age") >= 18 {
            for buyer in s.clubs.indices where LocalTransferPricing.willConsider(s,player:player,buyer:buyer) { return (.object(player),Int64(buyer)) }
        }
        throw BackendDomainTestFailure(description:"No eligible generated seller/buyer input")
    }
    static func run(_ t: BackendDomainTestSupport) throws {
        let initial = try solvent(t), original = initial.world
        try t.test("029 accepted bid reserves cash without spending and duplicate bid rejects") {
            let (pending,key) = try bid(t,initial), row = rows(pending,"pending_bids").last!
            try t.check(row["status"] == .string("contract_pending"),"real quoted transfer accepted")
            try t.check(cash(pending) == cash(initial),"reservation does not debit cash")
            try t.check(pending.world.state["players"] == initial.world.state["players"],"bid does not transfer registration")
            try t.expect(E.Failure.business("That identical bid was already considered this market window."),"duplicate bid") {
                _ = try E.apply(state:pending,command:.bid(playerKey:key,amount:Int(row["amount_minor_units"]!.integer!)))
            }
            try t.check(initial.world == original,"bid caller immutable")
        }
        try t.test("029 transfer reject reopen cancel then fresh bid and actual signing") {
            let (pending,key) = try bid(t,initial), quote = rows(pending,"pending_bids").last!
            let rejected = try offer(pending,key,0,0,0)
            try t.check(rows(rejected,"pending_bids").last?["status"] == .string("contract_rejected"),"unfunded terms are recorded rejection")
            try t.check(cash(rejected) == cash(initial),"rejected terms charge nothing")
            let reopened = try E.apply(state:rejected,command:.reopenTransferContract(playerKey:key)), revised = rows(reopened,"pending_bids").last!
            try t.check(revised["status"] == .string("contract_pending") && revised["renegotiation_count"] == .integer(1),"reopened negotiation counted")
            try t.check(revised["minimum_weekly_wage_minor_units"]!.integer! > quote["minimum_weekly_wage_minor_units"]!.integer!,"counter increases demand")
            let cancelled = try E.apply(state:reopened,command:.cancelTransferContract(playerKey:key))
            try t.check(!rows(cancelled,"pending_bids").contains{$0["player_key"] == .integer(Int64(key))},"cancel clears live negotiation")
            try t.check(cash(cancelled) == cash(initial),"cancel refunds no invented debit")
            // Same cancelled bid may be made again: it is not retained as a duplicate pending bid.
            let fresh = try E.apply(state:cancelled,command:.bid(playerKey:key,amount:Int(quote["amount_minor_units"]!.integer!)))
            let q = rows(fresh,"pending_bids").last!, wage = Int(q["minimum_weekly_wage_minor_units"]!.integer!) * 2
            let fee = Int(q["minimum_signing_fee_minor_units"]!.integer!), agent = Int(q["agent_fee_minor_units"]!.integer!) * 3
            let signed = try offer(fresh,key,wage,fee,agent), player = t.player(signed.world,key)!
            try t.check(player["club_key"] == signed.world.state["human_club_key"] && player["listed"] == .bool(false),"transfer registration changed")
            try t.check(player["contract"]?["weekly_wage_minor_units"] == .integer(Int64(wage)),"agreed wage retained")
            try t.check(rows(signed,"pending_bids").last?["status"] == .string("completed"),"deal completed")
            let costs = rows(signed,"ledger").suffix(3)
            try t.check(costs.map{$0["category"]!} == [.string("transfer-fee"),.string("signing-on-fee"),.string("agent-fee")],"actual fee ledger categories")
            try t.check(cash(signed) == cash(fresh) + costs.reduce(Int64(0)){$0 + $1["amount_minor_units"]!.integer!},"cash reconciles actual ledger")
            try t.check(player["transfer_history"]?.array?.last?["to_club"] == signed.world.state["clubs"]?.array?[Int(signed.world.state["human_club_key"]!.integer!)]["name"],"transfer history reaches new club")
            try t.expect(E.Failure.business("There is no accepted transfer awaiting contract terms."),"cannot sign completed deal again") { _ = try offer(signed,key,wage,fee,agent) }
        }
        try t.test("029 transfer covenant and insufficient all-in cash reject without caller mutation") {
            let (pending,key) = try bid(t,initial), q = rows(pending,"pending_bids").last!, before = pending.world
            let wage = Int(q["minimum_weekly_wage_minor_units"]!.integer!) * 2, fee = Int(q["minimum_signing_fee_minor_units"]!.integer!), agent = Int(q["agent_fee_minor_units"]!.integer!) * 3
            let covenant = try t.economy(t.patch(pending.world,["economy","base_wage_budget_minor_units"],.integer(0)))
            try t.expect(E.Failure.business("The chairman has blocked this signing because it would breach the club's wage covenant of 125% of the season's base wage budget."),"covenant") { _ = try offer(covenant,key,wage,fee,agent) }
            let poor = try t.economy(t.patch(pending.world,["economy","cash_minor_units"],.integer(0)))
            try t.expect(E.Failure.business("The club cannot afford the transfer, signing-on fee and agent fee together."),"all-in cash") { _ = try offer(poor,key,wage,fee,agent) }
            try t.check(pending.world == before && cash(poor) == 0,"late rejection publishes no debit or ownership change")
        }
        try t.test("029 free agent talks counter cancel reopen and sign new unique player") {
            let agent = rows(initial,"free_agents").first!, key = agent["free_agent_key"]!.string!
            let opened = try E.apply(state:initial,command:.negotiateFreeAgent(key:key))
            try t.expect(E.Failure.business("Contract talks with this free agent are already open."),"duplicate talks") { _ = try E.apply(state:opened,command:.negotiateFreeAgent(key:key)) }
            let rejected = try E.apply(state:opened,command:.offerFreeAgentContract(key:key,weeklyWage:0,years:2,signingFee:0,agentFee:0,promisedRole:"Squad player"))
            try t.check(rows(rejected,"free_agent_negotiations").last?["status"] == .string("contract_rejected"),"free agent rejected low terms")
            let reopened = try E.apply(state:rejected,command:.reopenFreeAgentContract(key:key))
            try t.check(rows(reopened,"free_agent_negotiations").last?["renegotiation_count"] == .integer(1),"free counter counted")
            let cancelled = try E.apply(state:reopened,command:.cancelFreeAgentContract(key:key))
            try t.check(rows(cancelled,"free_agent_negotiations").isEmpty,"cancelled free talks removed")
            let fresh = try E.apply(state:cancelled,command:.negotiateFreeAgent(key:key)), q = rows(fresh,"free_agent_negotiations").last!
            let signed = try E.apply(state:fresh,command:.offerFreeAgentContract(key:key,weeklyWage:Int(q["minimum_weekly_wage_minor_units"]!.integer!)*2,years:2,signingFee:Int(q["minimum_signing_fee_minor_units"]!.integer!),agentFee:Int(q["agent_fee_minor_units"]!.integer!)*3,promisedRole:"Squad player"))
            let beforeKeys = Set(fresh.world.state["players"]!.array!.map{$0["player_key"]!.integer!}), after = signed.world.state["players"]!.array!
            let new = after.filter{!beforeKeys.contains($0["player_key"]!.integer!)}
            try t.check(new.count == 1 && new[0]["name"] == agent["name"],"one new source agent player")
            try t.check(Set(after.map{$0["player_key"]!.integer!}).count == after.count,"no player-key collision")
            try t.check(!rows(signed,"free_agents").contains{$0["free_agent_key"] == .string(key)},"signed agent removed from pool")
            try t.check(rows(signed,"free_agent_negotiations").last?["status"] == .string("completed"),"free deal completed")
            try t.check(cash(signed) < cash(fresh) && cash(cancelled) == cash(initial),"only successful signing spends")
        }
        try t.test("029 free agent compensation paid only on completed signing and poor caller unchanged") {
            let baseAgent = rows(initial,"free_agents")[0]
            let w = try t.patch(initial.world,["economy","free_agents","0","compensation_minor_units"],.integer(1234567))
            let opened = try E.apply(state:t.economy(w),command:.negotiateFreeAgent(key:baseAgent["free_agent_key"]!.string!)), key = baseAgent["free_agent_key"]!.string!, q = rows(opened,"free_agent_negotiations").last!
            let wage = Int(q["minimum_weekly_wage_minor_units"]!.integer!)*2, fee = Int(q["minimum_signing_fee_minor_units"]!.integer!), agent = Int(q["agent_fee_minor_units"]!.integer!)*3
            let poor = try t.economy(t.patch(opened.world,["economy","cash_minor_units"],.integer(0)))
            try t.expect(E.Failure.business("The club cannot afford the compensation, signing-on fee and agent fee together."),"free agent all-in cash") { _ = try E.apply(state:poor,command:.offerFreeAgentContract(key:key,weeklyWage:wage,years:2,signingFee:fee,agentFee:agent,promisedRole:"Squad player")) }
            try t.check(rows(poor,"free_agents").contains{$0["free_agent_key"] == .string(key)},"unaffordable agent remains available")
            let signed = try E.apply(state:opened,command:.offerFreeAgentContract(key:key,weeklyWage:wage,years:2,signingFee:fee,agentFee:agent,promisedRole:"Squad player"))
            let entries = Array(rows(signed,"ledger").suffix(3))
            try t.check(entries.map{$0["category"]!} == [.string("release-compensation"),.string("signing-on-fee"),.string("agent-fee")],"actual compensation ledger")
            try t.check(entries[0]["amount_minor_units"] == .integer(-1234567),"exact explicit compensation")
            try t.check(cash(signed) == cash(opened)+entries.reduce(Int64(0)){$0+$1["amount_minor_units"]!.integer!},"all free-agent charges reconcile")
        }
        try t.test("029 nonexpired general renewal pays exact fee preserves clocks and clears alerts") {
            let own = initial.world.state["players"]!.array!.first{$0["club_key"] == initial.world.state["human_club_key"] && $0["age"]!.integer! >= 18}!, key = Int(own["player_key"]!.integer!)
            let index = initial.world.state["players"]!.array!.firstIndex{$0["player_key"] == own["player_key"]}!
            // Still active, but within its last contract year: this exercises a real nonzero renewal fee.
            let w = try t.patch(initial.world,["players",String(index),"contract","expires_tick"],.integer(initial.world.state["calendar"]!["contract_tick"]!.integer!+20)), active = try t.economy(w)
            let player = t.player(w,key)!, s = LocalEconomyState(root:w.state.object!)
            let wage = LocalContractDecisions.renewalDemand(s,player:player.object!), fee = LocalContractDecisions.renewalSigningFee(s,player:player.object!)
            try t.check(fee > 0,"input actually requires signing fee")
            let agreed = try E.applyContractDecision(state:active,decision:.renew(playerKey:key,weeklyWage:wage,years:2,signingFee:fee))
            try t.check(t.player(agreed.world,key)?["contract"]?["renewal_status"] == .string("agreed"),"ordinary not-expired renewal accepted")
            try t.check(cash(agreed) == cash(active)-Int64(fee),"one exact signing fee")
            // Source renewal clears/materializes expired alerts; it must not change any other calendar field.
            var beforeCalendar = w.state["calendar"]!.object!, afterCalendar = agreed.world.state["calendar"]!.object!
            try t.check(beforeCalendar["expired_contracts"] == nil,"generated active-contract input has no expired-alert field")
            beforeCalendar.removeValue(forKey:"expired_contracts"); afterCalendar.removeValue(forKey:"expired_contracts")
            try t.check(afterCalendar == beforeCalendar,"renewal preserves every non-alert calendar field")
            try t.check(agreed.world.state["calendar"]?["expired_contracts"] == .array([]),"source cleanup materializes empty expired alerts")
            try t.check(t.player(agreed.world,key)?["contract"]?["expires_tick"] != player["contract"]?["expires_tick"],"new expiry written")
            let poor = try t.economy(t.patch(w,["economy","transfer_budget_minor_units"],.integer(0)))
            try t.expect(E.Failure.business("The club does not have enough available transfer funds to pay the signing-on fee."),"renewal fee funds") { _ = try E.applyContractDecision(state:poor,decision:.renew(playerKey:key,weeklyWage:wage,years:2,signingFee:fee)) }
            try t.check(cash(poor) == cash(active),"failed renewal leaves input cash")
        }
        try budgetAndHistory(t,initial)
    }
    static func budgetAndHistory(_ t:BackendDomainTestSupport,_ initial:LocalEconomyCommandState)throws {
        try t.test("029 bidirectional allocations conserve cash and retain last twenty entries") {
            var state = initial
            for _ in 0..<11 {
                state = try E.apply(state:state,command:.allocateBudget(direction:.transferToWage,weeklyAmount:100))
                state = try E.apply(state:state,command:.allocateBudget(direction:.wageToTransfer,weeklyAmount:100))
            }
            try t.check(state.world.state["economy"]?["wage_budget_minor_units"] == initial.world.state["economy"]?["wage_budget_minor_units"],"roundtrip wage budget")
            try t.check(state.world.state["economy"]?["transfer_budget_minor_units"] == initial.world.state["economy"]?["transfer_budget_minor_units"],"roundtrip transfer budget")
            try t.check(cash(state) == cash(initial),"allocation never spends cash")
            try t.check(rows(state,"budget_allocations").count == 20,"old allocations capped")
            try t.check(rows(state,"budget_allocations").first?["direction"] == .string("transfer-to-wage"),"retained suffix order")
        }
        try t.test("029 wage shortfall reallocation fixes review without cash debit") {
            let payroll = LocalMarketViewRules.payroll(LocalEconomyState(root:initial.world.state.object!),club:Int(initial.world.state["human_club_key"]!.integer!))
            let short = try t.economy(t.patch(initial.world,["economy","wage_budget_minor_units"],.integer(Int64(payroll-100))))
            let fixed = try E.apply(state:short,command:.reallocateWageBudget)
            try t.check(fixed.world.state["economy"]?["wage_budget_minor_units"] == .integer(Int64(payroll)),"actual payroll funded")
            try t.check(fixed.world.state["economy"]?["budget_review"]?["status"] == .string("within-budget"),"review repaired")
            try t.check(cash(fixed) == cash(short),"cash not debited for budget allocation")
            try t.expect(E.Failure.business("The club is not currently over its wage budget."),"repeat no longer eligible") { _ = try E.apply(state:fixed,command:.reallocateWageBudget) }
        }
        try t.test("029 allocation covenant payroll floor and unfunded reallocation are typed and pure") {
            try t.expect(E.Failure.business("The wage budget cannot exceed 125% of the season's base wage budget."),"seasonal allocation ceiling") { _ = try E.apply(state:initial,command:.allocateBudget(direction:.transferToWage,weeklyAmount:1_000_000_000)) }
            try t.expect(E.Failure.business("The wage budget cannot be reduced below the club's current weekly payroll."),"payroll floor") { _ = try E.apply(state:initial,command:.allocateBudget(direction:.wageToTransfer,weeklyAmount:1_000_000_000)) }
            let payroll = LocalMarketViewRules.payroll(LocalEconomyState(root:initial.world.state.object!),club:Int(initial.world.state["human_club_key"]!.integer!))
            var w = try t.patch(initial.world,["economy","wage_budget_minor_units"],.integer(Int64(payroll-100)))
            w = try t.patch(w,["economy","transfer_budget_minor_units"],.integer(0))
            let unfunded = try t.economy(w)
            try t.expect(E.Failure.business("The remaining transfer budget cannot cover the wage shortfall for the rest of the season."),"unfunded repair") { _ = try E.apply(state:unfunded,command:.reallocateWageBudget) }
            try t.check(unfunded.world == w,"failed budget repair caller unchanged")
        }
        try t.test("029 rejection reinserts colliding key and retains insertion suffix not lexical keys") {
            let (own,buyer) = try salePair(initial), key = own["player_key"]!.integer!, human = initial.world.state["human_club_key"]!.integer!
            let collision = "\(human)-\(key)", order = [collision] + (0..<100).map{"history-\(100-$0)"}
            let history = Dictionary(uniqueKeysWithValues:order.enumerated().map{($0.element,V.object(["sentinel":.integer(Int64($0.offset))]))})
            let offer:V = .object(["offer_key":.string("reject-input"),"status":.string("pending"),"player_key":.integer(key),"amount_minor_units":.integer(123456),"club_key":.integer(buyer)])
            var w = try t.patch(initial.world,["economy","rejected_offers"],.object(history)); w = try t.patch(w,["economy","incoming_offers"],.array([offer]))
            let input = try t.economy(w,order:order), result = try E.apply(state:input,command:.rejectOffer(key:"reject-input"))
            try t.check(result.rejectedOfferOrder == Array(order.dropFirst(2)) + [collision],"old collision removed, new collision last, oldest other row evicted")
            try t.check(result.world.state["economy"]?["rejected_offers"]?[collision]?["amount_minor_units"] == .integer(123456),"collision payload replaced")
            try t.check(result.world.state["economy"]?["rejected_offers"]?[order[2]] == history[order[2]],"retained row byte-value unchanged")
            try t.check(rows(result,"incoming_offers").isEmpty && input.world == w,"rejection removes offer only from returned world")
        }
        try t.test("029 accepted incoming sale credits exact offer and removes squad ownership") {
            let (own,buyer) = try salePair(initial), key = Int(own["player_key"]!.integer!)
            let offer:V = .object(["offer_key":.string("sale-input"),"status":.string("pending"),"player_key":.integer(Int64(key)),"club_key":.integer(buyer),"amount_minor_units":.integer(7654321)])
            let input = try t.economy(t.patch(initial.world,["economy","incoming_offers"],.array([offer]))), sold = try E.apply(state:input,command:.acceptOffer(key:"sale-input"))
            try t.check(cash(sold) == cash(input)+7654321,"sale proceeds credited once")
            try t.check(t.player(sold.world,key)?["club_key"] == .integer(buyer) && t.player(sold.world,key)?["squad_status"] == nil,"sold player leaves managed squad")
            try t.expect(E.Failure.business("That offer is no longer available."),"duplicate sale") { _ = try E.apply(state:sold,command:.acceptOffer(key:"sale-input")) }
        }
        try t.test("029 overdraft tick exposes actual embargo and chairman-sale ledger without altering caller") {
            let (player,buyer) = try salePair(initial)
            let offer:V = .object(["offer_key":.string("overdraft-input"),"status":.string("pending"),"player_key":player["player_key"]!,"club_key":.integer(buyer),"amount_minor_units":.integer(1234567)])
            var w = try t.patch(initial.world,["economy","cash_minor_units"],.integer(-900_000_000_000))
            w = try t.patch(w,["economy","incoming_offers"],.array([offer]))
            let poor = try t.economy(w), before = poor.world
            let result = try E.apply(state:poor,command:.marketTick)
            try t.check(result.world.state["economy"]?["embargo"] == .bool(true),"remaining deep overdraft embargo")
            try t.check(result.world.state["economy"]?["overdraft_review"]?["active"] == .bool(true),"overdraft warning active")
            try t.check(rows(result,"ledger").contains{$0["category"] == .string("chairman-player-sale")},"actual intervention sale recorded")
            try t.check(poor.world == before,"tick caller unchanged")
        }
    }
}
