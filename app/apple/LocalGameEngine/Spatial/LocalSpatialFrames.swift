import Foundation

internal extension LocalSpatialSimulation {
    func n(_ value: Int) -> LocalJSONValue { .integer(Int64(value)) }
    func point(_ x: Int, _ y: Int) -> LocalJSONValue { .object(["x":n(x),"y":n(y)]) }
    func endsSwapped(_ phase: Int) -> Bool { [4,5,6,8].contains(phase) }
    func direction(_ side: String, phase: Int) -> Int { (side == "home") != endsSwapped(phase) ? 1 : -1 }
    func abbreviation(_ role: String) -> String { ["Goalkeeper":"GK","Left back":"LB","Right back":"RB","Centre back":"CB","Defensive midfield":"DM","Left midfield":"LM","Right midfield":"RM","Centre midfield":"CM","Attacking midfield":"AM","Left wing":"LW","Right wing":"RW","Centre forward":"CF","Striker":"ST"][role]! }
    func frame(tick: Int, phase: Int, ball: LocalSpatialBall) -> LocalJSONValue {
        let active = roster.ordered.filter(\.active)
        let players: [LocalJSONValue]
        if compact { players = active.flatMap { [n($0.key),n(LocalPitch.percentX($0.x)),n(LocalPitch.percentY($0.y)),n($0.state),n($0.energy)] } }
        else { players = active.map { .object(["player_key":n($0.key),"x":n(LocalPitch.percentX($0.x)),"y":n(LocalPitch.percentY($0.y)),"facing":n(direction($0.side,phase:phase) == 1 ? 0 : 180),"state":n($0.state),"energy":n($0.energy),"assigned_role":.string(abbreviation($0.role))]) } }
        var value: LocalMatchAction = ["tick":n(tick),"match_second":n(tick/10),"phase":n(phase),"ball":.object(["x":n(LocalPitch.percentX(ball.x)),"y":n(LocalPitch.percentY(ball.y)),"z":n(ball.z),"state":.string(ball.kind),"action":.string(ball.action),"start_x":n(LocalPitch.percentX(ball.startX)),"start_y":n(LocalPitch.percentY(ball.startY)),"controlling_player_key":ball.owner.map(n) ?? .null]),"players":.array(players)]
        if compact { value["players_packed"] = .bool(true) }
        return .object(value)
    }
    func publicPositions(active: Int) -> [LocalJSONValue] {
        roster.ordered.filter(\.active).map { player in .object(["player_key":n(player.key),"player_name":persistent[player.key]?["name"] ?? .string(""),"assigned_role":.string(abbreviation(player.role)),"side":.string(player.side),"x":n(LocalPitch.percentX(player.x)),"y":n(LocalPitch.percentY(player.y)),"active":.bool(player.key == active),"energy":n(player.energy),"state":n(player.state)]) }
    }
    func nearest(x: Int, y: Int, side: String) throws -> LocalSpatialPlayer {
        guard let player = roster.ordered.filter({ $0.side == side && $0.active }).sorted(by:{ l,r in [LocalPitch.distance(l.x,l.y,x,y),l.key].lexicographicallyPrecedes([LocalPitch.distance(r.x,r.y,x,y),r.key]) }).first else { throw Failure.missingPlayer }
        return player
    }
    func settle(ball: LocalSpatialBall, action: LocalMatchAction, actor: LocalSpatialPlayer, tick: Int) {
        if ["goal","own-goal","wide","over","post","crossbar","corner","offside","foul","yellow-card","red-card","stoppage"].contains(action.matchString("outcome")) { ball.kind = "dead"; ball.owner = nil; ball.z = 0 }
        else { ball.control(owner:actor.key,x:ball.x,y:ball.y,tick:tick) }
    }
    func swapEnds(_ ball: LocalSpatialBall) {
        for player in roster.ordered { player.x = LocalPitch.length-player.x; player.targetX = LocalPitch.length-player.targetX }
        ball.x = LocalPitch.length-ball.x; ball.startX = LocalPitch.length-ball.startX; ball.targetX = LocalPitch.length-ball.targetX
    }
    func substitute(_ action: LocalMatchAction) {
        let incoming = action.matchInt("player_key"), outgoing = action.matchInt("replaced_player_key",default:-1)
        guard roster[incoming] == nil, let old = roster[outgoing] else { return }
        roster.remove(outgoing); roster.insert(LocalSpatialPlayer(key:incoming,side:old.side,role:old.role,x:old.x,y:old.y,targetX:old.targetX,targetY:old.targetY,markingTarget:old.markingTarget))
        LocalSpatialPositioning.marking(roster,home:tactics["home"]!,away:tactics["away"]!,assign:false)
    }
    func trajectoryDuration(fromX: Int, fromY: Int, toX: Int, toY: Int, action: LocalOpenPlay? = nil, tactics: [String:String] = [:]) -> Int {
        var speed = (action == .longPass || action == .highBall || action == .clearance) ? 250 : (action == .cross || action == .attempt) ? 230 : action == .run ? 120 : 180
        if tactics["possession"] == "pass-quickly" && action != .run { speed += 35 }
        return max(8,min(50,LocalPitch.distance(fromX,fromY,toX,toY)/speed))
    }
    func trajectoryAction(_ outcome: String) -> String {
        if ["goal","save","wide","over","post","crossbar","blocked","deflected","own-goal"].contains(outcome) { return "shot" }
        return outcome == "corner" ? "cross" : outcome == "free-kick" ? "free-kick" : "short-pass"
    }
    func trajectoryHeight(_ outcome: String) -> Int { ["corner","crossbar","over","clearance"].contains(outcome) ? 220 : 0 }
    func actionTargetX(_ action: LocalMatchAction) -> Int {
        if ["goal","own-goal","save","wide","over","post","crossbar","blocked","deflected","penalty-kick-scored","penalty-kick-missed"].contains(action.matchString("outcome")) { return direction(action.matchString("side"),phase:action.matchInt("phase")) == 1 ? LocalPitch.length : 0 }
        return LocalPitch.x(LocalPHPNumber.round(Double(action["ball_to"]!["x"]!.integer!)*Double(LocalPitch.length)/100))
    }
}
