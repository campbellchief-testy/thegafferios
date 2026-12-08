import Foundation

internal enum LocalOpenPlay: String {
    case shortPass = "short-pass", longPass = "long-pass", highBall = "high-ball", cross, run, clearance, attempt
}
internal struct LocalSpatialDecision {
    let action: LocalOpenPlay, targetKey: Int?, targetX: Int, targetY: Int, retained: Bool, opponentKey: Int?
    let tempo: String, releaseDelay: Int, pressure: String
}
internal enum LocalSpatialPossession {
    static func skill(_ profile: [String:String], _ name: String) -> Int { ["Ace":100,"Supremo":90,"Superb":80,"Excellent":70,"Very good":60,"Good":50,"Not bad":40,"Bad":30,"Terrible":20][profile[name] ?? "None"] ?? 10 }
    static func select(weights: [LocalOpenPlay:Int], strengths: [LocalOpenPlay:Int], legal: [LocalOpenPlay], rng: inout SeededRandom) throws -> LocalOpenPlay {
        var weighted: [(LocalOpenPlay,Int)] = [], total = 0
        for action in legal {
            let weight = max(0,(weights[action] ?? 1)*(strengths[action] ?? 1))
            if weight == 0 { continue }; total += weight; weighted.append((action,total))
        }
        if total == 0 { return legal[0] }
        let roll = Int(try rng.between(1,Int64(total)))
        return weighted.first { roll <= $0.1 }?.0 ?? legal.last!
    }
    static func target(_ actor: LocalSpatialPlayer, roster: LocalSpatialRoster, action: LocalOpenPlay, direction: Int) -> LocalSpatialPlayer? {
        if [.run,.attempt,.clearance].contains(action) { return nil }
        return roster.ordered.filter { $0.side == actor.side && $0.key != actor.key && $0.active }.sorted { left,right in
            let ld = LocalPitch.distance(actor.x,actor.y,left.x,left.y), rd = LocalPitch.distance(actor.x,actor.y,right.x,right.y)
            if [.longPass,.highBall,.cross].contains(action) {
                let lp = (left.x-actor.x)*direction, rp = (right.x-actor.x)*direction
                let lw = action == .cross ? abs(left.y-LocalPitch.width/2) : 0, rw = action == .cross ? abs(right.y-LocalPitch.width/2) : 0
                return [-(lp-lw),-ld,left.key].lexicographicallyPrecedes([-(rp-rw),-rd,right.key])
            }
            return [ld,left.key].lexicographicallyPrecedes([rd,right.key])
        }.first
    }
    static func nearestOpponent(_ target: LocalSpatialPlayer, roster: LocalSpatialRoster) -> LocalSpatialPlayer? {
        roster.ordered.filter { $0.side != target.side && $0.active && $0.role != "Goalkeeper" }.sorted { left,right in
            [LocalPitch.distance(target.x,target.y,left.x,left.y),left.key].lexicographicallyPrecedes([LocalPitch.distance(target.x,target.y,right.x,right.y),right.key])
        }.first
    }
    static func resolve(_ actor: LocalSpatialPlayer, roster: LocalSpatialRoster, profile: (Int) -> [String:String], tactics: [String:String], opponent: [String:String], direction: Int, rng: inout SeededRandom) throws -> LocalSpatialDecision {
        let p = profile(actor.key), distance = direction == 1 ? LocalPitch.length-actor.x : actor.x
        var legal: [LocalOpenPlay] = [.shortPass,.longPass,.run]
        if actor.y < 1700 || actor.y > 5100 { legal.append(.cross) }
        if distance < 3300 { legal.append(.attempt) }
        if distance > 7200 { legal.append(.clearance) }
        let strengths: [LocalOpenPlay:Int] = [.shortPass:skill(p,"Short passing"),.longPass:skill(p,"Long passing"),.highBall:skill(p,"Long passing"),.cross:skill(p,"Crossing"),.run:skill(p,"Dribbling"),.clearance:skill(p,"Clearing"),.attempt:skill(p,"Shooting accuracy")+skill(p,"Shooting power")]
        let quick = tactics["possession"] == "pass-quickly", push = tactics["positioning"] == "push-forward"
        let weights: [LocalOpenPlay:Int] = [.shortPass:((tactics["passing"] ?? "short-passes") == "short-passes" ? 7 : 2)+(quick ? 3 : 0),.longPass:tactics["passing"] == "long-passes" ? 7+(quick ? 2 : 0) : 2+(quick ? 2 : 0),.run:quick ? 1 : 6,.cross:3+(push ? 1 : 0),.clearance:push ? 2 : 5,.attempt:push ? 7 : 4]
        let action = try select(weights:weights,strengths:strengths,legal:legal,rng:&rng)
        let target = target(actor,roster:roster,action:action,direction:direction), defender = target.flatMap { nearestOpponent($0,roster:roster) }
        var retained = true
        if let target = target, let defender = defender {
            let targetProfile = profile(target.key), defenderProfile = profile(defender.key)
            let receiving = skill(targetProfile,"First touch")+skill(targetProfile,"Finding space")+target.energy/16
            var defending = skill(defenderProfile,"Marking")+skill(defenderProfile,"Tackling")+defender.energy/16
            if opponent["marking"] == "man-to-man" && defender.markingTarget == target.key { defending += quick ? 8 : 22 }
            if opponent["defence"] == "full-pitch" { defending += 12 }
            if opponent["aggression"] == "go-in-hard" { defending += 10 }
            retained = try LocalAttemptResolver.attackerWins(receiving,defending,rng:&rng)
        }
        let territorial = action == .run ? 900 : action == .clearance ? 3200 : action == .attempt ? 4000 : 1500
        return LocalSpatialDecision(action:action,targetKey:target?.key,targetX:target?.x ?? LocalPitch.x(actor.x+direction*territorial),targetY:target?.y ?? actor.y,retained:retained,opponentKey:defender?.key,tempo:quick ? "one-touch" : "controlled",releaseDelay:quick ? 2 : 14,pressure:opponent["defence"] == "full-pitch" ? "full-pitch" : "half-pitch")
    }
}
