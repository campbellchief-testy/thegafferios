import Foundation

internal extension LocalCompatibilitySimulation {
    func goalkeeper(_ side: String) -> Int {
        onPitch[side]!.first { (roles[side]![$0] ?? players[$0]!.matchString("position")) == "Goalkeeper" } ?? onPitch[side]![0]
    }
    func penaltyAttempt(taker: Int, defending: String, rng: inout SeededRandom) throws -> LocalAttemptOutcome {
        let keeper = goalkeeper(defending), taking = skillWeight(skillProfile(taker)["Penalty taking"]!), stopping = skillWeight(skillProfile(keeper)["Penalty stopping"]!)
        if try rng.between(0,99) < max(58,min(91,74+taking*2-stopping)) { return .goal }
        let miss = try rng.between(0,99)
        return miss < 48 ? .saved : miss < 65 ? .post : miss < 77 ? .crossbar : miss < 90 ? .over : .wide
    }
    func missPresentation(kick: Int, side: String, player: Int, scored: Bool) throws -> (String?,Int) {
        if scored { return (nil,0) }
        var random = SeededRandom.named(baseSeed:seed,stream:"penalty-miss:\(kick):\(side):\(player)")
        let roll = try random.between(0,99), miss = roll < 45 ? "saved" : roll < 63 ? "post" : roll < 75 ? "crossbar" : roll < 90 ? "over" : "wide"
        return (miss,try random.between(0,1) == 0 ? -1 : 1)
    }
    func penaltyTarget(scored: Bool, miss: String?, direction: Int) -> (Int,Int) {
        if scored { return (97,50) }
        switch miss {
        case "saved":return (96,50+direction*7); case "post":return (97,50+direction*12)
        case "crossbar":return (97,50); case "over":return (99,50+direction*5)
        default:return (97,50+direction*16)
        }
    }
    func penaltyRebound(miss: String?, direction: Int, target: (Int,Int)) -> (Int,Int)? {
        if miss == "post" { return (91,max(4,min(96,target.1+direction*8))) }
        if miss == "crossbar" { return (92,50+direction*7) }
        return nil
    }
    func shootout() throws -> LocalJSONValue {
        var home = 0, away = 0, kicks: [LocalJSONValue] = [], kickNumber = 0
        var takers: [String:[Int]] = [:], keeperStrengths: [String:Int] = [:]
        for side in ["home","away"] {
            let keeper = goalkeeper(side)
            var selected = onPitch[side]!.filter { $0 != keeper }
            if selected.isEmpty { selected = [keeper] }
            takers[side] = selected.enumerated().sorted { l,r in
                let left = skillWeight(skillProfile(l.element)["Penalty taking"]!), right = skillWeight(skillProfile(r.element)["Penalty taking"]!)
                return left == right ? l.offset < r.offset : left > right
            }.map(\.element)
            keeperStrengths[side] = skillWeight(skillProfile(keeper)["Penalty stopping"]!)
        }
        var decided = false, taken = ["home":0,"away":0]
        func take(_ side: String, round: Int, sudden: Bool) throws {
            let player = takers[side]![(round-1)%takers[side]!.count]
            let chance = max(48,min(92,70+skillWeight(skillProfile(player)["Penalty taking"]!)*3-keeperStrengths[opponent(side)]!*2))
            let scored = try rng.between(0,99) < chance
            if scored { if side == "home" { home += 1 } else { away += 1 } }
            kickNumber += 1
            let (miss,direction) = try missPresentation(kick:kickNumber,side:side,player:player,scored:scored)
            kicks.append(.object(["side":.string(side),"player_key":n(player),"scored":.bool(scored),"miss_type":miss.map(LocalJSONValue.string) ?? .null,"miss_direction":n(direction),"kick_number":n(kickNumber),"round":n(round),"sudden_death":.bool(sudden),"home":n(home),"away":n(away)]))
        }
        for round in 1...5 {
            if decided { break }
            for side in ["home","away"] {
                try take(side,round:round,sudden:false); taken[side]! += 1
                decided = home > away+(5-taken["away"]!) || away > home+(5-taken["home"]!)
                if decided { break }
            }
        }
        let sudden = !decided && home == away
        var round = 5
        while sudden && home == away { round += 1; for side in ["home","away"] { try take(side,round:round,sudden:true) } }
        return .object(["home":n(home),"away":n(away),"winner":.string(home > away ? "home" : "away"),"sudden_death":.bool(sudden),"kicks":.array(kicks)])
    }
    func shootoutPositions(_ positions: [LocalJSONValue], taker: Int, takingSide: String) -> [LocalJSONValue] {
        let keepers = ["home":goalkeeper("home"),"away":goalkeeper("away")], defending = opponent(takingSide)
        var queues = ["home":0,"away":0]
        return positions.map { value in
            var position = value.object!, key = position.matchInt("player_key")
            if key == keepers[defending] { position["x"] = n(94); position["y"] = n(50); return .object(position) }
            if key == keepers[takingSide] { position["x"] = n(84); position["y"] = n(78); return .object(position) }
            let side = position.matchString("side"), index = queues[side]!
            queues[side] = index+1
            if key == taker { position["x"] = n(88); position["y"] = n(50) }
            else { let column = index/5; position["x"] = n(side == "home" ? 43-column*4 : 57+column*4); position["y"] = n(26+(index%5)*12) }
            return .object(position)
        }
    }
    func appendShootout(_ penalties: LocalJSONValue) throws {
        for kick in penalties["kicks"]!.array! {
            let values = kick.object!, side = values.matchString("side"), key = values.matchInt("player_key"), scored = values.matchBool("scored"), miss = values["miss_type"]?.string, direction = values.matchInt("miss_direction")
            var incident = try action(phase:8,minute:120,side:side,outcome:scored ? "penalty-kick-scored" : "penalty-kick-missed",importance:"critical",playerKey:key,fatigue:10)
            let target = penaltyTarget(scored:scored,miss:miss,direction:direction)
            incident["actor_position"] = point(88,50); incident["ball_from"] = point(88,50); incident["ball_to"] = point(target.0,target.1)
            if !scored {
                incident["penalty_miss_type"] = miss.map(LocalJSONValue.string) ?? .null
                if let rebound = penaltyRebound(miss:miss,direction:direction,target:target) { incident["penalty_rebound_to"] = point(rebound.0,rebound.1) }
            }
            incident["player_positions"] = .array(shootoutPositions(incident["player_positions"]!.array!,taker:key,takingSide:side))
            incident["penalty_kick_number"] = kick["kick_number"]!; incident["penalty_round"] = kick["round"]!; incident["penalty_sudden_death"] = kick["sudden_death"]!; incident["penalties_home"] = kick["home"]!; incident["penalties_away"] = kick["away"]!
            accept(incident)
        }
        let winning = penalties["winner"]!.string!, player = try participant(side:winning,outcome:"goal")
        var final = try action(phase:8,minute:120,side:winning,outcome:"penalty-shootout",importance:"critical",playerKey:player,fatigue:10)
        final["penalties_home"] = penalties["home"]!; final["penalties_away"] = penalties["away"]!; final["shootout_winner"] = penalties["winner"]!
        accept(final)
    }
}
