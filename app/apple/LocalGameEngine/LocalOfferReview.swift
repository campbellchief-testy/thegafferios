import Foundation

/// Keep the complete pending batch open; this is neither a transfer acceptance nor rejection.
public enum LocalOfferReview {
    public enum Failure: Error, Equatable { case invalidKeys, invalidWorld, batchChanged }
    public static func keepOpen(world: LocalWorldState, offerKeys: [String]) throws -> LocalWorldState {
        // The source app contract guards1...10; its lower-level batch helper alone also accepts zero.
        guard (1...10).contains(offerKeys.count), Set(offerKeys).count == offerKeys.count, offerKeys.allSatisfy(LocalAcademyDecisions.validKey) else { throw Failure.invalidKeys }
        guard var state = world.state.object, var economy = state["economy"]?.object, var offers = economy["incoming_offers"]?.array,
              let players = state["players"]?.array, let clubs = state["clubs"]?.array, let human = state["human_club_key"]?.integer else { throw Failure.invalidWorld }
        var keyed: [String:LocalEconomyObject] = [:], pending: [String] = []
        for value in offers {
            guard let row = value.object, let key = row["offer_key"]?.string, LocalAcademyDecisions.validKey(key), keyed[key] == nil,
                  let status = row["status"]?.string, !status.isEmpty else { throw Failure.invalidWorld }
            if let reviewed = row["reviewed"] { guard case .bool = reviewed else { throw Failure.invalidWorld } }
            for field in ["player_key","club_key","amount_minor_units"] {
                guard let n = row[field]?.integer, n >= (field == "amount_minor_units" ? 1 : 0) && n <= 9_007_199_254_740_991 else { throw Failure.invalidWorld }
            }
            keyed[key] = row
            if status == "pending" && row["reviewed"] != .bool(true) { pending.append(key) }
        }
        guard pending.count <= 10 && pending.count == offerKeys.count && Set(pending) == Set(offerKeys) else { throw Failure.batchChanged }
        for key in offerKeys {
            let row = keyed[key]!, found = players.filter { $0["player_key"] == row["player_key"] }
            guard found.count == 1 && found[0]["club_key"]?.integer == human, let buyer = row["club_key"]?.integer,
                  buyer != human && buyer >= 0 && buyer < clubs.count, let name = clubs[Int(buyer)]["name"]?.string,
                  !name.isEmpty && name.utf8.count <= 4096 else { throw Failure.invalidWorld }
        }
        for index in offers.indices {
            if offerKeys.contains(offers[index]["offer_key"]!.string!) { var row = offers[index].object!; row["reviewed"] = .bool(true); offers[index] = .object(row) }
        }
        economy["incoming_offers"] = .array(offers); state["economy"] = .object(economy); return try LocalWorldState(state:.object(state))
    }
}
