import Foundation

public struct LocalTacticalProfile: Equatable {
    public var defence = 0, midfield = 0, attack = 0, control = 0
    public var chanceCreation = 0, defensiveExposure = 0, coherence = 100
    public var notes: [String] = []
    public var jsonValue: LocalJSONValue {
        .object(["defence":.integer(Int64(defence)),"midfield":.integer(Int64(midfield)),"attack":.integer(Int64(attack)),"control":.integer(Int64(control)),"chance_creation":.integer(Int64(chanceCreation)),"defensive_exposure":.integer(Int64(defensiveExposure)),"coherence":.integer(Int64(coherence)),"notes":.array(notes.map(LocalJSONValue.string))])
    }
    mutating func apply(_ d: Int = 0, _ m: Int = 0, _ a: Int = 0, _ c: Int = 0, _ chance: Int = 0, _ exposure: Int = 0, penalty: Int = 0, note: String) {
        defence += d; midfield += m; attack += a; control += c
        chanceCreation += chance; defensiveExposure += exposure; coherence -= penalty; notes.append(note)
    }
}

public enum LocalTeamTactics {
    public static let defaults = ["positioning":"stay-back","possession":"keep-ball","passing":"short-passes","aggression":"avoid-injury","defence":"half-pitch","offside":"play-safe","marking":"zonal"]
    public static func normalize(_ supplied: [String:String]) -> [String:String] {
        var result = defaults
        for key in defaults.keys { if let value = supplied[key] { result[key] = value } }
        return result
    }
    public static func unitModifier(_ tactics: [String:String], unit: String) -> Int {
        var modifier = 0
        modifier += tactics["positioning"] == "push-forward" ? (unit == "attack" ? 7 : unit == "defence" ? -4 : 3) : (unit == "defence" ? 4 : 0)
        modifier += tactics["possession"] == "keep-ball" ? (unit == "midfield" ? 5 : 1) : (unit == "attack" ? 4 : -1)
        modifier += tactics["passing"] == "long-passes" ? (unit == "attack" ? 3 : unit == "midfield" ? -2 : 0) : (unit == "midfield" ? 3 : 0)
        modifier += tactics["defence"] == "full-pitch" ? (unit == "midfield" ? 3 : unit == "defence" ? 2 : 0) : (unit == "defence" ? 2 : 0)
        if tactics["offside"] == "offside-trap" && unit == "defence" { modifier += 3 }
        if tactics["marking"] == "man-to-man" && unit == "defence" { modifier += 3 }
        return modifier
    }
    public static func mentality(_ tactics: [String:String]) -> String {
        let attacking = (tactics["positioning"] == "push-forward" ? 2 : 0) + (tactics["possession"] == "pass-quickly" ? 1 : 0) + (tactics["defence"] == "full-pitch" ? 1 : 0)
        return attacking >= 4 ? "all-out" : attacking >= 2 ? "attacking" : attacking == 0 ? "cautious" : "balanced"
    }
    public static func formationProfile(_ formation: String, tactics supplied: [String:String]) -> LocalTacticalProfile {
        let tactics = normalize(supplied), roles = LocalMatchRules.roles(for:formation)
        let backLine = roles.filter { ["Left back","Centre back","Right back"].contains($0) }.count
        let holders = roles.filter { $0 == "Defensive midfield" }.count
        let central = roles.filter { ["Centre forward","Striker"].contains($0) }.count
        let wide = roles.filter { ["Left wing","Right wing"].contains($0) }.count
        let frontThree = wide >= 2 && central >= 1
        let keeps = tactics["possession"] == "keep-ball", short = tactics["passing"] == "short-passes"
        let stays = tactics["positioning"] == "stay-back", full = tactics["defence"] == "full-pitch", trap = tactics["offside"] == "offside-trap"
        var p = LocalTacticalProfile()
        if keeps && !short { p.apply(0,-4,-2,-3,-2,penalty:18,note:"Keeping the ball conflicts with a long-passing route through the team.") }
        if stays && full { p.apply(-2,-2,0,0,-1,2,penalty:14,note:"A deep line cannot support an effective full-pitch press.") }
        if stays && trap { p.apply(-4,0,0,0,0,3,penalty:18,note:"An offside trap conflicts with a defence instructed to stay back.") }
        if !stays && !full { p.apply(0,-2,-2,0,-2,1,penalty:14,note:"A team pushing forward loses pressure and support when it only defends over half the pitch.") }
        if !stays && !trap { p.apply(-1,-1,-2,0,-2,1,penalty:12,note:"Playing safe leaves an advancing team caught between a high attacking line and a retreating defence.") }
        if backLine >= 5 && stays && !full { p.apply(3,1,-1,0,-1,note:"A back five is strongest when it stays compact and defends over half the pitch.") }
        if backLine >= 5 && !stays { p.apply(0,-1,-3,0,-2,2,penalty:12,note:"Pushing a back five forward weakens its natural defensive shape and attacking support.") }
        if frontThree && stays { p.apply(0,-2,-5,0,-4,penalty:14,note:"The front three become isolated from a supporting line that stays back.") }
        if frontThree && keeps && short && stays { p.apply(0,-2,-5,0,-3,penalty:12,note:"Slow, short construction gives an isolated front three too little service.") }
        if central == 1 && wide == 0 && !short { p.apply(0,-1,-4,0,-3,penalty:12,note:"A lone central forward is isolated by repeated long passes.") }
        if backLine <= 3 && tactics["marking"] == "man-to-man" { p.apply(-3,0,0,0,0,2,penalty:10,note:"Man marking can pull a three-player back line out of shape.") }
        if backLine <= 3 && holders == 0 && !stays { p.apply(-2,0,0,0,0,2,penalty:10,note:"An advancing back three has no holding midfielder protecting transitions.") }
        p.defence = max(-15,min(10,p.defence)); p.midfield = max(-15,min(10,p.midfield)); p.attack = max(-15,min(10,p.attack))
        p.control = max(-6,min(6,p.control)); p.chanceCreation = max(-12,min(10,p.chanceCreation)); p.defensiveExposure = max(0,min(8,p.defensiveExposure)); p.coherence = max(35,min(100,p.coherence))
        return p
    }
}
