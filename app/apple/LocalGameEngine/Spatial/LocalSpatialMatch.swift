import Foundation

public enum LocalSpatialMatch {
    public static func play(world: LocalWorldState, homeClubKey: Int, awayClubKey: Int, home: LocalMatchSelection, away: LocalMatchSelection, seed: Int64, knockout: Bool = false, twoLegContext: LocalTwoLegContext? = nil) throws -> LocalJSONValue {
        let simulation = try LocalSpatialSimulation(world:world,home:home,away:away,compatibility:LocalCompatibilityMatch.play(world:world,homeClubKey:homeClubKey,awayClubKey:awayClubKey,home:home,away:away,seed:seed,knockout:knockout,twoLegContext:twoLegContext))
        return try simulation.play()
    }
}
internal final class LocalSpatialSimulation {
    enum Failure: Error { case malformedWorld, missingPlayer, tooManySubstitutions, invalidSubstitution, emptyGoalSequence, divergentScore }
    let selections: [String:LocalMatchSelection], tactics: [String:[String:String]], compact: Bool
    let persistent: [Int:[String:LocalJSONValue]], roster = LocalSpatialRoster()
    var profiles: [Int:[String:String]] = [:], result: LocalMatchAction, sourceTimeline: [LocalMatchAction]
    var rng: SeededRandom
    init(world: LocalWorldState, home: LocalMatchSelection, away: LocalMatchSelection, compatibility: LocalJSONValue) throws {
        guard let values = world.state["players"]?.array, let rawResult = compatibility.object, let timeline = rawResult["timeline"]?.array, let seed = rawResult["final_seed"]?.integer else { throw Failure.malformedWorld }
        var map: [Int:[String:LocalJSONValue]] = [:]
        for value in values { guard let player = value.object, let key = player["player_key"]?.integer else { throw Failure.malformedWorld }; map[Int(key)] = player }
        self.persistent = map; self.selections = ["home":home,"away":away]; self.tactics = ["home":LocalTeamTactics.normalize(home.tactics),"away":LocalTeamTactics.normalize(away.tactics)]; self.compact = home.compactFrames
        self.result = rawResult; self.sourceTimeline = timeline.compactMap(\.object); self.rng = SeededRandom(seed:seed)
        guard sourceTimeline.count == timeline.count else { throw Failure.malformedWorld }
    }
    func profile(_ key: Int) -> [String:String] {
        if let value = profiles[key] { return value }
        let value = LocalMatchSkills.profile(persistent[key]!); profiles[key] = value; return value
    }
    func play() throws -> LocalJSONValue {
        let timeline = try plannedTimeline(sourceTimeline)
        sourceTimeline = []
        for key in ["timeline","frames","goals","cards","injuries","substitutions"] { result.removeValue(forKey:key) }
        initialPlayers()
        let first = selections["home"]!.starting[0]
        guard let firstPlayer = roster[first] else { throw Failure.missingPlayer }
        let ball = LocalSpatialBall(owner:first,x:firstPlayer.x,y:firstPlayer.y,tick:0)
        var frames = [frame(tick:0,phase:1,ball:ball)], tick = 0, phase = 1, spatialTimeline: [LocalMatchAction] = []
        for original in timeline {
            var action = original
            let actionPhase = action.matchInt("phase"), side = action.matchString("side")
            if endsSwapped(phase) != endsSwapped(actionPhase) { swapEnds(ball); frames.append(frame(tick:tick,phase:actionPhase,ball:ball)) }
            phase = actionPhase
            var actionTick = max(tick+10,action.matchInt("minute")*60*10), playerKey = action.matchInt("player_key")
            if roster[playerKey] == nil && action.matchString("outcome") == "substitution" { substitute(action) }
            if roster[playerKey] == nil {
                let replacement = try nearest(x:ball.x,y:ball.y,side:side); playerKey = replacement.key
                action["player_key"] = n(playerKey); action["primary_player_id"] = n(playerKey); action["player_name"] = persistent[playerKey]!["name"]!
            }
            guard let actor = roster[playerKey] else { throw Failure.missingPlayer }
            var actorTactics = tactics[side]!
            for (key,value) in selections[side]!.individualTactics[playerKey] ?? [:] { actorTactics[key] = value }
            let otherTactics = tactics[side == "home" ? "away" : "home"]!, attackDirection = direction(side,phase:actionPhase)
            let decision = action.matchString("outcome") == "build-up" ? try LocalSpatialPossession.resolve(actor,roster:roster,profile:profile,tactics:actorTactics,opponent:otherTactics,direction:attackDirection,rng:&rng) : nil
            let origin = LocalAttemptOutcome(rawValue:action.matchString("outcome")) != nil ? LocalSpatialGoals.origin(action,direction:attackDirection) : nil
            let sequence = try origin.map { try LocalSpatialGoals.plan(action,roster:roster,origin:$0,direction:attackDirection) }
            var targetX = decision?.targetX ?? actionTargetX(action), targetY = decision?.targetY ?? LocalPitch.y(LocalPHPNumber.round(Double(action["ball_to"]!["y"]!.integer!)*Double(LocalPitch.width)/100))
            let finalAttempt = sequence?.steps.last
            if let sequence = sequence {
                guard let attempt = sequence.steps.last else { throw Failure.emptyGoalSequence }; targetX = attempt.x; targetY = attempt.y
            }
            let trajectory = decision?.action.rawValue ?? trajectoryAction(action.matchString("outcome"))
            var schedule: [LocalGoalStage] = [], approachDuration = 20
            if let sequence = sequence {
                for (key,position) in sequence.positions {
                    guard let player = roster[key] else { continue }
                    approachDuration = max(approachDuration,(LocalPitch.distance(player.x,player.y,position.x,position.y)+23)/24)
                }
                let duration = sequence.steps.reduce(0) { $0+$1.duration }+max(0,sequence.steps.count-1)*2
                actionTick = max(actionTick,tick+approachDuration+duration)
                schedule = LocalSpatialGoals.schedule(sequence,tick:actionTick)
            }
            let trajectoryStartX = origin?.x ?? ball.x, trajectoryStartY = origin?.y ?? ball.y
            let launch = schedule.last?.launch ?? max(tick+1,actionTick-trajectoryDuration(fromX:trajectoryStartX,fromY:trajectoryStartY,toX:targetX,toY:targetY,action:decision?.action,tactics:actorTactics))
            var setupPass: Int?, controlTick: Int?, possessionSetup: Int?, carry: LocalSpatialPoint?
            if sequence == nil && trajectory == "shot" && ball.owner != actor.key && launch-tick >= 10 {
                let duration = max(6,min(16,trajectoryDuration(fromX:ball.x,fromY:ball.y,toX:actor.x,toY:actor.y)))
                setupPass = max(tick+1,launch-duration-1)
            }
            if let decision = decision {
                controlTick = max(tick+1,launch-decision.releaseDelay)
                if ball.owner != actor.key && controlTick!-tick >= 5 {
                    let duration = min(8,max(4,controlTick!-tick-1)); possessionSetup = max(tick+1,controlTick!-duration)
                }
                if decision.releaseDelay > 2 { carry = (LocalPitch.x(actor.x+attackDirection*650),LocalPitch.y(actor.y+(LocalSpatialGoals.sequenceNumber(action)%2 == 0 ? 180 : -180))) }
            }
            let approachTick = schedule.first.map { max(tick+1,$0.launch-approachDuration) }
            let frameStart = frames.count-1
            var playFrameStart: Int?
            while tick < actionTick {
                tick += 1
                let playStart = min(schedule.first?.launch ?? Int.max,launch-20,setupPass ?? launch,possessionSetup ?? controlTick ?? launch)
                let inside = tick >= playStart, attacking = ball.owner.flatMap { roster[$0]?.side } ?? side, interval = inside ? 2 : 10
                let goalMovement = approachTick.map { tick >= $0 } ?? false, goalSprint = approachTick.map { tick >= max($0,launch-80) } ?? false
                if tick == 1 || tick == actionTick || tick == approachTick || tick%interval == 0 {
                    updateTargets(ball:ball,attacking:attacking,phase:actionPhase)
                    if goalMovement, let origin = origin, let sequence = sequence { shapeChance(actor:actor,origin:origin,direction:attackDirection); shapeSequence(sequence,schedule:schedule,tick:tick,attacking:actor.side) }
                }
                if let carry = carry, let control = controlTick, tick >= control && tick < launch { actor.targetX = carry.x; actor.targetY = carry.y }
                if decision?.action == .run && tick >= launch { actor.targetX = targetX; actor.targetY = targetY }
                for player in roster.ordered { player.move(fitness:persistent[player.key]?.matchInt("fitness",default:128) ?? 128,sprinting:player.key == playerKey && (goalSprint || tick >= launch-20),manMarking:player.markingTarget != nil) }
                if tick == setupPass { ball.launch("short-pass",receiver:actor.key,targetX:actor.x,targetY:actor.y,tick:tick,duration:max(1,launch-tick-1),height:0) }
                if tick == possessionSetup { ball.launch("short-pass",receiver:actor.key,targetX:actor.x,targetY:actor.y,tick:tick,duration:max(1,controlTick!-tick),height:0) }
                if tick == controlTick && possessionSetup == nil { ball.control(owner:actor.key,x:actor.x,y:actor.y,tick:tick); if carry != nil { ball.action = "run" } }
                let launched = schedule.first { $0.launch == tick }
                if let launched = launched {
                    let step = launched.step
                    guard let source = roster[step.from] else { throw Failure.missingPlayer }
                    ball.control(owner:source.key,x:source.x,y:source.y,tick:tick)
                    if step.action == "run" { source.targetX = step.x; source.targetY = step.y; ball.action = "run" }
                    else { ball.launch(step.action,receiver:step.to,targetX:step.x,targetY:step.y,tick:tick,duration:step.duration,height:step.height) }
                } else if sequence == nil && tick == launch {
                    if trajectory == "shot" { ball.control(owner:actor.key,x:actor.x,y:actor.y,tick:tick) }
                    if trajectory == "run" { ball.control(owner:actor.key,x:actor.x,y:actor.y,tick:tick); ball.action = "run" }
                    else { ball.launch(trajectory,receiver:decision?.targetKey,targetX:targetX,targetY:targetY,tick:tick,duration:max(1,actionTick-tick),height:trajectoryHeight(action.matchString("outcome"))) }
                }
                let arrived = ball.advance(tick)
                if ball.kind == "controlled", let key = ball.owner, let owner = roster[key] { ball.x = owner.x; ball.y = owner.y }
                let arrival = schedule.first { $0.arrival == tick }
                if let arrival = arrival, tick < actionTick {
                    if let key = arrival.step.to, let receiver = roster[key] { ball.control(owner:key,x:receiver.x,y:receiver.y,tick:tick) }
                } else if arrived && tick < actionTick {
                    if (setupPass != nil || possessionSetup != nil) && tick < launch { ball.control(owner:actor.key,x:actor.x,y:actor.y,tick:tick); if carry != nil { ball.action = "run" } }
                    else { ball.kind = "loose" }
                }
                let capture = inside && (tick%5 == 0 || tick == setupPass || tick == possessionSetup || tick == controlTick || tick == launch || launched != nil || arrival != nil)
                if capture || tick%300 == 0 || tick == actionTick { frames.append(frame(tick:tick,phase:actionPhase,ball:ball)); if inside && playFrameStart == nil { playFrameStart = frames.count-1 } }
            }
            let settlementKey = decision.flatMap { $0.retained ? $0.targetKey : $0.opponentKey }
            var settlement = settlementKey.flatMap { roster[$0] } ?? actor
            if action.matchString("outcome") == "save", let key = finalAttempt?.to, let keeper = roster[key] { settlement = keeper }
            settle(ball:ball,action:action,actor:settlement,tick:tick)
            if action.matchString("outcome") == "save" { frames[frames.count-1] = frame(tick:tick,phase:actionPhase,ball:ball) }
            var spatial = action
            spatial["simulation_tick"] = n(tick)
            spatial["actor_position"] = origin.map { point(LocalPitch.percentX($0.x),LocalPitch.percentY($0.y)) } ?? point(LocalPitch.percentX(actor.x),LocalPitch.percentY(actor.y))
            spatial["ball_from"] = point(LocalPitch.percentX(ball.startX),LocalPitch.percentY(ball.startY)); spatial["ball_to"] = point(LocalPitch.percentX(targetX),LocalPitch.percentY(targetY)); spatial["player_positions"] = .array(publicPositions(active:playerKey))
            spatial["frame_start"] = n(frameStart); spatial["play_frame_start"] = n(playFrameStart ?? frameStart); spatial["frame_end"] = n(frames.count-1)
            if let sequence = sequence {
                let steps: [LocalJSONValue] = sequence.steps.map { step in .object(["action":.string(step.action),"from_player_key":n(step.from),"from_player_name":persistent[step.from]!["name"]!,"to_player_key":step.to.map(n) ?? .null,"to_player_name":step.to.map { persistent[$0]!["name"]! } ?? .null]) }
                spatial["chance_sequence"] = .array(steps); if ["goal","own-goal"].contains(action.matchString("outcome")) { spatial["goal_sequence"] = .array(steps) }
            }
            if action.matchString("outcome").hasPrefix("penalty-kick-") { for key in ["actor_position","ball_from","ball_to","player_positions"] { spatial[key] = action[key]! } }
            else if action.matchString("chance_type") == "penalty" { for key in ["actor_position","ball_from","ball_to"] { spatial[key] = action[key]! } }
            if let decision = decision {
                spatial["spatial_action"] = .string(decision.action.rawValue); spatial["secondary_player_key"] = decision.targetKey.map(n) ?? .null; spatial["secondary_player_name"] = decision.targetKey.map { persistent[$0]!["name"]! } ?? .null
                spatial["possession_result"] = .string(decision.retained ? "retained" : "intercepted"); spatial["opponent_player_key"] = decision.opponentKey.map(n) ?? .null
                spatial["tactical_context"] = .object(["tempo":.string(decision.tempo),"release_delay_ticks":n(decision.releaseDelay),"pressure":.string(decision.pressure),"positioning":.string(actorTactics["positioning"]!),"passing":.string(actorTactics["passing"]!),"opponent_marking":.string(otherTactics["marking"]!),"opponent_aggression":.string(otherTactics["aggression"]!)])
            }
            spatialTimeline.append(spatial)
            if action.matchString("outcome") == "substitution" { substitute(action) }
            if action.matchString("outcome") == "red-card" { roster[playerKey]!.dismissed = true; LocalSpatialPositioning.marking(roster,home:tactics["home"]!,away:tactics["away"]!,assign:false) }
            if action.matchString("outcome") == "injury" { roster[playerKey]!.impairment = min(160,roster[playerKey]!.impairment+96) }
        }
        result["engine_version"] = .string("spatial_v1"); result["timeline"] = .array(spatialTimeline.map(LocalJSONValue.object)); result["frames"] = .array(frames); result["final_seed"] = n(Int(rng.state))
        let goals = spatialTimeline.filter { ["goal","own-goal"].contains($0.matchString("outcome")) }
        result["goals"] = .array(goals.map(LocalJSONValue.object)); result["cards"] = .array(spatialTimeline.filter { ["yellow-card","red-card"].contains($0.matchString("outcome")) }.map(LocalJSONValue.object)); result["injuries"] = .array(spatialTimeline.filter { $0.matchString("outcome") == "injury" }.map(LocalJSONValue.object)); result["substitutions"] = .array(spatialTimeline.filter { $0.matchString("outcome") == "substitution" }.map(LocalJSONValue.object))
        guard goals.filter({ $0.matchString("side") == "home" }).count == result.matchInt("home_goals"), goals.filter({ $0.matchString("side") == "away" }).count == result.matchInt("away_goals") else { throw Failure.divergentScore }
        return .object(result)
    }
}
