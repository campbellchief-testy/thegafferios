import Foundation
import CryptoKit

// A value-oriented port of LivingCareerEngine's ensure/trial/expiry closure.
public struct LocalLivingCareer {
    var world: [String:LocalJSONValue]
    var living: [String:LocalJSONValue]
    let countries: LocalPlayerCountries
    public init(world: LocalWorldState, catalogue: LocalCountryCatalogue) {
        self.world = world.state.object!; living = self.world["living"]?.object ?? [:]
        countries = LocalPlayerCountries(catalogue:catalogue)
    }
    public func snapshot() throws -> LocalWorldState { var w = world; if !living.isEmpty { w["living"] = .object(living) }; return try LocalWorldState(state:.object(w)) }
    var baseSeed: Int64 { world["base_seed"]!.integer! }
    var calendar: [String:LocalJSONValue] { get { world["calendar"]!.object! } set { world["calendar"] = .object(newValue) } }
    var season: Int { calendar.matchInt("season") }
    var human: Int { world.matchInt("human_club_key") }
    var clubs: [LocalJSONValue] { get { world["clubs"]!.array! } set { world["clubs"] = .array(newValue) } }
    var players: [LocalJSONValue] { get { world["players"]!.array! } set { world["players"] = .array(newValue) } }
    var humanClub: [String:LocalJSONValue] { clubs[human].object! }
    var manager: [String:LocalJSONValue] { get { living["manager"]?.object ?? [:] } set { living["manager"] = .object(newValue) } }
    var board: [String:LocalJSONValue] { get { living["board"]?.object ?? [:] } set { living["board"] = .object(newValue) } }
    var search: [String:LocalJSONValue] { get { living["job_search"]?.object ?? [:] } set { living["job_search"] = .object(newValue) } }
    var ai: [LocalJSONValue] { get { living["ai_managers"]?.array ?? [] } set { living["ai_managers"] = .array(newValue) } }
    static func hash(_ s: String, count: Int) -> String { String(SHA256.hash(data:Data(s.utf8)).map{String(format:"%02x",$0)}.joined().prefix(count)) }
    static func transferHistory(_ v: LocalJSONValue?) -> [LocalJSONValue] { (v?.array ?? []).filter { $0.object != nil || $0.array != nil } }
    static func score(_ level: String) -> Int { ["World":100,"Continental":50,"National":25,"Regional":10][level] ?? 0 }
    static func reputation(_ score: Int) -> String { score >= 100 ? "World" : score >= 50 ? "Continental" : score >= 25 ? "National" : score >= 10 ? "Regional" : "Local" }
    static func objective(_ rank: Int) -> String { rank <= 6 ? "Challenge for honours" : rank >= 17 ? "Avoid relegation" : "Finish in the top half" }
    static func grace(_ patience: Int) -> Int { 20+max(0,min(100,patience)-50)/10 }
    func table(_ key: Int) -> [String:LocalJSONValue] { LocalEconomyState.indexed(world["tables"],key)?.object ?? [:] }
    /// Read-only admission: validate required keys, never manufacture dense rows or normalize the container.
    static func admitsIndexedTables(_ value: LocalJSONValue, requiredClubKeys: Set<Int>) -> Bool {
        if let rows=value.array {
            guard rows.allSatisfy({$0.object != nil}) else{return false}
        } else if let rows=value.object {
            guard rows.allSatisfy({key,row in guard let i=Int(key),String(i)==key else{return false};return row.object != nil}) else{return false}
        } else{return false}
        return requiredClubKeys.allSatisfy { LocalEconomyState.indexed(value,$0)?.object != nil }
    }
    func club(named name: String) -> [String:LocalJSONValue]? { clubs.first{$0["name"]?.string == name}?.object }
    func division(_ key: Int) -> [String:LocalJSONValue] { (world["divisions"]?.array ?? []).first { ($0["clubs"]?.array ?? []).contains(.integer(Int64(key))) }?.object ?? [:] }
    func expectedRank(_ key: Int) -> Int {
        let keys = division(key)["clubs"]?.array?.compactMap{$0.integer.map(Int.init)} ?? []
        if keys.isEmpty { return 12 }
        let sorted = keys.sorted { let a = clubs[$0].object!.matchInt("strength"), b = clubs[$1].object!.matchInt("strength"); return a == b ? $0 < $1 : a > b }
        return (sorted.firstIndex(of:key) ?? 11)+1
    }
    public mutating func ensure() throws {
        if ["preseason-weeks","pre-season"].contains(calendar.matchString("stage")), (world["fixtures"]?.array ?? []).contains(where: { $0["home_goals"] != nil && $0["home_goals"] != .null }) { calendar["stage"] = .string("in-season") }
        world = try LocalContractClock.ensure(try snapshot()).state.object!; world.removeValue(forKey:"living")
        players = players.map { value in var p = value.object!; if p.matchInt("age",default:18) < 18 { var c = p["contract"]?.object ?? [:]; c["weekly_wage_minor_units"] = .integer(25000); c["youth_contract"] = .bool(true); p["contract"] = .object(c); p["listed"] = .bool(false) }; return .object(p) }
        clubs = clubs.enumerated().map { i,value in var c = value.object!; let generated = LocalWorldClubRules.chairman(c.matchString("source_name",default:c.matchString("name")),c.matchString("reputation",default:"National"),i); let j = try! LocalJSONValue.decode(JSONSerialization.data(withJSONObject:generated)).object!; c["chairman_profile"] = .object(j.merging(c["chairman_profile"]?.object ?? [:]) { _,b in b }); return .object(c) }
        if living.isEmpty { try initialize(); return }
        board["chairman_profile"] = .object(humanClub["chairman_profile"]!.object!.merging(board["chairman_profile"]?.object ?? [:]){_,b in b})
        var assessment = board["assessment"]?.object ?? [:]
        if ["Protected review period","Review deferred after a win"].contains(assessment.matchString("decision")) { assessment["decision"] = .string("Monitoring performance"); assessment["explanation"] = .string("The board considers the league objective, the wider record and recent form."); board["assessment"] = .object(assessment) }
        if board["warning"]?.string == "Last season’s results have earned the manager extra time from the board." { board["warning"] = .null }
        else if let warning = board["warning"]?.string { board["warning"] = .string(warning.replacingOccurrences(of:"Victory has earned a stay of execution. ",with:"")) }
        manager.defaultValue("reputation_scores",.object((manager["reputation"]?.object ?? [:]).mapValues{.integer(Int64(Self.score($0.string ?? "")))}))
        manager.defaultValue("reputation_markers",.object(["transfer_history_count":.integer(Int64(Self.transferHistory(world["economy"]?["transfer_history"]).count))]))
        var markers = manager["reputation_markers"]!.object!; markers.defaultValue("cup_honours",.array([])); manager["reputation_markers"] = .object(markers)
        manager.defaultValue("employment_history",.array(legacyEmploymentHistory()))
        if manager.matchString("status",default:"employed") == "employed" {
            board["dismissed"] = .bool(false)
            let warning = board.matchString("warning").lowercased(), objective = board.matchString("objective").lowercased()
            if warning.contains("terminated your contract") || warning.contains("dismissed") { board["warning"] = .null }
            if objective.contains("terminated") || objective.contains("dismissed") { board["objective"] = .string(Self.objective(table(human).matchInt("rank",default:1))) }
        }
        let patience = max(0,min(100,board["chairman_profile"]?.object?.matchInt("patience",default:55) ?? 55))
        board.defaultValue("appointment_matches_played",.integer(Int64(table(human).matchInt("played"))))
        board["appointment_grace_matches"] = .integer(Int64(max(board.matchInt("appointment_grace_matches"),Self.grace(patience))))
        repairLegacyAssessment()
        let transfers = Self.transferHistory(manager["transfer_history"] == nil || manager["transfer_history"] == .null ? world["economy"]?["transfer_history"] : manager["transfer_history"])
        manager["transfer_history"] = .array(transfers.map { value in var t = value.object ?? [:]; t.addMissing("player_key",.integer(-1)); t.addMissing("season",.integer(Int64(season))); t.addMissing("week",.integer(Int64(max(1,t.matchInt("tick",default:1))))); t.addMissing("forced",.bool(false)); return .object(t) })
        living.defaultValue("job_search",.object(["offer":.null,"active_interview":.null,"last_outcome":.null,"approaches":.array([])])); search.defaultValue("last_approach_tick",.integer(-8))
        if search["appointment_announcement"]?.object != nil, search["appointment_announcement"]?["appointment_id"] == nil || search["appointment_announcement"]?["appointment_id"] == .null { search["appointment_announcement"] = .null }
        repairApproaches(); living.defaultValue("vacancies",.array([])); removeNonPlayableJobs()
        if let interview = search["active_interview"]?.object, search["offer"]?.object == nil { createJobOffer(interview.matchString("club_name")) }
        search["active_interview"] = .null; search.defaultValue("offer",.null); living.defaultValue("manager_news",.array([]))
        ai = ai.enumerated().map { i,value in
            var m = value.object!; let c = club(named:m.matchString("club_name")); let country = c?.matchString("country",default:m.matchString("country",default:"England")) ?? m.matchString("country",default:"England")
            if m.matchInt("name_version",default:1) < 3 || m.matchString("name").range(of:"\\s+\\d+$",options:.regularExpression) != nil { m["name"] = .string(LocalManagerProfiles.generatedName(index:i,baseSeed:baseSeed,country:country)) }
            m["name_version"] = .integer(3)
            let reputation = c?.matchString("reputation",default:"Regional") ?? "Regional"
            let defaults: [String:LocalJSONValue] = ["manager_id":.string("legacy-manager-"+Self.hash("\(baseSeed)|\(i)|\(m.matchString("name"))",count:16)),"ability":.integer(Int64(LocalManagerProfiles.targetAbility(reputation))),"reputation":.string(reputation),"confidence":.integer(55),"patience":.integer(Int64(35+(i*17)%46)),"poor_run":.integer(0),"assessments":.integer(0),"country":.string(country)]
            m = defaults.merging(m){_,b in b}; m["country"] = .string(country); return .object(m)
        }
        try ensureUnemployedPool()
        living["unemployed_managers"] = .array((living["unemployed_managers"]!.array!).enumerated().map { i,value in var m = value.object!; let country = m.matchString("country",default:managerCountry(ai.count+i)); if m.matchInt("name_version",default:1) < 3 { m["name"] = .string(LocalManagerProfiles.generatedName(index:ai.count+i,baseSeed:baseSeed,country:country)) }; m["name_version"] = .integer(3); m["country"] = .string(country); return .object(m) })
        try ensureAICoverage(); ensureRecoveryVacancy(); syncCupHonours(); ensureSeasonNarrative(); ensureYouthTrials()
    }
    private mutating func initialize() throws {
        let empty = LocalJSONValue.array([]), zero = LocalJSONValue.integer(0)
        let rep = Dictionary(uniqueKeysWithValues:["results","transfers","development","infrastructure"].map{($0,LocalJSONValue.string("Local"))})
        living = ["manager":.object(["status":.string("employed"),"club_name":humanClub["name"]!,"reputation":.object(rep),"reputation_scores":.object(rep.mapValues{_ in zero}),"reputation_markers":.object(["transfer_history_count":zero,"cup_honours":empty]),"seasons":zero,"matches":zero,"wins":zero,"trophies":zero,"history":empty,"transfer_history":.array(Self.transferHistory(world["economy"]?["transfer_history"])),"employment_history":.array([.object(["club_name":humanClub["name"]!,"from_season":.integer(1),"to_season":.null,"departure":.null])])]),"board":.object(["chairman_profile":humanClub["chairman_profile"]!,"objective":.string("Build a stable league campaign"),"confidence":.integer(65),"warning":.null,"dismissed":.bool(false),"assessment_version":.integer(2),"appointment_matches_played":zero,"appointment_grace_matches":.integer(Int64(Self.grace(55)))]),"youth":.object(["last_intake_season":zero,"trialist_sequence":zero,"trialists":empty]),"stadium":.object(["capacity":humanClub["stadium_capacity"]!,"project":.null,"infrastructure_reputation":.string("Local")]),"ai_managers":.array(try clubs.filter{$0["club_key"] != .integer(Int64(human))}.enumerated().map { try LocalManagerProfiles.employed(club:$0.element.object!,index:$0.offset,baseSeed:baseSeed) }),"unemployed_managers":empty,"manager_sequence":.integer(Int64(clubs.count-1)),"world_history":empty,"vacancies":empty,"manager_news":empty,"job_search":.object(["offer":.null,"active_interview":.null,"last_outcome":.null,"approaches":empty,"last_approach_tick":.integer(-8)])]
        try ensureUnemployedPool(); ensureSeasonNarrative(); syncCupHonours(); try intake()
    }
    public mutating func advanceTrialistsAfterMatch() throws {
        try ensure(); var youth = living["youth"]!.object!
        youth["trialists"] = .array((youth["trialists"]?.array ?? []).map { value in var t = value.object!; if !t.matchBool("review_pending") && t.matchInt("trial_matches_remaining") > 0 { t["trial_matches_remaining"] = .integer(Int64(t.matchInt("trial_matches_remaining")-1)); t["trial_matches_completed"] = .integer(Int64(t.matchInt("trial_matches_completed")+1)); t["review_pending"] = .bool(true) }; return .object(t) }); living["youth"] = .object(youth)
    }
    public mutating func advanceClock() throws -> Int { var state = try snapshot(); let tick = try LocalContractClock.advance(&state); world = state.state.object!; world.removeValue(forKey:"living"); return tick }
}

extension Dictionary where Key == String, Value == LocalJSONValue {
    mutating func defaultValue(_ key: String, _ value: LocalJSONValue) { if self[key] == nil || self[key] == .null { self[key] = value } }
    mutating func addMissing(_ key: String, _ value: LocalJSONValue) { if self[key] == nil { self[key] = value } }
}

extension LocalLivingCareer {
    func legacyEmploymentHistory() -> [LocalJSONValue] {
        var history = (manager["history"]?.array ?? []).map { row -> LocalJSONValue in .object(["club_name":.string(row["club_name"]?.string ?? ""),"from_season":row["season"] ?? .integer(0),"to_season":row["season"] ?? .integer(0),"departure":.null]) }
        if let name = manager["club_name"]?.string { history.append(.object(["club_name":.string(name),"from_season":.integer(Int64(season)),"to_season":.null,"departure":.null])) }
        return Array(history.suffix(50))
    }
    func boardTargetRank() -> Int {
        if let target = (board["expectations"]?.array ?? []).first(where:{$0["category"] == .string("league")})?["target_rank"]?.integer { return Int(target) }
        let d = division(human); guard let keys = d["clubs"]?.array else { return expectedRank(human) }
        switch board.matchString("objective") { case "Avoid relegation": return keys.count-(d["name"] == .string("League Two") ? 1 : 3); case "Finish in the top half": return (keys.count+1)/2; case "Challenge for honours": return min(6,keys.count); default:return expectedRank(human) }
    }
    mutating func repairLegacyAssessment() {
        guard board.matchInt("assessment_version",default:1) < 2 else { return }
        let rank = table(human).matchInt("rank",default:1), target = boardTargetRank(), name = humanClub.matchString("name")
        let dismissal = (living["manager_news"]?.array ?? []).reversed().first { $0["type"] == .string("dismissal") && $0["player_manager"] == .bool(true) && $0["club_name"] == .string(name) }?.object
        let diff = calendar.matchInt("tick")-(dismissal?.matchInt("tick",default:-100) ?? -100)
        if board.matchBool("dismissed"), rank <= target, dismissal?.matchInt("season",default:-1) == season, (0...1).contains(diff) {
            manager["status"] = .string("employed"); manager["club_name"] = .string(name); board["dismissed"] = .bool(false); board["warning"] = .null; board["confidence"] = .integer(Int64(max(55,min(75,55+target-rank)))); board["league_position"] = .integer(Int64(rank)); board["expected_league_position"] = .integer(Int64(target)); board["last_assessment"] = .integer(Int64(target-rank))
            ai = ai.map { value in var m = value.object!; if m["club_name"] == .string(name) && m.matchString("status",default:"employed") == "employed" { m["status"] = .string("departed") }; return .object(m) }
            var history = manager["employment_history"]?.array ?? []
            if !history.contains(where:{$0["club_name"] == .string(name) && $0["to_season"] == .null}) { history.append(.object(["club_name":.string(name),"from_season":.integer(Int64(season)),"to_season":.null,"departure":.null])); manager["employment_history"] = .array(history) }
        }
        board["assessment_version"] = .integer(2)
    }
    func playable(_ name: String) -> Bool { guard let c = club(named:name) else { return false }; return (world["divisions"]?.array ?? []).contains { $0["name"] == c["division"] } }
    func worthConsidering(_ name: String) -> Bool {
        if manager.matchString("status",default:"employed") == "unemployed" { return true }
        guard let c = club(named:name) else { return false }; let order = ["World","Continental","National","Regional","Local","Obscure","Minnow"]
        return (order.firstIndex(of:c.matchString("reputation")) ?? 4) <= (order.firstIndex(of:humanClub.matchString("reputation")) ?? 4)
    }
    mutating func repairApproaches() {
        var seen = Set<String>()
        search["approaches"] = .array((search["approaches"]?.array ?? []).enumerated().map { i,value in
            var a = value.object!; let name = a.matchString("club_name"), year = a.matchInt("season")
            a.defaultValue("approach_id",.string("approach-"+Self.hash("\(baseSeed)|\(year)|\(name)|\(i)",count:20)))
            let key = "\(year)|\(name)"
            if seen.contains(key) && a.matchString("status",default:"pending") == "pending" { a["status"] = .string("rejected") }; seen.insert(key)
            if manager.matchString("status",default:"employed") == "employed", a.matchString("status",default:"pending") == "pending", name == manager.matchString("club_name") || !worthConsidering(name) { a["status"] = .string("rejected") }
            return .object(a)
        })
    }
    mutating func removeNonPlayableJobs() {
        living["vacancies"] = .array((living["vacancies"]?.array ?? []).filter{playable($0["club_name"]?.string ?? "")})
        search["approaches"] = .array((search["approaches"]?.array ?? []).map { value in var a = value.object!; if a.matchString("status",default:"pending") == "pending" && !playable(a.matchString("club_name")) { a["status"] = .string("rejected") }; return .object(a) })
        for key in ["offer","active_interview"] { if let o = search[key]?.object, !playable(o.matchString("club_name")) { search[key] = .null } }
    }
    mutating func createJobOffer(_ name: String) {
        let sequence = search.matchInt("offer_sequence")+1; search["offer_sequence"] = .integer(Int64(sequence))
        search["offer"] = .object(["offer_id":.string("job-"+Self.hash("\(baseSeed)|\(name)|\(sequence)",count:20)),"club_name":.string(name)])
        search["active_interview"] = .null; search["last_outcome"] = .null
    }
    func managerCountry(_ sequence: Int) -> String { let names = Set(clubs.compactMap{$0["country"]?.string}.filter{!$0.isEmpty}).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }; return names.isEmpty ? "England" : names[sequence%names.count] }
    mutating func ensureUnemployedPool() throws {
        var pool = living["unemployed_managers"]?.array ?? []; living.defaultValue("manager_sequence",.integer(Int64(ai.count)))
        let reputations = ["Minnow","Obscure","Local","Regional","National","Continental","World"]
        while pool.count < 21 { let n = living.matchInt("manager_sequence"); pool.append(try LocalManagerProfiles.unemployed(index:n,baseSeed:baseSeed,reputation:reputations[n%7],country:managerCountry(n))); living["manager_sequence"] = .integer(Int64(n+1)) }
        living["unemployed_managers"] = .array(pool)
    }
    mutating func appointAI(_ name: String) throws -> LocalJSONValue {
        try ensureUnemployedPool(); let c = club(named:name), country = c?.matchString("country",default:"England") ?? "England", target = LocalManagerProfiles.targetAbility(c?.matchString("reputation",default:"Regional") ?? "Regional")
        let pool = living["unemployed_managers"]!.array!
        let sorted = pool.enumerated().sorted { a,b in
            let l = a.element.object!, r = b.element.object!
            let lp = l["previous_club_name"] == .string(name), rp = r["previous_club_name"] == .string(name); if lp != rp { return !lp }
            let ld = abs(l.matchInt("ability")-target), rd = abs(r.matchInt("ability")-target); if ld != rd { return ld < rd }
            let lc = l.matchString("country",default:"England") != country, rc = r.matchString("country",default:"England") != country; if lc != rc { return !lc }
            if l["name"] != r["name"] { return l.matchString("name").utf8.lexicographicallyPrecedes(r.matchString("name").utf8) }; return a.offset < b.offset
        }
        var result = sorted[0].element.object!
        living["unemployed_managers"] = .array(pool.filter{$0["manager_id"] != result["manager_id"]})
        result["club_name"] = .string(name); result.defaultValue("previous_club_name",.null); result["status"] = .string("employed"); result["confidence"] = .integer(62); result["poor_run"] = .integer(0); result["assessments"] = .integer(0)
        return .object(result)
    }
    mutating func ensureAICoverage() throws {
        var occupied = Set(ai.filter{$0.object!.matchString("status",default:"employed") != "departed"}.compactMap{$0["club_name"]?.string})
        for value in clubs where value["club_key"] != .integer(Int64(human)) { let name = value["name"]!.string!; if !occupied.contains(name) { let appointment = try appointAI(name); ai.append(appointment); occupied.insert(name) } }
    }
    mutating func ensureRecoveryVacancy() {
        let previous = search["recovery_club_name"] ?? .null; search.defaultValue("recovery_club_name",.null)
        guard manager.matchString("status",default:"employed") == "unemployed" else { search["recovery_club_name"] = .null; return }
        let scores = manager["reputation_scores"]!.object!, hiring = (scores.matchInt("results")*6+scores.matchInt("transfers")*2+scores.matchInt("development")+scores.matchInt("infrastructure"))/10
        let eligible = (living["vacancies"]?.array ?? []).enumerated().filter { _,v in
            guard v.object!.matchString("status",default:"open") == "open", let c = club(named:v["club_name"]?.string ?? ""), ["League Two","League One"].contains(c.matchString("division")), hiring >= Self.score(c.matchString("reputation")) else { return false }
            return !(manager["employment_history"]?.array ?? []).contains { row in row["club_name"] == c["name"] && Int((row["to_season"] == nil || row["to_season"] == .null ? row["from_season"] : row["to_season"])?.integer ?? 0) >= season-2 }
        }.sorted { a,b in let l = club(named:a.element["club_name"]!.string!)!, r = club(named:b.element["club_name"]!.string!)!; let ld = l.matchString("division") == "League Two" ? 0 : 1, rd = r.matchString("division") == "League Two" ? 0 : 1; if ld != rd { return ld < rd }; if l["strength"] != r["strength"] { return l.matchInt("strength") < r.matchInt("strength") }; return a.offset < b.offset }
        search["recovery_club_name"] = eligible.first?.element["club_name"] ?? .null
        if let name = search["recovery_club_name"]?.string, previous != search["recovery_club_name"] || search["last_outcome"] == .null { search["last_outcome"] = .string("\(name) would consider an application while their manager's office is vacant.") }
    }
}

extension LocalLivingCareer {
    mutating func syncCupHonours() {
        var markers = manager["reputation_markers"]!.object!, recorded = markers["cup_honours"]?.array ?? []
        for (competition,gain) in [("FA Cup",25),("League Cup",18)] {
            let honour = LocalJSONValue.string("\(season):\(competition)")
            guard world["cups"]?[competition]?["winner"] == .integer(Int64(human)), !recorded.contains(honour) else { continue }
            recorded.append(honour); manager["trophies"] = .integer(Int64(min(65535,manager.matchInt("trophies")+1)))
            var scores = manager["reputation_scores"]!.object!, rep = manager["reputation"]!.object!
            let value = min(120,scores.matchInt("results")+gain); scores["results"] = .integer(Int64(value)); rep["results"] = .string(Self.reputation(value)); manager["reputation_scores"] = .object(scores); manager["reputation"] = .object(rep)
            var history = living["world_history"]?.array ?? []; history.append(.object(["season":.integer(Int64(season)),"event":.string("Won "+competition),"club_name":humanClub["name"]!])); living["world_history"] = .array(Array(history.suffix(200)))
        }
        markers["cup_honours"] = .array(recorded); manager["reputation_markers"] = .object(markers)
    }
    public mutating func processExpiredContracts() throws {
        world = try LocalContractClock.ensure(try snapshot()).state.object!; world.removeValue(forKey:"living")
        let state = try snapshot(); var renewed = 0, released: [LocalJSONValue] = [], updated: [LocalJSONValue] = []
        for value in players {
            var p = value.object!, c = p["contract"]?.object ?? [:]
            if p.matchInt("age") < 18 { c["weekly_wage_minor_units"] = .integer(25000); c["youth_contract"] = .bool(true) }
            p["contract"] = .object(c)
            let expired = try LocalContractClock.isExpired(state,player:.object(p))
            if p.matchInt("club_key") == human && p.matchInt("age") < 18 && expired {
                c["expires_tick"] = .integer(Int64(try LocalContractClock.expiryAfterYears(state,years:max(1,18-p.matchInt("age"))))); c["youth_contract"] = .bool(true); c["weekly_wage_minor_units"] = .integer(25000); p["contract"] = .object(c); updated.append(.object(p)); continue
            }
            if p.matchInt("club_key") != human && expired {
                let retiring = p.matchBool("retiring_this_season") || p.matchInt("age")+1 >= 36+p.matchInt("player_key")%3
                if try !retiring && aiRejects(p,state:state) { released.append(.object(p)); updated.append(.object(p)); continue }
                c["expires_tick"] = .integer(Int64(try LocalContractClock.expiryAfterYears(state,years:2+p.matchInt("player_key")%3))); p["contract"] = .object(c); renewed += 1
            }
            updated.append(.object(p))
        }
        let keys = Set(released.map{$0["player_key"]!.integer!}); players = updated.filter{!keys.contains($0["player_key"]!.integer!)}
        if !released.isEmpty {
            var economy = world["economy"]?.object ?? [:], agents = economy["free_agents"]?.array ?? []
            for value in released {
                let p = value.object!, key = p.matchInt("player_key")
                var agent: [String:LocalJSONValue] = ["free_agent_key":.string("expired-\(season)-\(key)"),"name":p["name"]!,"country":p["country"] ?? .string("England"),"position":p["position"]!,"age":p["age"]!,"skill":p["skill"]!,"ability":p["ability"]!,"assessment_seed":p["assessment_seed"] ?? .integer(Int64(key)),"weekly_wage_minor_units":p["contract"]?["weekly_wage_minor_units"] ?? .integer(Int64(Self.wage(p))),"compensation_minor_units":.integer(0),"transfer_history":.array(Self.transferHistory(p["transfer_history"])),"player_history":.array(Self.transferHistory(p["player_history"]))]
                for k in ["development_profile","talent_tag"] { if let v = p[k], v != .null { agent[k] = v } }; agents.append(.object(agent))
            }
            economy["free_agents"] = .array(agents); world["economy"] = .object(economy)
        }
        var expiredNames: [LocalJSONValue] = []
        players = try players.map { value in var p = value.object!; if try p.matchInt("club_key") == human && LocalContractClock.isExpired(state,player:value) { expiredNames.append(p["name"]!); var c = p["contract"]!.object!; if !["pending","rejected","failed"].contains(c.matchString("renewal_status")) { c["renewal_status"] = .string("pending"); c["renewal_attempts"] = .integer(0) }; p["contract"] = .object(c) }; return .object(p) }
        calendar["expired_contracts"] = .array(expiredNames); calendar["ai_contracts_renewed"] = .integer(Int64(renewed)); calendar["ai_contracts_released"] = .integer(Int64(released.count))
    }
    private func aiRejects(_ p: [String:LocalJSONValue], state: LocalWorldState) throws -> Bool {
        if p.matchInt("age",default:18) < 18 { return false }
        if p["seeded_ai_contract_departure"] == .bool(true), (p["contract"]?["expires_tick"]?.integer ?? Int64.max) <= 52 { return true }
        let key = p.matchInt("player_key"); var profile = SeededRandom.named(baseSeed:baseSeed,stream:"ai-contract-profile-\(key)"), offer = SeededRandom.named(baseSeed:baseSeed,stream:"ai-contract-offer-\(LocalContractClock.current(state))-\(key)")
        let chance = try profile.between(10,25); return try offer.between(1,100) <= chance
    }
    private static func wage(_ p: [String:LocalJSONValue]) -> Int {
        if p.matchInt("age",default:18) < 18 { return 25000 }
        let bands: [(String,Int,Int,Int,Int)] = [("Ace",230,255,7500000,10000000),("Supremo",205,229,5000000,7500000),("Superb",180,204,3000000,5000000),("Excellent",155,179,1800000,3000000),("Very good",130,154,800000,1400000),("Good",105,129,400000,800000),("Not bad",80,104,200000,400000),("Bad",55,79,100000,200000),("Terrible",25,54,50000,100000)]
        let skill = p.matchString("skill",default:LocalWorldPlayers.skill(p.matchInt("ability"))), band = bands.first{$0.0 == skill} ?? ("None",0,24,25000,50000), ability = max(band.1,min(band.2,p.matchInt("ability")))
        return band.3+(band.4-band.3)*(ability-band.1)/max(1,band.2-band.1)
    }
}
