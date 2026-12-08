import Foundation

public enum LocalPostMatchDevelopment {
    public enum Failure: Error { case malformedWorld, malformedResult }
    public static func ageAdjustedAbility(maximum: Int, age: Int, peakAge: Int) -> Int {
        let factor: Int
        if age >= peakAge && age <= peakAge+3 { factor = 16 }
        else if age < peakAge { factor = 16-min(15,max(0,(peakAge-age)/2)) }
        else { factor = 16-min(15,max(0,age-(peakAge+3))) }
        return maximum*factor/16
    }
    private static func refresh(_ original: [String:LocalJSONValue]) -> [String:LocalJSONValue] {
        var player = original, fresh = original
        // Source compact() regenerates from new ability; it never overlays the old stored bytes.
        fresh.removeValue(forKey:"attributes")
        let attributes = LocalMatchSkills.attributes(fresh)
        let bytes = LocalWorldPlayers.attributes.map { UInt8(attributes[$0]!) }
        player["attributes"] = .string("1:"+Data(bytes).base64EncodedString())
        let observed = LocalMatchSkills.observedRating(player.matchInt("ability"),assessmentSeed:player.matchInt("assessment_seed"),skillIndex:0,form:player.matchInt("form",default:128),confidence:player.matchInt("confidence",default:128))
        player["skill"] = .string(LocalWorldPlayers.skill(observed))
        return player
    }
    public static func apply(_ world: LocalWorldState, result: LocalJSONValue, friendly: Bool) throws -> LocalWorldState {
        guard var state = world.state.object, let values = state["players"]?.array else { throw Failure.malformedWorld }
        guard let ratings = result["ratings"]?.array else { throw Failure.malformedResult }
        var participants = Set<Int64>()
        for rating in ratings { guard let key = rating["player_key"]?.integer else { throw Failure.malformedResult }; participants.insert(key) }
        var updated: [LocalJSONValue] = []
        for value in values {
            guard var player = value.object, let key = player["player_key"]?.integer else { throw Failure.malformedWorld }
            if !participants.contains(key) { updated.append(value); continue }
            var maximum = player.matchInt("maximum_ability",default:player.matchInt("ability"))
            let age = player.matchInt("age")
            if age < 18 {
                let ceiling = min(154,player.matchInt("potential",default:154)); maximum = min(ceiling,maximum+8)
                player["maximum_ability"] = .integer(Int64(maximum)); player["ability"] = .integer(Int64(min(ceiling,max(player.matchInt("ability"),maximum))))
                updated.append(.object(refresh(player))); continue
            }
            if friendly { updated.append(value); continue }
            let goalkeeper = player.matchString("position") == "Goalkeeper", ceiling = min(255,player.matchInt("potential",default:255))
            if maximum < ceiling && goalkeeper && age < 20 { maximum += 1 }
            player["maximum_ability"] = .integer(Int64(maximum))
            player["ability"] = .integer(Int64(ageAdjustedAbility(maximum:maximum,age:age,peakAge:player.matchInt("peak_age",default:goalkeeper ? 28 : 26))))
            updated.append(.object(refresh(player)))
        }
        state["players"] = .array(updated)
        return try LocalWorldState(state:.object(state))
    }
}
