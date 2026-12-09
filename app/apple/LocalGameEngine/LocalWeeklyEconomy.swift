import Foundation

internal typealias LocalEconomyObject = [String:LocalJSONValue]
internal struct LocalEconomyState {
    private var storage: LocalEconomyObject
    var players: [LocalEconomyObject]
    var economy: LocalEconomyObject
    let clubs: [LocalEconomyObject]
    init(root: LocalEconomyObject) {
        storage = root; players = root["players"]!.array!.map { $0.object! }; clubs = root["clubs"]!.array!.map { $0.object! }; economy = root["economy"]?.object ?? [:]
    }
    var root: LocalEconomyObject {
        get { var value = storage; value["players"] = .array(players.map(LocalJSONValue.object)); if storage["economy"] != nil || !economy.isEmpty { value["economy"] = .object(economy) }; return value }
        set { storage = newValue; players = newValue["players"]!.array!.map { $0.object! }; economy = newValue["economy"]?.object ?? [:] }
    }
    var human: Int { storage.matchInt("human_club_key") }
    var seed: Int64 { storage["base_seed"]?.integer ?? 1 }
    var tick: Int { economy.matchInt("market_tick") }
    var calendar: LocalEconomyObject { storage["calendar"]?.object ?? [:] }
    var tables: LocalJSONValue? { storage["tables"] }
    var statistics: LocalJSONValue? { storage["season_statistics"] }
    var reports: [LocalJSONValue] { storage["match_reports"]?.array ?? [] }
    var managedMatches: Int { storage.matchInt("managed_matches_played") }
    var board: LocalEconomyObject {
        get { storage["living"]?["board"]?.object ?? [:] }
        set { var living = storage["living"]?.object ?? [:]; living["board"] = .object(newValue); storage["living"] = .object(living) }
    }
    func playerIndex(_ key: Int) throws -> Int {
        guard let index = players.firstIndex(where:{$0.matchInt("player_key") == key}) else { throw LocalWeeklyEconomy.Failure.playerMissing }; return index
    }
    mutating func appendLedger(category: String, amount: Int, balance: Int, description: String, truncate: Bool = true) {
        var rows = economy["ledger"]?.array ?? []
        rows.append(.object(["tick":.integer(Int64(tick)),"category":.string(category),"amount_minor_units":.integer(Int64(amount)),"balance_minor_units":.integer(Int64(balance)),"description":.string(description)]))
        economy["ledger"] = .array(truncate ? Array(rows.suffix(260)) : rows)
    }
    mutating func post(_ category: String, _ amount: Int, _ description: String) {
        let cash = economy.matchInt("cash_minor_units")+amount; economy["cash_minor_units"] = .integer(Int64(cash))
        appendLedger(category:category,amount:amount,balance:cash,description:description)
    }
    static func history(_ value: LocalJSONValue?) -> [LocalJSONValue] { (value?.array ?? []).filter { $0.object != nil || $0.array != nil } }
    static func indexed(_ value: LocalJSONValue?, _ key: Int) -> LocalJSONValue? {
        if let rows = value?.array { return rows.indices.contains(key) ? rows[key] : nil }; return value?.object?[String(key)]
    }
    mutating func recordTransfer(key: Int, from: String, to: String, amount: Int, forced: Bool = false, managerInvolved: Bool = true) throws {
        let index = try playerIndex(key), player = players[index]
        let entry: LocalJSONValue = .object(["player_key":.integer(Int64(key)),"player_name":player["name"]!,"from_club":.string(from),"to_club":.string(to),"amount_minor_units":.integer(Int64(amount)),"season":.integer(Int64(calendar.matchInt("season"))),"week":.integer(Int64(calendar.matchInt("week"))),"tick":.integer(Int64(tick)),"forced":.bool(forced)])
        players[index]["transfer_history"] = .array(Self.history(player["transfer_history"])+[entry])
        if managerInvolved {
            economy["transfer_history"] = .array(Self.history(economy["transfer_history"])+[entry])
            if let reputation = storage["living"]?["manager"]?["reputation"], reputation != .null {
                var living = storage["living"]!.object!, manager = living["manager"]!.object!
                manager["transfer_history"] = .array(Self.history(manager["transfer_history"])+[entry]); living["manager"] = .object(manager); storage["living"] = .object(living)
            }
        }
    }
}
internal extension Dictionary where Key == String, Value == LocalJSONValue {
    mutating func economyDefault(_ key: String, _ value: LocalJSONValue) { if self[key] == nil || self[key] == .null { self[key] = value } }
}

/// Actual pure EconomyService.processWeeklyTick. Persistence/once-only admission is a separate boundary.
public enum LocalWeeklyEconomy {
    public enum Failure: Error { case malformedWorld, playerMissing, unavailableOffer, wrongClub, youthSale }
    public static func processWeeklyTick(world: inout LocalWorldState) throws -> LocalJSONValue {
        guard let root = world.state.object, let players = root["players"]?.array, let clubs = root["clubs"]?.array,
              players.allSatisfy({$0.object != nil}), clubs.allSatisfy({$0.object != nil}),
              let human = root["human_club_key"]?.integer, human >= 0, human < clubs.count else { throw Failure.malformedWorld }
        var state = LocalEconomyState(root:root)
        try ensure(&state)
        let opening = state.economy.matchInt("cash_minor_units")
        try tick(&state)
        let economy = state.economy, review = economy["budget_review"]?.object ?? [:], overdraft = economy["overdraft_review"]?.object ?? [:]
        let warning: LocalJSONValue = overdraft.matchBool("active") ? .string(overdraft.matchString("warning")) : review.matchInt("wage_overage_minor_units") > 0 ? LocalJSONValue.string(review.matchString("warning")) : .null
        let result: LocalJSONValue = .object(["opening_balance":.integer(Int64(opening)),"closing_balance":.integer(Int64(economy.matchInt("cash_minor_units"))),"market_tick":.integer(Int64(state.tick)),"entries":.array((economy["ledger"]?.array ?? []).filter { $0["tick"]?.integer == Int64(state.tick) }),"transfer_budget_minor_units":.integer(Int64(economy.matchInt("transfer_budget_minor_units"))),"wage_budget_minor_units":.integer(Int64(economy.matchInt("wage_budget_minor_units"))),"weekly_payroll_minor_units":.integer(Int64(review.matchInt("weekly_payroll_minor_units"))),"wage_variance_minor_units":.integer(Int64(economy.matchInt("wage_budget_minor_units")-review.matchInt("weekly_payroll_minor_units"))),"chairman_warning":warning,"computer_transfers":economy["computer_transfers"]!])
        world = try LocalWorldState(state:.object(state.root)); return result
    }
    internal static func ensure(_ state: inout LocalEconomyState) throws {
        let ensured = try LocalContractClock.ensure(LocalWorldState(state:.object(state.root))); state.root = ensured.state.object!
        for index in state.players.indices {
            var p = state.players[index], c = p["contract"]?.object ?? [:]
            p["transfer_history"] = .array(LocalEconomyState.history(p["transfer_history"]))
            if p.matchInt("age") < 18 { c["weekly_wage_minor_units"] = .integer(25000); c["youth_contract"] = .bool(true) }
            else { c.economyDefault("weekly_wage_minor_units",.integer(Int64(LocalWorldPlayers.wage(p.matchInt("ability"),p.matchInt("age"),p.matchString("skill",default:LocalWorldPlayers.skill(p.matchInt("ability"))))))) }
            c.economyDefault("promised_role",.string(p.matchInt("player_key")%20 < 11 ? "First team" : "Squad player")); c.economyDefault("renewal_cooldown_until_tick",.null)
            p["contract"] = .object(c); p.economyDefault("listed",.bool(p.matchInt("club_key") != state.human && p.matchInt("player_key")%7 == 0))
            if p.matchInt("age") < 18 { p["listed"] = .bool(false) }
            p.economyDefault("last_transfer_tick",.null); state.players[index] = p
        }
        if state.root["economy"] != nil && state.root["economy"] != .null {
            upgrade(&state)
            state.economy.economyDefault("base_wage_budget_minor_units",.integer(Int64(state.economy.matchInt("wage_budget_minor_units"))))
            state.economy.economyDefault("budget_allocations",.array([]))
            state.economy["overdraft_limit_minor_units"] = .integer(Int64(try LocalClubFinance.limit(state,club:state.human)))
            state.economy.economyDefault("overdraft_review",.object(["active":.bool(false),"listed_player_count":.integer(0),"warning":.null]))
            try LocalClubFinance.ensureSupport(&state)
            state.economy["transfer_history"] = .array(LocalEconomyState.history(state.economy["transfer_history"]).map { row in var entry = row.object ?? [:]; if entry["player_key"] == nil { entry["player_key"] = .integer(-1) }; if entry["season"] == nil { entry["season"] = .integer(Int64(state.calendar.matchInt("season"))) }; if entry["week"] == nil { entry["week"] = .integer(Int64(max(1,entry.matchInt("tick",default:1)))) }; if entry["forced"] == nil { entry["forced"] = .bool(false) }; return .object(entry) })
            state.economy.economyDefault("free_agent_negotiations",.array([])); state.economy.economyDefault("last_interest_report",.null); state.economy.economyDefault("computer_transfers",.array([]))
            state.economy.economyDefault("budget_review",.object(["season":.integer(Int64(state.calendar.matchInt("season"))),"weekly_payroll_minor_units":.integer(0),"wage_overage_minor_units":.integer(0),"over_budget_weeks":.integer(0),"board_confidence_change":.integer(0),"status":.string("within-budget"),"warning":.null]))
            var review = state.economy["budget_review"]!.object!
            if ["preseason-weeks","pre-season"].contains(state.calendar.matchString("stage")) && review.matchInt("season") == state.calendar.matchInt("season") && review["transfer_allocation_funded"] == nil {
                let allocation = LocalClubFinance.allocate(&state,proposed:state.economy.matchInt("transfer_budget_minor_units"))
                review["transfer_allocation_funded"] = .bool(true); review["transfer_allocation_decision"] = allocation["decision"]; review["proposed_transfer_budget_minor_units"] = allocation["proposed_budget_minor_units"]; review["chairman_cash_input_minor_units"] = allocation["chairman_cash_input_minor_units"]
            }
            state.economy["budget_review"] = .object(review); prune(&state); return
        }
        state.economy = ["financial_model_version":.integer(2),"cash_minor_units":.integer(5000000000),"transfer_budget_minor_units":.integer(3000000000),"base_wage_budget_minor_units":.integer(50000000),"wage_budget_minor_units":.integer(50000000),"overdraft_limit_minor_units":.integer(Int64(try LocalClubFinance.limit(state,club:state.human))),"embargo":.bool(false),"overdraft_review":.object(["active":.bool(false),"listed_player_count":.integer(0),"warning":.null]),"registration_limit":.integer(25),"squad_limit":.integer(35),"market_tick":.integer(0),"pending_bids":.array([]),"free_agent_negotiations":.array([]),"incoming_offers":.array([.object(["offer_key":.string("opening-offer"),"player_key":.integer(19),"club_key":.integer(1),"amount_minor_units":.integer(360000000),"status":.string("pending")])]),"free_agents":.array([.object(["free_agent_key":.string("fa-1"),"name":.string("Jamie Mercer"),"position":.string("Centre midfield"),"age":.integer(25),"country":.string("England"),"skill":.string("Good"),"ability":.integer(142),"former_club_reputation":.string("National"),"weekly_wage_minor_units":.integer(1250000),"compensation_minor_units":.integer(0)])]),"ledger":.array([.object(["tick":.integer(0),"category":.string("opening-balance"),"amount_minor_units":.integer(2500000000),"balance_minor_units":.integer(2500000000),"description":.string("Opening club balance")])]),"transfer_history":.array([]),"computer_transfers":.array([])]
        try LocalClubFinance.ensureSupport(&state)
    }
    private static func upgrade(_ state: inout LocalEconomyState) {
        if state.economy.matchInt("financial_model_version",default:1) >= 2 { return }
        let adjustment = max(0,state.economy.matchInt("cash_minor_units")); state.economy["cash_minor_units"] = .integer(Int64(state.economy.matchInt("cash_minor_units")+adjustment)); state.economy["transfer_budget_minor_units"] = .integer(Int64(state.economy.matchInt("transfer_budget_minor_units")*2))
        for field in ["incoming_offers","pending_bids","free_agents"] {
            guard let rows = state.economy[field]?.array else { continue }
            state.economy[field] = .array(rows.map { value in var row = value.object!; if field == "pending_bids" && !["pending","contract_pending","contract_rejected"].contains(row.matchString("status")) { return value }; let amount = field == "free_agents" ? "compensation_minor_units" : "amount_minor_units"; row[amount] = .integer(Int64(row.matchInt(amount)*2)); if field == "pending_bids", let fee = row["agent_fee_minor_units"]?.integer { row["agent_fee_minor_units"] = .integer(fee*2) }; return .object(row) })
        }
        if adjustment > 0 { state.appendLedger(category:"market-revaluation",amount:adjustment,balance:state.economy.matchInt("cash_minor_units"),description:"Club cash adjusted for the revised transfer market") }
        state.economy["financial_model_version"] = .integer(2)
    }
    private static func prune(_ state: inout LocalEconomyState) {
        let owned = Dictionary(uniqueKeysWithValues:state.players.filter { $0.matchInt("club_key") == state.human && $0.matchInt("age") >= 18 }.map { ($0.matchInt("player_key"),$0) })
        state.economy["incoming_offers"] = .array((state.economy["incoming_offers"]?.array ?? []).filter { value in let offer = value.object!; guard offer.matchString("status",default:"pending") == "pending", let player = owned[offer.matchInt("player_key",default:-1)], state.clubs.indices.contains(offer.matchInt("club_key",default:-1)) else { return false }; return LocalTransferPricing.willConsider(state,player:player,buyer:offer.matchInt("club_key")) })
    }
    internal static func tick(_ state: inout LocalEconomyState) throws {
        state.economy["market_tick"] = .integer(Int64(state.tick+1))
        for index in state.players.indices {
            var p = state.players[index], c = p["contract"]!.object!
            if c.matchString("renewal_status") == "failed" && c.matchInt("renewal_cooldown_until_tick",default:Int.max) <= state.tick { c["renewal_status"] = .string("available"); c["renewal_attempts"] = .integer(0); c["renewal_cooldown_until_tick"] = .null; c.removeValue(forKey:"renewal_minimum_wage_minor_units"); p["contract"] = .object(c); state.players[index] = p }
        }
        for field in ["pending_bids","free_agent_negotiations"] { state.economy[field] = .array((state.economy[field]?.array ?? []).filter { $0["status"]?.string != "completed" || state.tick-($0["resolved_tick"]?.integer.map(Int.init) ?? 0) < 1 }) }
        prune(&state)
        let wages = state.players.filter { $0.matchInt("club_key") == state.human }.reduce(0) { $0+($1["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units") }
        try enforceWages(&state,payroll:wages)
        state.post("wages",-wages,"Weekly player wages")
        let club = state.clubs[state.human], division = club.matchString("division")
        state.post("gate-and-commercial",max(0,club.matchInt("stadium_capacity"))*600,"Matchday and commercial income")
        state.post("television-income",["Euro Super League":165000000,"Premier League":90000000,"Championship":45000000,"League One":30000000,"League Two":24000000][division] ?? 12000000,division+" television distribution")
        state.post("operating-costs",-18000000,"Weekly operating costs")
        if state.tick%4 == 0 { let interest = LocalClubFinance.interest(state.economy.matchInt("cash_minor_units")); if interest > 0 { state.post("overdraft-interest",-interest,"Monthly overdraft interest at 1.5%") } }
        let contribution = try LocalClubFinance.contribution(&state)
        if contribution > 0 { state.post("chairman-contribution",contribution,(state.board["chairman_profile"]?.object ?? [:]).matchString("chairman_name",default:"The chairman")+" made a contribution to stabilise the club finances") }
        try enforceOverdraft(&state)
        let transfers = try LocalComputerTransferMarket.process(&state)
        for transfer in transfers { try state.recordTransfer(key:transfer.matchInt("player_key"),from:transfer.matchString("from_club"),to:transfer.matchString("to_club"),amount:transfer.matchInt("amount_minor_units"),managerInvolved:false) }
        state.economy["computer_transfers"] = .array(transfers.map { .object(["player_name":$0["player_name"]!,"position":$0["position"]!,"from_club":$0["from_club"]!,"to_club":$0["to_club"]!]) })
        if (state.economy["incoming_offers"]?.array?.count ?? 0) < 10, let offer = try LocalIncomingTransferInterest.generate(&state) { var rows = state.economy["incoming_offers"]!.array!; rows.append(.object(offer)); state.economy["incoming_offers"] = .array(rows) }
        try enforceOverdraft(&state)
    }
    internal static func enforceWages(_ state: inout LocalEconomyState, payroll: Int) throws {
        var review = state.economy["budget_review"]?.object ?? [:]
        let overage = max(0,payroll-state.economy.matchInt("wage_budget_minor_units"))
        review["weekly_payroll_minor_units"] = .integer(Int64(payroll)); review["wage_overage_minor_units"] = .integer(Int64(overage))
        if overage == 0 { review["status"] = .string("within-budget"); review["over_budget_weeks"] = .integer(0); review["board_confidence_change"] = .integer(0); review["warning"] = .null; state.economy["budget_review"] = .object(review); return }
        let listed = state.players.filter { $0.matchInt("club_key") == state.human && $0.matchBool("listed") }
        review["over_budget_weeks"] = .integer(Int64(review.matchInt("over_budget_weeks")+1))
        let patience = max(0,min(100,(state.board["chairman_profile"]?.object ?? [:]).matchInt("patience",default:55))), severity = min(100,overage*100/max(1,state.economy.matchInt("wage_budget_minor_units")))
        var loss = max(1,Int(ceil(Double((1+severity/25)*(140-patience))/100)))
        if !listed.isEmpty { loss = max(1,(loss+1)/2) }
        state.board["confidence"] = .integer(Int64(max(0,state.board.matchInt("confidence")-loss))); review["board_confidence_change"] = .integer(Int64(-loss))
        if !listed.isEmpty { review["status"] = .string("players-listed"); review["warning"] = .string("The wage bill remains over budget. The chairman is waiting for listed players to be sold."); state.economy["budget_review"] = .object(review); return }
        let deadline = 2+patience/25
        if review.matchInt("over_budget_weeks") < deadline { review["status"] = .string("action-required"); review["warning"] = .string("The chairman has ordered wage reductions. Transfer list players within \(deadline) weeks or the board may force a sale."); state.economy["budget_review"] = .object(review); return }
        let candidates = state.players.enumerated().filter { $0.element.matchInt("club_key") == state.human && $0.element.matchString("position") != "Goalkeeper" }.sorted { left,right in let l = (left.element["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units"), r = (right.element["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units"); if l != r { return l > r }; if left.element.matchInt("ability") != right.element.matchInt("ability") { return left.element.matchInt("ability") > right.element.matchInt("ability") }; return left.offset < right.offset }
        if candidates.count <= 10 { state.economy["budget_review"] = .object(review); return }
        let sold = candidates[0].element, index = try state.playerIndex(sold.matchInt("player_key")); var buyer = 1+(sold.matchInt("player_key")+state.tick)%max(1,state.clubs.count-1)
        if buyer == state.human { buyer = (buyer+1)%state.clubs.count }
        let fee = LocalTransferPricing.valuation(sold)*9/10
        state.players[index]["club_key"] = .integer(Int64(buyer)); state.players[index].removeValue(forKey:"squad_status"); state.players[index]["listed"] = .bool(false); state.players[index]["last_transfer_tick"] = .integer(Int64(state.tick))
        state.post("forced-player-sale",fee,"Chairman sold "+sold.matchString("name")+" to reduce the wage bill"); state.economy["transfer_budget_minor_units"] = .integer(Int64(state.economy.matchInt("transfer_budget_minor_units")+fee))
        try state.recordTransfer(key:sold.matchInt("player_key"),from:state.clubs[state.human].matchString("name"),to:state.clubs[buyer].matchString("name"),amount:fee,forced:true)
        review["status"] = .string("forced-sale"); review["over_budget_weeks"] = .integer(0); review["warning"] = .string("The chairman intervened and sold "+sold.matchString("name")+" because no players were transfer listed."); state.economy["budget_review"] = .object(review)
    }
    private static func enforceOverdraft(_ state: inout LocalEconomyState) throws {
        let limit = state.economy.matchInt("overdraft_limit_minor_units")
        if state.economy.matchInt("cash_minor_units") >= -limit { state.economy["embargo"] = .bool(false); state.economy["overdraft_review"] = .object(["active":.bool(false),"listed_player_count":.integer(0),"warning":.null]); return }
        var listed = 0
        for index in state.players.indices where state.players[index].matchInt("club_key") == state.human && state.players[index].matchInt("age") >= 18 { state.players[index]["listed"] = .bool(true); listed += 1 }
        state.economy["embargo"] = .bool(true); state.economy["overdraft_review"] = .object(["active":.bool(true),"listed_player_count":.integer(Int64(listed)),"warning":.string("The overdraft limit has been breached. The chairman has transfer listed every eligible senior player and will accept offers until the club is back within its facility.")])
        let keys = (state.economy["incoming_offers"]?.array ?? []).filter { ($0["status"]?.string ?? "pending") == "pending" }.map { $0["offer_key"]!.string! }
        for key in keys { if state.economy.matchInt("cash_minor_units") >= -limit { break }; try acceptChairmanOffer(&state,key:key) }
        if state.economy.matchInt("cash_minor_units") >= -limit { state.economy["embargo"] = .bool(false); var review = state.economy["overdraft_review"]!.object!; review["active"] = .bool(false); review["warning"] = .null; state.economy["overdraft_review"] = .object(review) }
    }
    private static func acceptChairmanOffer(_ state: inout LocalEconomyState, key: String) throws {
        var offers = state.economy["incoming_offers"]!.array!
        guard let offerIndex = offers.firstIndex(where:{$0["offer_key"]?.string == key}), let offer = offers[offerIndex].object, offer.matchString("status") == "pending" else { throw Failure.unavailableOffer }
        let index = try state.playerIndex(offer.matchInt("player_key")), player = state.players[index]
        guard player.matchInt("club_key") == state.human else { throw Failure.wrongClub }; guard player.matchInt("age") >= 18 else { throw Failure.youthSale }
        state.players[index]["club_key"] = offer["club_key"]; state.players[index].removeValue(forKey:"squad_status"); state.players[index]["listed"] = .bool(false); state.players[index]["last_transfer_tick"] = .integer(Int64(state.tick))
        let amount = offer.matchInt("amount_minor_units")
        state.post("chairman-player-sale",amount,"Chairman accepted an offer for "+player.matchString("name")); state.economy["transfer_budget_minor_units"] = .integer(Int64(state.economy.matchInt("transfer_budget_minor_units")+amount))
        try state.recordTransfer(key:player.matchInt("player_key"),from:state.clubs[state.human].matchString("name"),to:state.clubs[offer.matchInt("club_key")].matchString("name"),amount:amount,forced:true)
        offers.remove(at:offerIndex); state.economy["incoming_offers"] = .array(offers)
    }
}
