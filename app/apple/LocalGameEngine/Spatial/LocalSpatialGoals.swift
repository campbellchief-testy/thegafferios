import Foundation

internal struct LocalGoalOrigin { let x: Int, y: Int, insideBox: Bool }
internal struct LocalGoalStep { let action: String, from: Int, to: Int?, x: Int, y: Int, duration: Int, height: Int }
internal struct LocalGoalSequence { let type: LocalGoalType, positions: [Int:LocalSpatialPoint], steps: [LocalGoalStep], wall: LocalSpatialPoint? }
internal struct LocalGoalStage { let step: LocalGoalStep, launch: Int, arrival: Int }
internal enum LocalSpatialGoals {
    enum Failure: Error { case missingAttacker }
    static func sequenceNumber(_ action: LocalMatchAction) -> Int { Int(action.matchString("action_id").filter { $0.isASCII && $0.isNumber }) ?? 0 }
    static func type(_ action: LocalMatchAction) -> LocalGoalType? { LocalGoalType(rawValue:action["chance_type"]?.string ?? action["goal_type"]?.string ?? "") }
    static func origin(_ action: LocalMatchAction, direction: Int) -> LocalGoalOrigin {
        let kind = type(action), id = action.matchString("action_id"), name = action.matchString("player_name")
        if kind == .penalty { return LocalGoalOrigin(x:direction == 1 ? LocalPitch.length-1100 : 1100,y:3400,insideBox:true) }
        if kind?.isDirectFreeKick == true {
            let left = direction == 1 ? 1850 : LocalPitch.width-1850, right = LocalPitch.width-left
            return LocalGoalOrigin(x:direction == 1 ? LocalPitch.length-2050 : 2050,y:kind == .directFreeKickLeft ? left : kind == .directFreeKickRight ? right : 3400,insideBox:false)
        }
        let sequence = sequenceNumber(action), slot = sequence > 0 ? sequence%5 : LocalWorldClubRules.crc(id)%5
        var inside = slot != 0
        if let kind = kind, [.crossFromLeft,.crossFromRight,.leftWingOverlap,.rightWingOverlap,.longBall].contains(kind) { inside = true }
        let variation = LocalWorldClubRules.crc(id+"|"+name), distance = inside ? 650+variation%900 : 1900+variation%1400
        let y = inside ? 1500+(variation/11)%3800 : 1050+(variation/11)%4700
        return LocalGoalOrigin(x:direction == 1 ? LocalPitch.length-distance : distance,y:LocalPitch.y(y),insideBox:inside)
    }
    static func playerFor(_ roster: LocalSpatialRoster, side: String, roles: [String], excluded: [Int], preferred: Int?) throws -> Int {
        let eligible = roster.ordered.filter { $0.active && $0.side == side && !excluded.contains($0.key) && $0.role != "Goalkeeper" }
        let preferredRoles = eligible.filter { roles.contains($0.role) }, candidates = preferredRoles.isEmpty ? eligible : preferredRoles
        guard let first = candidates.sorted(by:{ l,r in [l.key == preferred ? 0 : 1,l.key].lexicographicallyPrecedes([r.key == preferred ? 0 : 1,r.key]) }).first else { throw Failure.missingAttacker }
        return first.key
    }
    static func plan(_ action: LocalMatchAction, roster: LocalSpatialRoster, origin: LocalGoalOrigin, direction: Int) throws -> LocalGoalSequence {
        let kind = type(action) ?? .interplay, scorer = action.matchInt("player_key"), side = action.matchString("side"), assist = action["assist_player_key"]?.integer.map(Int.init)
        let goalX = direction == 1 ? LocalPitch.length : 0, leftY = direction == 1 ? 800 : LocalPitch.width-800, rightY = direction == 1 ? LocalPitch.width-800 : 800
        var positions: [Int:LocalSpatialPoint] = [scorer:(origin.x,origin.y)], steps: [LocalGoalStep] = [], wall: LocalSpatialPoint?
        let wideY = [.crossFromLeft,.leftWingOverlap].contains(kind) ? leftY : rightY
        func fromGoal(_ distance: Int) -> Int { direction == 1 ? LocalPitch.length-distance : distance }
        func player(_ roles: [String], excluding: [Int]) throws -> Int { try playerFor(roster,side:side,roles:roles,excluded:excluding,preferred:assist) }
        func pass(_ action: LocalOpenPlay, _ from: Int, _ to: Int, _ point: LocalSpatialPoint, _ duration: Int, _ height: Int = 0) { steps.append(LocalGoalStep(action:action.rawValue,from:from,to:to,x:point.x,y:point.y,duration:duration,height:height)) }
        func run(_ player: Int) { steps.append(LocalGoalStep(action:"run",from:player,to:player,x:origin.x,y:origin.y,duration:24,height:0)) }
        if [.crossFromLeft,.crossFromRight].contains(kind) {
            let roles = kind == .crossFromLeft ? ["Left wing","Left midfield","Left back"] : ["Right wing","Right midfield","Right back"]
            let crosser = try player(roles,excluding:[scorer]); positions[crosser] = (fromGoal(1550),wideY)
            pass(.cross,crosser,scorer,(origin.x,origin.y),18,240)
        } else if kind == .runAndShot { positions[scorer] = (LocalPitch.x(origin.x-direction*900),origin.y); run(scorer) }
        else if [.leftWingOverlap,.rightWingOverlap].contains(kind) {
            let left = kind == .leftWingOverlap, full = try player([left ? "Left back" : "Right back"],excluding:[scorer])
            let winger = try player(left ? ["Left wing","Left midfield"] : ["Right wing","Right midfield"],excluding:[scorer,full])
            positions[full] = (fromGoal(3600),wideY); positions[winger] = (fromGoal(1750),wideY)
            pass(.shortPass,full,winger,positions[winger]!,14); pass(.cross,winger,scorer,(origin.x,origin.y),18,240)
        } else if [.centralCombinationRun,.centralCombinationShot].contains(kind) {
            let defender = try player(["Centre back","Left back","Right back"],excluding:[scorer])
            let midfielder = try player(["Centre midfield","Defensive midfield","Attacking midfield"],excluding:[scorer,defender])
            positions[defender] = (fromGoal(5600),3400); positions[midfielder] = (fromGoal(3300),3400)
            let start: LocalSpatialPoint = kind == .centralCombinationRun ? (LocalPitch.x(origin.x-direction*700),origin.y) : (origin.x,origin.y)
            positions[scorer] = start
            pass(.shortPass,defender,midfielder,positions[midfielder]!,15); pass(.shortPass,midfielder,scorer,start,14)
            if kind == .centralCombinationRun { run(scorer) }
        } else if kind == .longBall {
            let defender = try player(["Centre back","Left back","Right back","Goalkeeper"],excluding:[scorer])
            positions[defender] = (fromGoal(6500),roster[defender]!.y); pass(.highBall,defender,scorer,(origin.x,origin.y),28,330)
        } else if kind.isDirectFreeKick { wall = (LocalPitch.x(origin.x+direction*700),origin.y) }
        else if kind != .penalty {
            let first = try player(["Centre midfield","Defensive midfield"],excluding:[scorer])
            let second = try player(["Attacking midfield","Centre forward","Left midfield","Right midfield"],excluding:[scorer,first])
            positions[first] = (fromGoal(4200),2700); positions[second] = (fromGoal(2500),4050)
            pass(.shortPass,first,second,positions[second]!,14); pass(.shortPass,second,scorer,(origin.x,origin.y),14)
        }
        let upper = sequenceNumber(action)%2 == 0, outcome = LocalAttemptOutcome(rawValue:action.matchString("outcome")) ?? .goal
        let target: (x:Int,y:Int,height:Int)
        switch outcome {
        case .wide:target = (goalX,upper ? 2350 : 4450,90); case .over:target = (goalX,3400,520)
        case .post:target = (goalX,upper ? 3040 : 3760,80); case .crossbar:target = (goalX,3400,260)
        case .blocked:target = (LocalPitch.x(origin.x+direction*750),LocalPitch.y(origin.y+(upper ? -180 : 180)),70)
        case .deflected:target = (goalX,upper ? 3150 : 3650,150)
        case .saved:target = (LocalPitch.x(goalX-direction*250),upper ? 3250 : 3550,120)
        case .goal,.ownGoal:target = (goalX,upper ? 3250 : 3550,80)
        }
        let keeper = outcome == .saved ? roster.ordered.first { $0.active && $0.side != side && $0.role == "Goalkeeper" }?.key : nil
        if let keeper = keeper { positions[keeper] = (target.x,target.y) }
        steps.append(LocalGoalStep(action:kind.isDirectFreeKick ? "free-kick" : kind == .penalty ? "penalty" : "shot",from:scorer,to:keeper,x:target.x,y:target.y,duration:16,height:max(target.height,kind.isDirectFreeKick ? 180 : 0)))
        return LocalGoalSequence(type:kind,positions:positions,steps:steps,wall:wall)
    }
    static func schedule(_ sequence: LocalGoalSequence, tick: Int) -> [LocalGoalStage] {
        var cursor = tick-sequence.steps.reduce(0) { $0+$1.duration }-max(0,sequence.steps.count-1)*2
        return sequence.steps.map { step in let arrival = cursor+step.duration; let stage = LocalGoalStage(step:step,launch:cursor,arrival:arrival); cursor = arrival+2; return stage }
    }
}
