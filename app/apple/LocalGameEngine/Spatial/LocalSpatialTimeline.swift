import Foundation

internal extension LocalSpatialSimulation {
    func plannedTimeline(_ source: [LocalMatchAction]) throws -> [LocalMatchAction] {
        var timeline = source
        for side in ["home","away"] {
            let selection = selections[side]!, plans = selection.plannedSubstitutions
            if plans.isEmpty { continue }
            guard plans.count <= 3 else { throw Failure.tooManySubstitutions }
            var active = selection.starting, bench = selection.bench
            guard let template = timeline.firstIndex(where:{ $0.matchString("side") == side && $0.matchString("outcome") == "substitution" }) else { continue }
            for (planIndex,value) in plans.enumerated() {
                guard let plan = value.object else { continue }
                let outgoing = plan.matchInt("outgoing_player_key"), incoming = plan.matchInt("incoming_player_key")
                guard active.contains(outgoing), bench.contains(incoming), !active.contains(incoming) else { throw Failure.invalidSubstitution }
                let index: Int
                if planIndex == 0 { index = template } else { timeline.append(timeline[template]); index = timeline.count-1 }
                guard let inPlayer = persistent[incoming], let outPlayer = persistent[outgoing] else { throw Failure.malformedWorld }
                timeline[index]["player_key"] = n(incoming); timeline[index]["primary_player_id"] = n(incoming); timeline[index]["player_name"] = inPlayer["name"]!
                timeline[index]["replaced_player_key"] = n(outgoing); timeline[index]["replaced_player_name"] = outPlayer["name"]!
                let minute = plan.matchInt("earliest_minute")
                timeline[index]["minute"] = n(minute); timeline[index]["phase"] = n(min(8,max(1,(max(1,minute)-1)/15+1))); timeline[index]["planned"] = .bool(true)
                active = active.map { $0 == outgoing ? incoming : $0 }; bench.removeAll { $0 == incoming }
            }
        }
        timeline = timeline.enumerated().sorted { l,r in
            let left = [l.element.matchInt("minute"),l.element.matchInt("simulation_tick"),l.offset], right = [r.element.matchInt("minute"),r.element.matchInt("simulation_tick"),r.offset]
            return left.lexicographicallyPrecedes(right)
        }.map(\.element)
        var previous: LocalJSONValue = .null
        for index in timeline.indices {
            let id = LocalJSONValue.string(String(format:"A%03d",index+1))
            timeline[index]["action_id"] = id; timeline[index]["previous_action_id"] = previous; previous = id
        }
        return timeline
    }
    func initialPlayers() {
        for side in ["home","away"] {
            let selection = selections[side]!, roles = LocalMatchRules.roles(for:selection.formation)
            var occurrences: [String:Int] = [:]
            for (index,key) in selection.starting.enumerated() {
                let role = roles[index], occurrence = occurrences[role,default:0]; occurrences[role] = occurrence+1
                let anchor = LocalSpatialPositioning.anchor(role:role,occurrence:occurrence,side:side,attacking:false,tactics:tactics[side]!)
                roster.insert(LocalSpatialPlayer(key:key,side:side,role:role,x:anchor.x,y:anchor.y,targetX:anchor.x,targetY:anchor.y))
            }
        }
        LocalSpatialPositioning.marking(roster,home:tactics["home"]!,away:tactics["away"]!,assign:true)
    }
    func updateTargets(ball: LocalSpatialBall, attacking: String, phase: Int) {
        var ranks: [Int:Int] = [:]
        for side in ["home","away"] {
            let ranked = roster.ordered.filter { $0.active && $0.side == side && $0.role != "Goalkeeper" }.sorted { l,r in [LocalPitch.distance(l.x,l.y,ball.x,ball.y),l.key].lexicographicallyPrecedes([LocalPitch.distance(r.x,r.y,ball.x,ball.y),r.key]) }
            for (rank,player) in ranked.enumerated() { ranks[player.key] = rank }
        }
        var occurrences: [String:[String:Int]] = ["home":[:],"away":[:]]
        for player in roster.ordered where player.active {
            var personal = tactics[player.side]!
            for (key,value) in selections[player.side]!.individualTactics[player.key] ?? [:] { personal[key] = value }
            let occurrence = occurrences[player.side]![player.role,default:0]; occurrences[player.side]![player.role] = occurrence+1
            var anchor = LocalSpatialPositioning.anchor(role:player.role,occurrence:occurrence,side:player.side,attacking:player.side == attacking,tactics:personal,swapped:endsSwapped(phase))
            let owns = ball.owner == player.key, ownHalf = direction(player.side,phase:phase) == 1 ? ball.x <= LocalPitch.length/2 : ball.x >= LocalPitch.length/2
            let full = personal["defence"] == "full-pitch", push = personal["positioning"] == "push-forward"
            if player.side != attacking { anchor.x = LocalPitch.x(anchor.x+direction(player.side,phase:phase)*LocalSpatialPositioning.pressingAdvance(player.role,full:full,push:push)) }
            let attraction = LocalSpatialPositioning.attraction(player.role,rank:ranks[player.key] ?? 10,owns:owns,attacking:player.side == attacking,full:full,ownHalf:ownHalf,push:push)
            player.targetX = LocalPitch.x((anchor.x*(100-attraction)+ball.x*attraction)/100); player.targetY = LocalPitch.y((anchor.y*(100-attraction)+ball.y*attraction)/100)
            if player.side != attacking && personal["offside"] == "offside-trap" && ["Left back","Centre back","Right back"].contains(player.role) { player.targetX = LocalPitch.x(player.targetX+direction(player.side,phase:phase)*350) }
        }
        for side in ["home","away"] {
            let defenders = roster.ordered.filter { $0.active && $0.side == side && ["Left back","Centre back","Right back"].contains($0.role) }
            if defenders.count < 2 { continue }
            let line = LocalSpatialPositioning.defensiveLine(defenders.map(\.targetX)), trap = tactics[side]!["offside"] == "offside-trap"
            for defender in defenders { defender.targetX = LocalPitch.x(LocalSpatialPositioning.align(defender.targetX,line:line,trap:trap)) }
        }
        for player in roster.ordered where player.active && player.side != attacking {
            guard let key = player.markingTarget, let target = roster[key], target.active else { continue }
            let position = LocalSpatialPositioning.markingPosition(base:(player.targetX,player.targetY),opponent:(target.x,target.y),role:player.role,direction:direction(player.side,phase:phase))
            player.targetX = position.x; player.targetY = position.y
        }
        let targets = roster.ordered.filter { $0.active && $0.side != attacking }.map(\.targetX)
        for player in roster.ordered where player.active && player.side == attacking && ["Attacking midfield","Left wing","Right wing","Centre forward","Striker"].contains(player.role) {
            player.targetX = LocalPitch.x(LocalSpatialPositioning.keepOnside(player.targetX,ballX:ball.x,opponents:targets,direction:direction(attacking,phase:phase)))
        }
    }
    func shapeChance(actor: LocalSpatialPlayer, origin: LocalGoalOrigin, direction: Int) {
        actor.targetX = origin.x; actor.targetY = origin.y
        func nearby(_ players: [LocalSpatialPlayer]) -> [LocalSpatialPlayer] { players.sorted { l,r in [LocalPitch.distance(l.x,l.y,origin.x,origin.y),l.key].lexicographicallyPrecedes([LocalPitch.distance(r.x,r.y,origin.x,origin.y),r.key]) } }
        let support = nearby(roster.ordered.filter { $0.active && $0.side == actor.side && $0.key != actor.key && $0.role != "Goalkeeper" })
        let supportOffsets = [(-550,-850),(-900,850),(-1450,0)]
        for (index,player) in support.prefix(3).enumerated() { player.targetX = LocalPitch.x(origin.x+supportOffsets[index].0*direction); player.targetY = LocalPitch.y(origin.y+supportOffsets[index].1) }
        let defenders = nearby(roster.ordered.filter { $0.active && $0.side != actor.side && $0.role != "Goalkeeper" })
        let offsets = [(250,-420),(420,420),(720,-1050),(850,1050)]
        for (index,player) in defenders.prefix(4).enumerated() { player.targetX = LocalPitch.x(origin.x+offsets[index].0*direction); player.targetY = LocalPitch.y(origin.y+offsets[index].1) }
    }
    func shapeSequence(_ sequence: LocalGoalSequence, schedule: [LocalGoalStage], tick: Int, attacking: String) {
        for (key,position) in sequence.positions { if let player = roster[key], player.active { player.targetX = position.x; player.targetY = position.y } }
        for stage in schedule where stage.step.action == "run" && tick >= stage.launch { if let player = roster[stage.step.from] { player.targetX = stage.step.x; player.targetY = stage.step.y } }
        guard let wall = sequence.wall else { return }
        let defenders = roster.ordered.filter { $0.active && $0.side != attacking && $0.role != "Goalkeeper" }.sorted { l,r in [LocalPitch.distance(l.x,l.y,wall.x,wall.y),l.key].lexicographicallyPrecedes([LocalPitch.distance(r.x,r.y,wall.x,wall.y),r.key]) }
        for (index,player) in defenders.prefix(4).enumerated() { player.targetX = wall.x; player.targetY = LocalPitch.y(wall.y+[-225,-75,75,225][index]) }
    }
}
