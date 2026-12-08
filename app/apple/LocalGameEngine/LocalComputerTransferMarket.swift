import Foundation

internal enum LocalComputerTransferMarket {
    static func process(_ state: inout LocalEconomyState) throws -> [LocalEconomyObject] {
        var rng = SeededRandom.named(baseSeed:state.seed,stream:"computer-transfers-\(state.tick)")
        let target = Int(try rng.between(1,3)); var transfers: [LocalEconomyObject] = [], budgets: [Int:Int] = [:]
        for _ in 0..<60 {
            if transfers.count >= target { break }
            var sizes: [Int:Int] = [:]
            for p in state.players { sizes[p.matchInt("club_key"),default:0] += 1 }
            let candidates = state.players.indices.filter { index in
                let p = state.players[index]
                return p.matchInt("club_key") != state.human && p.matchInt("age") >= 18 && p.matchInt("last_transfer_tick",default:-1) != state.tick && !(p["seeded_ai_contract_departure"] == .bool(true) && (p["contract"]?.object ?? [:]).matchInt("expires_tick",default:Int.max) <= 52) && sizes[p.matchInt("club_key"),default:0] > 15
            }
            if candidates.isEmpty { break }
            let index = candidates[Int(try rng.between(0,Int64(candidates.count-1)))], player = state.players[index]
            let value = LocalTransferPricing.valuation(player), wage = (player["contract"]?.object ?? [:]).matchInt("weekly_wage_minor_units",default:LocalWorldPlayers.wage(player.matchInt("ability"),player.matchInt("age"),player.matchString("skill",default:LocalWorldPlayers.skill(player.matchInt("ability")))))
            var buyers: [Int] = []
            for club in state.clubs.indices {
                if club == state.human || !LocalTransferPricing.willConsider(state,player:player,buyer:club) { continue }
                let finances = try LocalClubFinance.package(state,club:club)
                if value <= (budgets[club] ?? finances.matchInt("available_transfer_funds_minor_units")) && wage <= max(0,finances.matchInt("available_wage_budget_minor_units")) { buyers.append(club) }
            }
            if buyers.isEmpty { state.players[index]["last_transfer_tick"] = .integer(Int64(state.tick)); continue }
            let buyer = buyers[Int(try rng.between(0,Int64(buyers.count-1)))], seller = player.matchInt("club_key")
            let startingBudget = try budgets[buyer] ?? LocalClubFinance.package(state,club:buyer).matchInt("available_transfer_funds_minor_units")
            budgets[buyer] = startingBudget-value
            state.players[index]["club_key"] = .integer(Int64(buyer)); state.players[index]["listed"] = .bool(false); state.players[index]["last_transfer_tick"] = .integer(Int64(state.tick))
            var contract = state.players[index]["contract"]!.object!; contract["expires_tick"] = .integer(Int64(max(contract.matchInt("expires_tick"), (state.calendar.matchInt("contract_tick")+3*52)))); state.players[index]["contract"] = .object(contract)
            transfers.append(["player_key":player["player_key"]!,"player_name":player["name"]!,"position":player["position"]!,"from_club_key":.integer(Int64(seller)),"from_club":state.clubs[seller]["name"]!,"to_club_key":.integer(Int64(buyer)),"to_club":state.clubs[buyer]["name"]!,"amount_minor_units":.integer(Int64(value))])
            if try rng.between(1,100) <= 60 {
                let displaced = state.players.indices.filter { let p = state.players[$0]; return p.matchInt("club_key") == buyer && p.matchInt("player_key") != player.matchInt("player_key") && p.matchInt("age") >= 18 && p.matchString("position") == player.matchString("position") }
                if !displaced.isEmpty { let chosen = displaced[Int(try rng.between(0,Int64(displaced.count-1)))]; state.players[chosen]["listed"] = .bool(true) }
            }
        }
        return transfers
    }
}
