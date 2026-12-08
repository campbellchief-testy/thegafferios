import Foundation

internal extension LocalCompatibilitySimulation {
    func n(_ value: Int) -> LocalJSONValue { .integer(Int64(value)) }
    func point(_ x: Int, _ y: Int) -> LocalJSONValue { .object(["x":n(x),"y":n(y)]) }
    func chanceModifier(_ side: String) -> Int { max(-12,min(12,strengths[side]!.tacticalProfile.chanceCreation+strengths[opponent(side)]!.tacticalProfile.defensiveExposure)) }
    func outcome(_ roll: Int) -> String {
        roll < 22 ? "goal" : roll < 36 ? "save" : roll < 42 ? "corner" : roll < 45 ? "offside" : roll < 51 ? "foul" : roll < 56 ? "yellow-card" : roll == 56 ? "red-card" : roll == 57 ? "injury" : "build-up"
    }
    func skillWeight(_ skill: String) -> Int { ["Ace":10,"Supremo":9,"Superb":8,"Excellent":7,"Very good":6,"Good":5,"Not bad":4,"Bad":3,"Terrible":2][skill] ?? 1 }
    func participant(side: String, outcome: String) throws -> Int {
        let eligible = onPitch[side]!.filter { key in
            if !["goal","save"].contains(outcome) { return true }
            return (roles[side]![key] ?? players[key]!.matchString("position")) != "Goalkeeper" && players[key]!.matchString("position") != "Goalkeeper"
        }
        var weighted: [Int] = []
        if outcome == "injury" {
            for key in eligible { weighted += Array(repeating:key,count:1+max(0,255-players[key]!.matchInt("fitness"))/40) }
        } else if outcome == "goal" {
            for key in eligible { weighted += Array(repeating:key,count:skillWeight(skillProfile(key)["Shooting accuracy"] ?? "Good")) }
        } else { weighted = eligible }
        guard !weighted.isEmpty else { throw Failure.missingParticipant }
        return weighted[Int(try rng.between(0,Int64(weighted.count-1)))]
    }
    func specialist(side: String, skill: String) throws -> Int {
        var candidates = onPitch[side]!.filter { players[$0]!.matchString("position") != "Goalkeeper" }
        if candidates.isEmpty { candidates = onPitch[side]! }
        var weighted: [Int] = []
        for key in candidates { weighted += Array(repeating:key,count:skillWeight(skillProfile(key)[skill] ?? "Good")) }
        guard !weighted.isEmpty else { throw Failure.missingParticipant }
        return weighted[Int(try rng.between(0,Int64(weighted.count-1)))]
    }
    func bestSpecialist(side: String, skill: String, rng: inout SeededRandom) throws -> Int {
        var candidates = onPitch[side]!.filter { players[$0]!.matchString("position") != "Goalkeeper" }
        if candidates.isEmpty { candidates = onPitch[side]! }
        guard !candidates.isEmpty else { throw Failure.missingParticipant }
        let ratings = candidates.map { skillWeight(skillProfile($0)[skill] ?? "Good") }, best = ratings.max()!
        let specialists = candidates.enumerated().filter { ratings[$0.offset] == best }.map(\.element)
        return specialists[Int(try rng.between(0,Int64(specialists.count-1)))]
    }
    func chancePattern(_ original: LocalMatchAction, type: LocalGoalType, side: String, scorer: Int, rng: inout SeededRandom) throws -> LocalMatchAction {
        var action = original
        action["chance_type"] = .string(type.rawValue); action["chance_type_label"] = .string(type.label)
        if ["goal","own-goal"].contains(action.matchString("outcome")) { action["goal_type"] = .string(type.rawValue); action["goal_type_label"] = .string(type.label) }
        if let assist = try LocalGoalPatterns.assist(type:type,playerKeys:onPitch[side]!,roles:roles[side]!,scorer:scorer,rng:&rng) { action["assist_player_key"] = n(assist); action["assist_player_name"] = players[assist]!["name"]! }
        return action
    }
    func mentality(_ value: String) -> Int { ["defensive": -8,"cautious": -4,"attacking":5,"all-out":9][value] ?? 0 }
    func tacticalControl(_ t: [String:String]) -> Int {
        (t["possession"] == "keep-ball" ? 4 : -2)+(t["passing"] == "short-passes" ? 3 : -3)+(t["defence"] == "full-pitch" ? 2 : 0)+(t["positioning"] == "stay-back" ? 1 : -1)
    }
    func retention(_ t: [String:String], against: [String:String]) -> Int { max(0,min(4,1+(t["possession"] == "keep-ball" ? 2 : 0)+(t["passing"] == "short-passes" ? 1 : 0)-(against["defence"] == "full-pitch" ? 1 : 0))) }
    func homeControl(score: Int, phase: Int) -> Int {
        var value = 52+(strengths["home"]!.midfield-strengths["away"]!.midfield)/8+tacticalControl(tactics["home"]!)-tacticalControl(tactics["away"]!)+strengths["home"]!.tacticalProfile.control-strengths["away"]!.tacticalProfile.control+(mentality(selections["home"]!.mentality)-mentality(selections["away"]!.mentality))/4+(onPitch["home"]!.count-onPitch["away"]!.count)*3-score*min(4,max(0,phase-3))
        if previousPossession == "home" { value += retention(tactics["home"]!,against:tactics["away"]!) }
        else if previousPossession == "away" { value -= retention(tactics["away"]!,against:tactics["home"]!) }
        return max(30,min(70,value))
    }
    func recordPossession(side: String, outcome: String, score: Int) {
        sequences[side]! += 1; possessionTime["home"]! += 7; possessionTime["away"]! += 7
        let t = tactics[side]!, other = tactics[opponent(side)]!
        var duration = 6+(t["possession"] == "keep-ball" ? 2 : -1)+(t["passing"] == "short-passes" ? 1 : -1)-(other["defence"] == "full-pitch" ? 1 : 0)+(outcome == "build-up" ? 2 : 0)
        let leading = (side == "home" && score > 0)||(side == "away" && score < 0), trailing = (side == "home" && score < 0)||(side == "away" && score > 0)
        if leading && t["positioning"] == "stay-back" { duration += 1 } else if trailing && t["positioning"] == "push-forward" { duration -= 1 }
        possessionTime[side]! += max(3,min(11,duration))
    }
    func action(phase: Int, minute: Int, side: String, outcome: String, importance: String, playerKey: Int, replaced: Int? = nil, fatigue: Int) throws -> LocalMatchAction {
        actionNumber += 1
        let zone = ["defensive third","middle third","attacking third","penalty area"][Int(try rng.between(0,3))]
        let zoneX = ["defensive third":27,"middle third":50,"attacking third":72][zone] ?? 88
        let actorX = side == "home" ? zoneX : 100-zoneX, actorY = 18+Int(rng.next()%65)
        let target = targetCoordinates(outcome:outcome,x:actorX,y:actorY,direction:side == "home" ? 1 : -1)
        return ["action_id":.string(String(format:"A%03d",actionNumber)),"possession_id":.string(String(format:"P%03d",(actionNumber+1)/2)),"previous_action_id":previousAction.map(LocalJSONValue.string) ?? .null,"simulation_tick":n(actionNumber),"phase":n(phase),"minute":n(minute),"period":.string(phase <= 3 ? "first-half" : phase <= 6 ? "second-half" : "extra-time"),"side":.string(side),"club_name":club(side)["name"]!,"player_key":n(playerKey),"primary_player_id":n(playerKey),"commentary_id":n(commentaryID(outcome)),"player_name":players[playerKey]!["name"]!,"replaced_player_key":replaced.map(n) ?? .null,"replaced_player_name":replaced.map { players[$0]!["name"]! } ?? .null,"zone":.string(zone),"actor_position":point(actorX,actorY),"ball_from":point(actorX,actorY),"ball_to":point(target.0,target.1),"player_positions":.array(playerPositions(active:playerKey,side:side,x:actorX,y:actorY,target:target,tick:actionNumber).map(LocalJSONValue.object)),"restart":["corner":"corner","foul":"free-kick","yellow-card":"free-kick","red-card":"free-kick","offside":"offside"][outcome].map(LocalJSONValue.string) ?? .null,"chance_quality":.string(importance == "critical" ? "clear-cut" : importance == "major" ? "good" : importance == "promising" ? "half-chance" : "none"),"fatigue_penalty":n(fatigue),"outcome":.string(outcome),"importance":.string(importance)]
    }
    func anchor(_ role: String, occurrence: Int) -> (Int,Int) {
        switch role {
        case "Goalkeeper":return (6,50); case "Left back":return (23,18); case "Right back":return (23,82)
        case "Centre back":return (23,occurrence < 3 ? [36,64,50][occurrence] : 50)
        case "Defensive midfield":return (38,occurrence == 0 ? 42 : 58)
        case "Left midfield":return (48,18); case "Right midfield":return (48,82)
        case "Centre midfield":return (49,occurrence < 3 ? [32,68,50][occurrence] : 50)
        case "Attacking midfield":return (61,occurrence == 0 ? 40 : 60)
        case "Left wing":return (70,16); case "Right wing":return (70,84)
        case "Centre forward":return (74,occurrence == 0 ? 42 : 58)
        default:return (79,occurrence == 0 ? 39 : 61)
        }
    }
    func abbreviation(_ role: String) -> String { ["Goalkeeper":"GK","Left back":"LB","Right back":"RB","Centre back":"CB","Defensive midfield":"DM","Left midfield":"LM","Right midfield":"RM","Centre midfield":"CM","Attacking midfield":"AM","Left wing":"LW","Right wing":"RW","Centre forward":"CF","Striker":"ST"][role]! }
    func playerPositions(active: Int, side actionSide: String, x actorX: Int, y actorY: Int, target: (Int,Int), tick: Int) -> [LocalMatchAction] {
        var result: [LocalMatchAction] = []
        for side in ["home","away"] {
            var occurrences: [String:Int] = [:]
            for (index,key) in onPitch[side]!.enumerated() {
                let role = roles[side]![key] ?? players[key]!.matchString("position"), occurrence = occurrences[role,default:0]
                occurrences[role] = occurrence+1
                let (ownX,ownY) = anchor(role,occurrence:occurrence), baseX = side == "home" ? ownX : 100-ownX, baseY = side == "home" ? ownY : 100-ownY
                let keeper = role == "Goalkeeper", current = key == active, possession = side == actionSide
                let xi = keeper ? 0.04 : possession ? 0.34 : 0.22, yi = keeper ? 0.08 : possession ? 0.28 : 0.22
                let sx = keeper ? 0 : ((tick+index*2+(side == "home" ? 0 : 1))%5)-2, sy = keeper ? 0 : ((tick*2+index*3+(side == "home" ? 1 : 3))%7)-3
                var x = current ? actorX : LocalPHPNumber.round(Double(baseX)+Double(target.0-baseX)*xi+Double(sx))
                var y = current ? actorY : LocalPHPNumber.round(Double(baseY)+Double(target.1-baseY)*yi+Double(sy))
                if keeper && side != actionSide && [3,97].contains(target.0) { x = side == "home" ? 8 : 92; y = max(38,min(62,target.1)) }
                result.append(["player_key":n(key),"player_name":players[key]!["name"]!,"assigned_role":.string(abbreviation(role)),"side":.string(side),"x":n(max(3,min(97,x))),"y":n(max(7,min(93,y))),"active":.bool(current),"energy":n(max(0,255-tick-(current ? 3 : 0))),"state":n(current ? 5 : 0)])
            }
        }
        return result
    }
    func targetCoordinates(outcome: String, x: Int, y: Int, direction: Int) -> (Int,Int) {
        switch outcome {
        case "goal","save","penalty-kick-scored":return (direction == 1 ? 97 : 3,50)
        case "penalty-kick-missed":return (direction == 1 ? 97 : 3,35)
        case "corner":return (direction == 1 ? 97 : 3,y < 50 ? 4 : 96)
        case "substitution":return (50,96); case "stoppage":return (50,50)
        default:return (max(3,min(97,x+direction*13)),max(5,min(95,y+((y%23)-11))))
        }
    }
    func commentaryID(_ outcome: String) -> Int { ["goal":38,"own-goal":39,"save":29,"post":26,"crossbar":27,"blocked":30,"deflected":31,"over":40,"wide":41,"corner":45,"free-kick":58,"offside":54,"foul":53,"yellow-card":50,"red-card":51,"injury":52,"substitution":0,"stoppage":64][outcome] ?? 25 }
}
