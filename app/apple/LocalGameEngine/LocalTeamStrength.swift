import Foundation

public struct LocalTeamStrength: Equatable {
    public let defence: Int, midfield: Int, attack: Int, total: Int, rawTotal: Int
    public let averageFitness: Int, fitnessModifierPercent: Int, overconfident: Bool
    public let tacticalProfile: LocalTacticalProfile
    public let diagnostics: [LocalJSONValue]
    public var jsonValue: LocalJSONValue {
        .object(["defence":.integer(Int64(defence)),"midfield":.integer(Int64(midfield)),"attack":.integer(Int64(attack)),"total":.integer(Int64(total)),"raw_total":.integer(Int64(rawTotal)),"average_fitness":.integer(Int64(averageFitness)),"fitness_modifier_percent":.integer(Int64(fitnessModifierPercent)),"overconfident":.bool(overconfident),"tactical_profile":tacticalProfile.jsonValue,"diagnostics":.array(diagnostics)])
    }
    public enum Failure: Error { case missingPlayer, invalidSelection }
    public static func calculate(world: LocalWorldState, starting: [Int], formation: String, home: Bool, tactics: [String:String] = [:], individualTactics: [Int:[String:String]] = [:]) throws -> LocalTeamStrength {
        guard let raw = world.state["players"]?.array, starting.count <= 11 else { throw Failure.invalidSelection }
        var players: [Int:[String:LocalJSONValue]] = [:]
        for value in raw { guard let p = value.object, let key = p["player_key"]?.integer else { throw Failure.missingPlayer }; players[Int(key)] = p }
        let roles = LocalMatchRules.roles(for:formation), tactical = LocalTeamTactics.formationProfile(formation,tactics:tactics)
        var units: [String:[Int]] = ["defence":[],"midfield":[],"attack":[]], diagnostics: [LocalJSONValue] = [], selected: [[String:LocalJSONValue]] = []
        for (index,key) in starting.enumerated() {
            guard let player = players[key] else { throw Failure.missingPlayer }
            selected.append(player)
            let role = roles[index], unit = LocalMatchRules.unit(role), ability = LocalMatchSkills.matchAbility(player)
            let skill = LocalMatchSkills.isWunderKid(player) ? LocalWorldPlayers.skill(ability) : player.matchString("skill")
            let suitability = LocalMatchRules.suitability(natural:player.matchString("position"),assigned:role,formation:formation,playerKey:key,skill:skill)
            let confidence = LocalMatchRules.effectiveConfidence(player.matchInt("confidence"))
            let readiness = Double(player.matchInt("fitness")*2+player.matchInt("form")+confidence)/4
            var personal = tactics
            for (key,value) in individualTactics[key] ?? [:] { personal[key] = value }
            let modifier = LocalTeamTactics.unitModifier(LocalTeamTactics.normalize(personal),unit:unit)
            let system = unit == "defence" ? tactical.defence : unit == "midfield" ? tactical.midfield : tactical.attack
            let contribution = max(1,LocalPHPNumber.round(Double(ability)*Double(suitability.percent)/100*readiness/255)+modifier+system)
            units[unit]!.append(contribution)
            diagnostics.append(.object(["player_key":.integer(Int64(key)),"unit":.string(unit),"assigned_role":.string(role),"suitability":.string(suitability.label),"raw_ability":.integer(Int64(player.matchInt("ability"))),"proficiency_percent":.integer(Int64(suitability.percent)),"confidence":.integer(Int64(player.matchInt("confidence"))),"effective_confidence":.integer(Int64(confidence)),"readiness":.integer(Int64(LocalPHPNumber.round(readiness))),"tactical_modifier":.integer(Int64(modifier)),"system_modifier":.integer(Int64(system)),"contribution":.integer(Int64(contribution))]))
        }
        func average(_ values: [Int]) -> Int { values.isEmpty ? 0 : LocalPHPNumber.round(Double(values.reduce(0,+))/Double(values.count)) }
        let influence = LocalMatchSkills.influenceModifier(selected), fitness = average(selected.map { $0.matchInt("fitness") })
        let shortfall = max(0,185-fitness), fitnessModifier = 100-min(8,(shortfall*shortfall+999)/1000)
        var d = LocalPHPNumber.round(Double(max(0,average(units["defence"]!)+influence))*Double(fitnessModifier)/100)
        var m = LocalPHPNumber.round(Double(max(0,average(units["midfield"]!)+influence))*Double(fitnessModifier)/100)
        var a = LocalPHPNumber.round(Double(max(0,average(units["attack"]!)+influence))*Double(fitnessModifier)/100)
        let rawTotal = LocalPHPNumber.round(Double(d)*0.34+Double(m)*0.36+Double(a)*0.30)+(home ? 5 : 0)
        let over = !starting.isEmpty && selected.allSatisfy { $0.matchInt("confidence") >= 230 }
        if over { d = LocalPHPNumber.round(Double(d)*0.86); m = LocalPHPNumber.round(Double(m)*0.86); a = LocalPHPNumber.round(Double(a)*0.86) }
        let total = LocalPHPNumber.round(Double(d)*0.34+Double(m)*0.36+Double(a)*0.30)+(home ? 5 : 0)
        return LocalTeamStrength(defence:d,midfield:m,attack:a,total:total,rawTotal:rawTotal,averageFitness:fitness,fitnessModifierPercent:fitnessModifier,overconfident:over,tacticalProfile:tactical,diagnostics:diagnostics)
    }
}
