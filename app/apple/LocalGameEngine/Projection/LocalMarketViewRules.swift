import Foundation
import CryptoKit

internal enum LocalMarketViewRules {
    static func reserved(_ state: LocalEconomyState) -> Int { LocalPublicViews.values(state.economy["pending_bids"]).compactMap(\.object).filter{["pending","contract_pending"].contains($0.matchString("status"))}.reduce(0){$0+$1.matchInt("amount_minor_units")} }
    static func payroll(_ state: LocalEconomyState, club: Int) -> Int { state.players.filter{$0.matchInt("club_key") == club}.reduce(0){$0+($1["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units")} }
    static func budget(_ s: LocalEconomyState) -> LocalJSONValue {
        let wage = s.economy.matchInt("wage_budget_minor_units"), base = max(0,s.economy.matchInt("base_wage_budget_minor_units",default:wage)), maximum = base*125/100, headroom = max(0,maximum-wage), weeks = max(1,53-s.calendar.matchInt("week",default:1)), transfer = max(0,s.economy.matchInt("transfer_budget_minor_units")-reserved(s)), wages = payroll(s,club:s.human)
        return .object(["weeks_remaining":.integer(Int64(weeks)),"weekly_payroll_minor_units":.integer(Int64(wages)),"base_wage_budget_minor_units":.integer(Int64(base)),"maximum_wage_budget_minor_units":.integer(Int64(maximum)),"seasonal_wage_budget_headroom_minor_units":.integer(Int64(headroom)),"max_transfer_to_wage_weekly_minor_units":.integer(Int64(min(headroom,transfer/weeks))),"max_wage_to_transfer_weekly_minor_units":.integer(Int64(max(0,wage-wages)))])
    }
    static func reallocation(_ s: LocalEconomyState) -> LocalJSONValue {
        let wage = s.economy.matchInt("wage_budget_minor_units"), shortfall = max(0,payroll(s,club:s.human)-wage), weeks = max(1,53-s.calendar.matchInt("week",default:1)), cost = shortfall*weeks, available = max(0,s.economy.matchInt("transfer_budget_minor_units")-reserved(s)), maximum = max(0,s.economy.matchInt("base_wage_budget_minor_units",default:wage))*125/100
        return .object(["eligible":.bool(shortfall > 0),"affordable":.bool(shortfall > 0 && cost <= available),"within_seasonal_limit":.bool(wage+shortfall <= maximum),"weekly_shortfall_minor_units":.integer(Int64(shortfall)),"weeks_remaining":.integer(Int64(weeks)),"cost_minor_units":.integer(Int64(cost))])
    }
    static func concern(_ s: LocalEconomyState, ability: Int, other: String) -> Bool {
        let order = ["Minnow","Obscure","Local","Regional","National","Continental","World"]
        guard let own = order.firstIndex(of:s.clubs[s.human].matchString("reputation")), let selling = order.firstIndex(of:other) else { return false }
        let gap = selling-own; return gap >= 2 && ability >= 140 || gap == 1 && ability >= 180
    }
    static func transferRestriction(_ s: LocalEconomyState, player: LocalEconomyObject) -> String? {
        if player.matchInt("age") < 18 { return "Players under 18 are not eligible for transfer bids." }
        if s.economy.matchBool("embargo") || player.matchInt("club_key") == s.human { return "This bid is not permitted." }
        if refuses(s,player:player) { return "This player will not sign for you." }; return nil
    }
    static func freeRestriction(_ s: LocalEconomyState, player: LocalEconomyObject) -> String? {
        if player.matchInt("age") < 18 { return "Players under 18 can only join on youth terms after a reserve-squad trial." }
        let best = s.players.filter{$0.matchInt("club_key") == s.human}.map{$0.matchInt("ability")}.max() ?? 0
        return player.matchInt("age") < 28 && player.matchInt("ability") > best ? "A free agent under 28 will not join as the highest-ability player in your squad." : nil
    }
    private static func refuses(_ s: LocalEconomyState, player: LocalEconomyObject) -> Bool {
        let own = s.clubs[s.human], selling = s.clubs[player.matchInt("club_key")], ownName = own.matchString("source_name",default:own.matchString("name")), sellingName = selling.matchString("source_name",default:selling.matchString("name"))
        for pair in [["Liverpool","Manchester Utd"],["Manchester Utd","Arsenal"],["Arsenal","Chelsea"],["Rangers","Celtic"]] { if pair.contains(ownName) && pair.contains(sellingName) { return true } }
        guard competitors(s,seller:player.matchInt("club_key")) else { return false }
        let chance = player.matchInt("age") <= 24 && player.matchInt("ability") >= 160 ? 55 : 20
        let identity = "\(ownName)|\(sellingName)|\(player.matchInt("source_player_id",default:player.matchInt("player_key")))", bytes = Array(SHA256.hash(data:Data(identity.utf8))), roll = (UInt32(bytes[0])<<24|UInt32(bytes[1])<<16|UInt32(bytes[2])<<8|UInt32(bytes[3]))%100
        return roll < chance
    }
    private static func competitors(_ s: LocalEconomyState, seller: Int) -> Bool {
        let own = s.clubs[s.human], other = s.clubs[seller]; guard own["division"] == other["division"] else { return false }
        if abs(own.matchInt("strength")-other.matchInt("strength")) <= 12 { return true }
        let tables = LocalPublicViews.values(s.tables), a = tables.first{$0["club_key"] == .integer(Int64(s.human))}, b = tables.first{$0["club_key"] == .integer(Int64(seller))}
        guard let left = a?.object, let right = b?.object, min(left.matchInt("played"),right.matchInt("played")) >= 5, let division = s.root["divisions"]?.array?.first(where:{$0["name"] == own["division"]}) else { return false }
        let order = LocalClubRecordViews.ordered(division["clubs"]!.array!.map{Int($0.integer!)},tables:s.tables)
        guard let x = order.firstIndex(of:s.human), let y = order.firstIndex(of:seller) else { return false }; return abs(x-y) <= 3
    }
    static func country(_ stored: String, squad: [LocalEconomyObject]) -> String {
        guard stored == "Europe" else { return stored }; var counts: [String:Int] = [:]
        for p in squad { let name = p.matchString("country",default:"Unknown"); if !name.isEmpty && name != "Unknown" { counts[name,default:0] += 1 } }
        return counts.keys.sorted{counts[$0] == counts[$1] ? $0.utf8.lexicographicallyPrecedes($1.utf8) : counts[$0]! > counts[$1]!}.first ?? stored
    }
    static func shortlist(_ s: LocalEconomyState) -> LocalJSONValue {
        .array(LocalPublicViews.values(s.economy["shortlist_keys"]).map { value in
            let key = value.string!, free = key.hasPrefix("free-"), p: LocalEconomyObject?
            if free { p = LocalPublicViews.values(s.economy["free_agents"]).compactMap(\.object).first{"free-"+$0.matchString("free_agent_key") == key} }
            else { p = s.players.first{"player-\($0.matchInt("player_key"))" == key && $0.matchInt("club_key") != s.human} }
            guard let player = p else { return .object(["key":.string(key),"available":.bool(false),"name":.string("Target no longer available")]) }
            let deal: LocalEconomyObject?
            if free { deal = LocalPublicViews.values(s.economy["free_agent_negotiations"]).compactMap(\.object).first{$0["free_agent_key"] == player["free_agent_key"] && ["contract_pending","contract_rejected"].contains($0.matchString("status"))} }
            else { deal = LocalPublicViews.values(s.economy["pending_bids"]).compactMap(\.object).first{$0.matchInt("player_key") == player.matchInt("player_key") && ["pending","contract_pending","contract_rejected"].contains($0.matchString("status"))} }
            let terms = deal ?? [:], fee = free ? player.matchInt("compensation_minor_units") : terms.matchInt("amount_minor_units",default:LocalTransferPricing.asking(player,club:s.clubs[player.matchInt("club_key")],tick:s.calendar.matchInt("contract_tick"))), wage = terms.matchInt("minimum_weekly_wage_minor_units",default:free ? player.matchInt("weekly_wage_minor_units") : LocalWorldPlayers.wage(player.matchInt("ability"),player.matchInt("age"),player.matchString("skill"))*11/10)
            return .object(["key":.string(key),"available":.bool(true),"name":player["name"]!,"position":player["position"]!,"selection_key":free ? .null : .integer(Int64(player.matchInt("player_key"))),"skill":player["skill"]!,"condition":player["fitness"]?.integer.map{.string(LocalPlayerFitness.label(Int($0)))} ?? .string("Not assessed"),"fee":.integer(Int64(fee)),"transfer_budget_charge":.integer(Int64(free ? 0 : fee)),"weekly_wage":.integer(Int64(wage)),"signing_fee":.integer(Int64(terms.matchInt("minimum_signing_fee_minor_units",default:wage*13/2))),"agent_fee":.integer(Int64(terms.matchInt("agent_fee_minor_units",default:free ? wage*52/10 : fee/20))),"years":.integer(Int64(terms.matchInt("requested_years",default:free ? 2 : 3))),"reserved_fee":.integer(Int64(!free && ["pending","contract_pending"].contains(terms.matchString("status")) ? fee : 0)),"quoted":.bool(deal != nil),"restriction":(free ? freeRestriction(s,player:player) : transferRestriction(s,player:player)).map(LocalJSONValue.string) ?? .null])
        })
    }
}
