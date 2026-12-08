import Foundation

public struct LocalMatchSelection: Equatable {
    public let starting: [Int], bench: [Int], formation: String, mentality: String
    public let tactics: [String:String], individualTactics: [Int:[String:String]]
    public let plannedSubstitutions: [LocalJSONValue]
    public let userControlled: Bool, compactFrames: Bool
    public init(starting: [Int], bench: [Int], formation: String, mentality: String = "balanced", tactics: [String:String] = [:], individualTactics: [Int:[String:String]] = [:], plannedSubstitutions: [LocalJSONValue] = [], userControlled: Bool = false, compactFrames: Bool = false) {
        self.starting = starting; self.bench = bench; self.formation = formation; self.mentality = mentality
        self.tactics = tactics; self.individualTactics = individualTactics; self.plannedSubstitutions = plannedSubstitutions
        self.userControlled = userControlled; self.compactFrames = compactFrames
    }
}
public struct LocalTwoLegContext: Equatable {
    public let firstLegHome: Int, firstLegAway: Int
    public init(firstLegHome: Int, firstLegAway: Int) { self.firstLegHome = firstLegHome; self.firstLegAway = firstLegAway }
    public func needsDecider(home: Int, away: Int) -> Bool {
        firstLegAway+home == firstLegHome+away && firstLegAway == away
    }
}
public enum LocalCompatibilityMatch {
    public static func play(world: LocalWorldState, homeClubKey: Int, awayClubKey: Int, home: LocalMatchSelection, away: LocalMatchSelection, seed: Int64, knockout: Bool = false, twoLegContext: LocalTwoLegContext? = nil) throws -> LocalJSONValue {
        try LocalCompatibilitySimulation(world:world,homeClubKey:homeClubKey,awayClubKey:awayClubKey,home:home,away:away,seed:seed,knockout:knockout,twoLegContext:twoLegContext).play()
    }
}
internal typealias LocalMatchAction = [String:LocalJSONValue]
internal final class LocalCompatibilitySimulation {
    enum Failure: Error { case malformedWorld, divergentScore, missingParticipant }
    let world: LocalWorldState, homeClubKey: Int, awayClubKey: Int, seed: Int64, knockout: Bool, twoLegContext: LocalTwoLegContext?
    let selections: [String:LocalMatchSelection], strengths: [String:LocalTeamStrength], tactics: [String:[String:String]]
    let players: [Int:[String:LocalJSONValue]], clubs: [[String:LocalJSONValue]]
    var profiles: [Int:[String:String]] = [:]
    var rng: SeededRandom, onPitch: [String:[Int]], roles: [String:[Int:String]], benches: [String:[Int]]
    var scores = ["home":0,"away":0], sequences = ["home":0,"away":0], possessionTime = ["home":0,"away":0]
    var previousPossession: String?, timeline: [LocalMatchAction] = [], yellowCards: Set<Int> = [], redCards = ["home":0,"away":0]
    var injuryCount = 0, actionNumber = 0, previousAction: String?
    init(world: LocalWorldState, homeClubKey: Int, awayClubKey: Int, home: LocalMatchSelection, away: LocalMatchSelection, seed: Int64, knockout: Bool, twoLegContext: LocalTwoLegContext?) throws {
        try LocalLineupValidator.validate(world:world,clubKey:homeClubKey,starting:home.starting,bench:home.bench,formation:home.formation)
        try LocalLineupValidator.validate(world:world,clubKey:awayClubKey,starting:away.starting,bench:away.bench,formation:away.formation)
        guard let values = world.state["players"]?.array, let clubValues = world.state["clubs"]?.array else { throw Failure.malformedWorld }
        var playerMap: [Int:[String:LocalJSONValue]] = [:]
        for value in values { guard let p = value.object, let key = p["player_key"]?.integer else { throw Failure.malformedWorld }; playerMap[Int(key)] = p }
        let clubObjects = clubValues.compactMap(\.object)
        guard clubObjects.count == clubValues.count, homeClubKey >= 0, awayClubKey >= 0, homeClubKey < clubObjects.count, awayClubKey < clubObjects.count else { throw Failure.malformedWorld }
        self.world = world; self.homeClubKey = homeClubKey; self.awayClubKey = awayClubKey; self.seed = seed; self.knockout = knockout; self.twoLegContext = twoLegContext
        self.players = playerMap; self.clubs = clubObjects; self.selections = ["home":home,"away":away]
        self.tactics = ["home":LocalTeamTactics.normalize(home.tactics),"away":LocalTeamTactics.normalize(away.tactics)]
        self.strengths = ["home":try LocalTeamStrength.calculate(world:world,starting:home.starting,formation:home.formation,home:true,tactics:home.tactics,individualTactics:home.individualTactics),"away":try LocalTeamStrength.calculate(world:world,starting:away.starting,formation:away.formation,home:false,tactics:away.tactics,individualTactics:away.individualTactics)]
        self.rng = SeededRandom(seed:seed)
        self.onPitch = ["home":home.starting,"away":away.starting]; self.benches = ["home":home.bench,"away":away.bench]
        self.roles = ["home":Dictionary(uniqueKeysWithValues:zip(home.starting,LocalMatchRules.roles(for:home.formation))),"away":Dictionary(uniqueKeysWithValues:zip(away.starting,LocalMatchRules.roles(for:away.formation)))]
    }
    func opponent(_ side: String) -> String { side == "home" ? "away" : "home" }
    func club(_ side: String) -> [String:LocalJSONValue] { clubs[side == "home" ? homeClubKey : awayClubKey] }
    func skillProfile(_ key: Int) -> [String:String] {
        if let profile = profiles[key] { return profile }
        let profile = LocalMatchSkills.profile(players[key]!); profiles[key] = profile; return profile
    }
    func accept(_ action: LocalMatchAction) { timeline.append(action); previousAction = action["action_id"]!.string! }
    func needsDecider() -> Bool { twoLegContext?.needsDecider(home:scores["home"]!,away:scores["away"]!) ?? (knockout && scores["home"] == scores["away"]) }
    func play() throws -> LocalJSONValue {
        let scoringVariance = Int(try rng.between(-14,20))
        for phase in 1...6 {
            if phase == 5 && scores["home"] != scores["away"] {
                let side = scores["home"]! < scores["away"]! ? "home" : "away"
                var action = try action(phase:phase,minute:61,side:side,outcome:"tactical-change",importance:"major",playerKey:onPitch[side]![0],fatigue:2)
                action["decision"] = .string("attacking"); action["assistant_decision"] = .bool(true); accept(action)
            }
            for possession in 1...4 {
                let minute = min(90,(phase-1)*15+possession*3), scoreAdjustment = scores["home"]! == scores["away"]! ? 0 : scores["home"]! > scores["away"]! ? 1 : -1
                let fatigue = max(0,phase-3)*2, control = homeControl(score:scoreAdjustment,phase:phase)
                let side = (rng.next()>>8) < LocalPHPNumber.round(Double(control)*2.55) ? "home" : "away"
                let roll = Int(try rng.between(0,99)); var outcome = outcome(roll)
                let team = tactics[side]!, other = tactics[opponent(side)]!
                if team["aggression"] == "go-in-hard" && roll >= 58 && roll < 63 { outcome = roll == 61 ? "yellow-card" : roll == 62 ? "red-card" : "foul" }
                if team["aggression"] == "avoid-injury" && outcome == "injury" { outcome = "build-up" }
                if outcome == "injury" { if injuryCount >= 3 { outcome = "build-up" } else { injuryCount += 1 } }
                if other["offside"] == "offside-trap" && roll >= 63 && roll < 67 { outcome = "offside" }
                var importance = ["goal","red-card","injury"].contains(outcome) ? "critical" : ["save","yellow-card"].contains(outcome) ? "major" : ["corner","foul","offside"].contains(outcome) ? "promising" : "routine"
                var playerKey = try participant(side:side,outcome:outcome), cardReason: String?
                if outcome == "yellow-card" {
                    if yellowCards.contains(playerKey) {
                        if redCards[side]! < 2 { outcome = "red-card"; importance = "critical"; cardReason = "second-yellow"; redCards[side]! += 1 }
                        else { outcome = "foul"; importance = "promising" }
                    } else { yellowCards.insert(playerKey); cardReason = "caution" }
                } else if outcome == "red-card" {
                    if redCards[side]! < 2 { cardReason = "direct-red"; redCards[side]! += 1 }
                    else if !yellowCards.contains(playerKey) { outcome = "yellow-card"; importance = "major"; yellowCards.insert(playerKey); cardReason = "caution" }
                    else { outcome = "foul"; importance = "promising" }
                }
                var chanceType: LocalGoalType?, chanceRng = SeededRandom(seed:0), consumeAssist = false
                if ["goal","save"].contains(outcome) {
                    chanceRng = SeededRandom.named(baseSeed:seed,stream:"chance-pattern:\(actionNumber+1)")
                    chanceType = try LocalGoalPatterns.select(tactics:team,roles:Array(roles[side]!.values),rng:&chanceRng)
                    let attack = strengths[side]!.attack, defence = strengths[opponent(side)]!.defence, modifier = chanceModifier(side)
                    var attempt = try LocalAttemptResolver.resolve(attempt:max(1,148+scoringVariance+attack+modifier*2),block:max(1,28+defence/3),accuracy:max(64,min(240,174+(attack-defence)/2+modifier*2)),goalkeeper:max(1,92+defence/2),rng:&rng,deflectionCanBecomeOwnGoal:true)
                    if chanceType == .penalty { playerKey = try bestSpecialist(side:side,skill:"Penalty taking",rng:&chanceRng); attempt = try penaltyAttempt(taker:playerKey,defending:opponent(side),rng:&chanceRng) }
                    consumeAssist = [.goal,.ownGoal].contains(attempt)
                    var suppressed = false
                    if chanceType != .penalty && modifier < 0 {
                        var suppression = SeededRandom.named(baseSeed:seed,stream:"tactical-chance:\(actionNumber+1)")
                        suppressed = try suppression.between(1,12) <= abs(modifier)
                    }
                    if suppressed { outcome = "build-up"; importance = "routine"; chanceType = nil }
                    else {
                        outcome = attempt.rawValue
                        importance = [.goal,.ownGoal].contains(attempt) ? "critical" : [.saved,.post,.crossbar].contains(attempt) ? "major" : "promising"
                        if consumeAssist { scores[side]! += 1 }
                    }
                }
                if LocalAttemptOutcome(rawValue:outcome) != nil && chanceType == nil {
                    chanceRng = SeededRandom.named(baseSeed:seed,stream:"chance-pattern:\(actionNumber+1)")
                    chanceType = try LocalGoalPatterns.select(tactics:team,roles:Array(roles[side]!.values),rng:&chanceRng)
                    if chanceType!.isDirectFreeKick { playerKey = try bestSpecialist(side:side,skill:"Free-kick taking",rng:&chanceRng) }
                }
                recordPossession(side:side,outcome:outcome,score:scoreAdjustment); previousPossession = side
                var incident = try action(phase:phase,minute:minute,side:side,outcome:outcome,importance:importance,playerKey:playerKey,fatigue:fatigue)
                if let reason = cardReason { incident["card_reason"] = .string(reason) }
                if let type = chanceType {
                    if consumeAssist { _ = try rng.between(0,Int64(onPitch[side]!.count-2)) }
                    incident = try chancePattern(incident,type:type,side:side,scorer:playerKey,rng:&chanceRng)
                    if type == .penalty {
                        let miss: String? = outcome == "goal" ? nil : outcome == "save" ? "saved" : outcome
                        let direction = try chanceRng.between(0,1) == 0 ? -1 : 1
                        let target = penaltyTarget(scored:miss == nil,miss:miss,direction:direction)
                        incident["actor_position"] = point(88,50); incident["ball_from"] = point(88,50); incident["ball_to"] = point(target.0,target.1)
                        incident["penalty_miss_type"] = miss.map(LocalJSONValue.string) ?? .null
                        if let rebound = penaltyRebound(miss:miss,direction:direction,target:target) { incident["penalty_rebound_to"] = point(rebound.0,rebound.1) }
                    }
                } else if consumeAssist { _ = try rng.between(0,Int64(onPitch[side]!.count-2)) }
                accept(incident)
                if outcome == "foul" {
                    let taker = try specialist(side:side,skill:"Free-kick taking")
                    accept(try action(phase:phase,minute:minute,side:side,outcome:"free-kick",importance:"promising",playerKey:taker,fatigue:fatigue))
                }
                if outcome == "red-card" && onPitch[side]!.count > 7 { onPitch[side]!.removeAll { $0 == playerKey }; roles[side]!.removeValue(forKey:playerKey) }
            }
            if phase == 4 {
                for side in ["home","away"] {
                    let selection = selections[side]!
                    if selection.userControlled && selection.plannedSubstitutions.isEmpty { continue }
                    if !benches[side]!.isEmpty, let out = onPitch[side]!.last {
                        let incoming = benches[side]!.removeFirst(); onPitch[side]![onPitch[side]!.count-1] = incoming
                        roles[side]![incoming] = roles[side]!.removeValue(forKey:out)!
                        accept(try action(phase:phase,minute:65,side:side,outcome:"substitution",importance:"major",playerKey:incoming,replaced:out,fatigue:2))
                    }
                }
            }
            if [3,6].contains(phase) { accept(try action(phase:phase,minute:phase == 3 ? 45 : 90,side:"home",outcome:"stoppage",importance:"routine",playerKey:onPitch["home"]![0],fatigue:max(0,phase-3)*2)) }
        }
        var extraTime = false
        if needsDecider() {
            extraTime = true
            accept(try action(phase:7,minute:90,side:"home",outcome:"extra-time-start",importance:"major",playerKey:onPitch["home"]![0],fatigue:8))
            for phase in 7...8 {
                let score = scores["home"]! == scores["away"]! ? 0 : scores["home"]! > scores["away"]! ? 1 : -1
                let side = (rng.next()>>8) < LocalPHPNumber.round(Double(homeControl(score:score,phase:phase))*2.55) ? "home" : "away"
                var player = try participant(side:side,outcome:"goal")
                let outcome = try rng.between(0,99) < max(8,min(40,24+chanceModifier(side))) ? "goal" : "save"
                if outcome == "goal" { scores[side]! += 1 }
                var patternRng = SeededRandom.named(baseSeed:seed,stream:"chance-pattern:\(actionNumber+1)")
                let type = try LocalGoalPatterns.select(tactics:tactics[side]!,roles:Array(roles[side]!.values),rng:&patternRng)
                if type.isDirectFreeKick { player = try bestSpecialist(side:side,skill:"Free-kick taking",rng:&patternRng) }
                recordPossession(side:side,outcome:outcome,score:score); previousPossession = side
                let incident = try action(phase:phase,minute:90+(phase-6)*15,side:side,outcome:outcome,importance:outcome == "goal" ? "critical" : "major",playerKey:player,fatigue:8)
                accept(try chancePattern(incident,type:type,side:side,scorer:player,rng:&patternRng))
            }
        }
        var penalties: LocalJSONValue = .null
        if needsDecider() { penalties = try shootout(); try appendShootout(penalties) }
        return try result(extraTime:extraTime,penalties:penalties)
    }
}
