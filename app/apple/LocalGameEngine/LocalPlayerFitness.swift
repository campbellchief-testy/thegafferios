import Foundation

public enum LocalPlayerFitness {
    public enum Failure: Error { case malformedWorld, malformedResult }
    public static func label(_ rating: Int) -> String {
        rating >= 220 ? "Excellent" : rating >= 185 ? "Very good" : rating >= 150 ? "Good" : rating >= 115 ? "Not bad" : rating >= 80 ? "Bad" : "Terrible"
    }
    public static func settle(_ world: LocalWorldState, clubKey: Int, starting: [Int], result: LocalJSONValue, side: String) throws -> LocalWorldState {
        guard var state = world.state.object, let values = state["players"]?.array else { throw Failure.malformedWorld }
        guard let substitutions = result["substitutions"]?.array, let injuries = result["injuries"]?.array else { throw Failure.malformedResult }
        var participants = Set(starting.map(Int64.init)), newInjuries = Set<Int64>()
        for substitution in substitutions where substitution["side"]?.string == side {
            guard let key = substitution["player_key"]?.integer else { throw Failure.malformedResult }; participants.insert(key)
        }
        for injury in injuries where injury["side"]?.string == side {
            guard let key = injury["player_key"]?.integer else { throw Failure.malformedResult }; newInjuries.insert(key)
        }
        var updated: [LocalJSONValue] = []
        for value in values {
            guard var player = value.object else { throw Failure.malformedWorld }
            if player["club_key"]?.integer != Int64(clubKey) { updated.append(value); continue }
            guard let key = player["player_key"]?.integer else { throw Failure.malformedWorld }
            if newInjuries.contains(key) {
                player["fitness"] = .integer(Int64(max(20,player.matchInt("fitness")-35))); player["injury_matches"] = .integer(Int64(max(2,player.matchInt("injury_matches"))))
            } else if player.matchInt("injury_matches") > 0 { player["injury_matches"] = .integer(Int64(max(0,player.matchInt("injury_matches")-1))) }
            else { player["fitness"] = .integer(Int64(participants.contains(key) ? max(20,player.matchInt("fitness")-14) : min(255,player.matchInt("fitness")+24))) }
            updated.append(.object(player))
        }
        state["players"] = .array(updated)
        return try LocalWorldState(state:.object(state))
    }
}
