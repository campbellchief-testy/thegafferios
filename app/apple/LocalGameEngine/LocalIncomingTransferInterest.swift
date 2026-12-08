import Foundation

internal enum LocalIncomingTransferInterest {
    private struct Interest { let player: LocalEconomyObject; let buyer: Int; let reason: String }
    static func generate(_ state: inout LocalEconomyState) throws -> LocalEconomyObject? {
        var rng = SeededRandom.named(baseSeed:state.seed,stream:"incoming-transfer-\(state.tick)")
        let listed = owned(state).filter { $0["listed"] == .bool(true) }
        if try rng.between(1,100) > (listed.isEmpty ? 25 : 66) { return nil }
        let targetListed: Bool
        if listed.isEmpty { targetListed = false } else { targetListed = try rng.between(1,100) <= 80 }
        var interest: Interest?
        if targetListed {
            let player = listed[Int(try rng.between(0,Int64(listed.count-1)))]; if let buyer = try buyingClub(state,player:player,rng:&rng) { interest = Interest(player:player,buyer:buyer,reason:"transfer-listed") }
        } else {
            interest = standout(&state)
            if interest == nil, let player = try proactive(state,rng:&rng), let buyer = try buyingClub(state,player:player,rng:&rng) { interest = Interest(player:player,buyer:buyer,reason:"scouted-target") }
        }
        guard let target = interest else { return nil }
        let player = target.player, value = LocalTransferPricing.valuation(player); var amount: Int
        if target.reason == "transfer-listed" { amount = value*Int(try rng.between(90,100))/100 }
        else if player.matchInt("age") <= 24 { let ability = max(0,min(255,player.matchInt("ability"))), premium = max(10,min(150,10+ability*140/255+Int(try rng.between(-15,15)))); amount = value*(100+premium)/100 }
        else if ["Ace","Supremo"].contains(player.matchString("skill")) { amount = value*Int(try rng.between(110,140))/100 }
        else { amount = LocalTransferPricing.asking(player,club:state.clubs[state.human],tick:state.calendar.matchInt("contract_tick"))*Int(try rng.between(100,110))/100 }
        amount = min(amount,value*300/100)
        let key = player.matchInt("player_key")
        if rejected(state,player:key,amount:amount) { return nil }
        if (state.economy["incoming_offers"]?.array ?? []).contains(where:{ ($0["status"]?.string ?? "pending") == "pending" && $0["player_key"]?.integer == Int64(key) && $0["club_key"]?.integer == Int64(target.buyer) }) { return nil }
        return ["offer_key":.string("market-\(state.tick)-\(key)"),"player_key":.integer(Int64(key)),"club_key":.integer(Int64(target.buyer)),"amount_minor_units":.integer(Int64(amount)),"status":.string("pending"),"interest_reason":.string(target.reason)]
    }
    private static func rejected(_ state: LocalEconomyState, player: Int, amount: Int) -> Bool {
        let key = "\(state.human)-\(player)", rejections = state.economy["rejected_offers"]?.object ?? [:]
        if let row = rejections[key]?.object {
            return state.managedMatches-row.matchInt("managed_matches_played") < 5 && amount*10 < row.matchInt("amount_minor_units")*11
        }
        for (oldKey,value) in rejections {
            guard let row = value.object else { continue }
            if oldKey.hasPrefix(key+"-") && state.tick-row.matchInt("tick") < 4 && amount*10 < row.matchInt("amount_minor_units")*11 { return true }
        }
        return false
    }
    private static func standout(_ state: inout LocalEconomyState) -> Interest? {
        let humanName = state.clubs[state.human].matchString("name")
        let reports = (state.reports+(state.calendar["friendly_match_reports"]?.array ?? [])).compactMap(\.object).filter { $0["ratings"] != nil && $0["ratings"] != .null && $0["fixture_date"] != nil && $0["fixture_date"] != .null && [$0.matchString("home_club"),$0.matchString("away_club")].contains(humanName) }.enumerated().sorted { left,right in
            let l = left.element, r = right.element
            if l.matchString("fixture_date") != r.matchString("fixture_date") { return l.matchString("fixture_date").utf8.lexicographicallyPrecedes(r.matchString("fixture_date").utf8) == false }
            if l.matchInt("fixture_index") != r.matchInt("fixture_index") { return l.matchInt("fixture_index") > r.matchInt("fixture_index") }; return left.offset < right.offset
        }
        guard let report = reports.first?.element else { return nil }
        let reportKey = report.matchString("fixture_date")+":"+String(report.matchInt("fixture_index"))
        if state.economy["last_interest_report"]?.string == reportKey { return nil }
        state.economy["last_interest_report"] = .string(reportKey)
        let players = Dictionary(uniqueKeysWithValues:state.players.map { ($0.matchInt("player_key"),$0) })
        let ratings = (report["ratings"]?.array ?? []).compactMap(\.object).filter { rating in guard rating.matchInt("rating_tenths") >= 80, let p = players[rating.matchInt("player_key")] else { return false }; return p.matchInt("club_key") == state.human && p.matchInt("age") >= 18 && (p["listed"] ?? .bool(false)) == .bool(false) }.sorted { left,right in left.matchInt("rating_tenths") == right.matchInt("rating_tenths") ? left.matchInt("player_key") < right.matchInt("player_key") : left.matchInt("rating_tenths") > right.matchInt("rating_tenths") }
        guard let rating = ratings.first else { return nil }
        let opponent = report.matchString("home_club") == humanName ? report.matchString("away_club") : report.matchString("home_club")
        guard let buyer = state.clubs.firstIndex(where:{$0.matchString("name") == opponent}), let player = players[rating.matchInt("player_key")], LocalTransferPricing.willConsider(state,player:player,buyer:buyer) else { return nil }
        return Interest(player:player,buyer:buyer,reason:"opponent-performance")
    }
    private static func proactive(_ state: LocalEconomyState, rng: inout SeededRandom) throws -> LocalEconomyObject? {
        var weighted: [LocalEconomyObject] = []
        for p in owned(state) where p["listed"] != .bool(true) {
            let age = p.matchInt("age"), ageWeight = age <= 21 ? 8 : age <= 24 ? 7 : age <= 27 ? 6 : age <= 30 ? 3 : 1
            let statistics = LocalEconomyState.indexed(state.statistics?["players"],p.matchInt("player_key"))?.object ?? [:]
            let appearances = statistics.matchInt("appearances"), starts = max(0,appearances-statistics.matchInt("substitute_appearances")), matches = max(1,(LocalEconomyState.indexed(state.statistics?["clubs"],state.human)?.object ?? [:]).matchInt("played"))
            let playingWeight = starts*4 >= matches*3 ? 6 : starts*2 >= matches ? 4 : appearances > 0 ? 2 : 1
            weighted += Array(repeating:p,count:ageWeight*playingWeight)
        }
        return weighted.isEmpty ? nil : weighted[Int(try rng.between(0,Int64(weighted.count-1)))]
    }
    private static func owned(_ state: LocalEconomyState) -> [LocalEconomyObject] { state.players.filter { $0.matchInt("club_key") == state.human && $0.matchInt("age") >= 18 && $0.matchInt("last_transfer_tick",default:-1) != state.tick } }
    private static func buyingClub(_ state: LocalEconomyState, player: LocalEconomyObject, rng: inout SeededRandom) throws -> Int? {
        let buyers = state.clubs.indices.filter { $0 != state.human && LocalTransferPricing.willConsider(state,player:player,buyer:$0) }
        return buyers.isEmpty ? nil : buyers[Int(try rng.between(0,Int64(buyers.count-1)))]
    }
}
