import Foundation

internal enum LocalLivingCommandSupport {
    typealias Failure = LocalLivingCommands.Failure
    static func add(_ a: Int,_ b: Int) throws -> Int { let(v,o) = a.addingReportingOverflow(b); guard !o else { throw Failure.arithmeticOverflow }; return v }
    static func multiply(_ a: Int,_ b: Int) throws -> Int { let(v,o) = a.multipliedReportingOverflow(by:b); guard !o else { throw Failure.arithmeticOverflow }; return v }
    static func validate(_ world: LocalWorldState) throws {
        try A030.validate(world)
        func bounded(_ value: LocalJSONValue,_ path: [String] = []) throws {
            switch value {
            case let .integer(n): if path != ["base_seed"], n > 1_000_000_000_000 || n < -1_000_000_000_000 { throw Failure.unsupportedShape }
            case let .array(rows): guard rows.count <= 10000 else { throw Failure.unsupportedShape }; for (i,row) in rows.enumerated() { try bounded(row,path+[String(i)]) }
            case let .object(rows): for (key,row) in rows { try bounded(row,path+[key]) }
            default: break
            }
        }
        try bounded(world.state)
        let w = world.state, clubs = w["clubs"]!.array!, players = w["players"]!.array!
        for (i,c) in clubs.enumerated() { guard c["club_key"] == .integer(Int64(i)), c["division"]?.string != nil, c["reputation"]?.string != nil else { throw Failure.unsupportedShape } }
        var playerKeys: Set<Int64> = []
        for p in players {
            guard let key = p["player_key"]?.integer, key >= 0, playerKeys.insert(key).inserted,
                  let club = p["club_key"]?.integer, club >= 0 && club < clubs.count,
                  let ability = p["ability"]?.integer, (0...255).contains(ability), let age = p["age"]?.integer, (0...255).contains(age) else { throw Failure.unsupportedShape }
        }
        if let sequence = w["living"]?["youth"]?["trialist_sequence"]?.integer, sequence < 0 { throw Failure.unsupportedShape }
        for field in ["manager_sequence"] { if let sequence = w["living"]?[field]?.integer, sequence < 0 { throw Failure.unsupportedShape } }
        for field in ["manager","board","job_search","youth","stadium"] {
            if let value = w["living"]?[field], value != .null && value != .array([]) { guard value.object != nil else { throw Failure.unsupportedShape } }
        }
        for field in ["offer","active_interview","appointment_announcement"] {
            if let value = w["living"]?["job_search"]?[field], value != .null, value.object == nil { throw Failure.unsupportedShape }
        }
        for field in ["cash_minor_units","market_tick"] { if let v = w["economy"]?[field], v != .null, v.integer == nil { throw Failure.unsupportedShape } }
        if let history = w["economy"]?["transfer_history"], history != .null, history.array == nil { throw Failure.unsupportedShape }
    }
    static func refreshedCupOrder(world: LocalWorldState, previous: [String]) throws -> [String] {
        guard let cups = world.state["cups"]?.object else { if world.state["cups"] == .array([]) && previous.isEmpty { return [] }; throw Failure.unsupportedShape }
        var order = previous.filter{cups[$0] != nil}
        // Source CupScheduler inserts these known competitions in this order when they are absent.
        for name in ["FA Cup","League Cup"] where cups[name] != nil && !order.contains(name) { order.append(name) }
        guard Set(order) == Set(cups.keys), order.count == Set(order).count else { throw Failure.invalidCupOrder }; return order
    }
    static func trialists(_ career: LocalLivingCareer) throws -> [LocalJSONValue] {
        guard let rows = career.living["youth"]?["trialists"]?.array, rows.allSatisfy({$0.object != nil}) else { throw Failure.malformedWorld }; return rows
    }
    static func saveTrials(_ career: inout LocalLivingCareer,_ rows: [LocalJSONValue]) {
        var youth = career.living["youth"]?.object ?? [:]; youth["trialists"] = .array(rows); career.living["youth"] = .object(youth)
    }
    static func addTrialist(_ career: inout LocalLivingCareer, position: String, matches: Int) throws {
        try career.ensure(); var trials = try trialists(career)
        guard trials.count < 10 else { throw Failure.business("The reserve squad may host no more than ten trialists at once.") }
        guard LocalWorldPlayers.positions.contains(position), (1...4).contains(matches) else { throw Failure.business("Choose a valid position and a trial lasting between one and four matches.") }
        var youth = career.living["youth"]!.object!; let sequence = youth.matchInt("trialist_sequence")
        youth["trialist_sequence"] = .integer(Int64(try add(sequence,1))); career.living["youth"] = .object(youth)
        var random = SeededRandom.named(baseSeed:career.baseSeed,stream:"requested-trialist-\(career.season)-\(career.calendar.matchInt("tick"))-\(sequence)-\(position)")
        let ability = Int(try random.between(25,89)), roll = try random.between(1,1000), potential: Int, profile: String
        if roll <= 900 { potential = ability; profile = "limited-youth" }
        else if roll <= 995 { potential = Int(try random.between(155,204)); profile = "youth-prospect" }
        else { potential = Int(try random.between(230,255)); profile = "wunder-kid" }
        let country = try career.countries.generate(random:&random), name = try career.regeneratedPlayerName(country:country,random:&random,trialists:trials), assessment = try random.between(0,254), age = try random.between(14,17)
        var trial: [String:LocalJSONValue] = ["trialist_key":.string("open-trial-\(career.season)-\(sequence)"),"name":.string(name),"country":.string(country),"position":.string(position),"age":.integer(age),"ability":.integer(Int64(ability)),"skill":.string(LocalWorldPlayers.skill(ability)),"potential":.integer(Int64(potential)),"development_profile":.string(profile),"trial_matches_remaining":.integer(Int64(matches)),"trial_matches_completed":.integer(0),"review_pending":.bool(false),"assessment_seed":.integer(assessment),"skill_variant":.integer(assessment & 15)]
        let attributes = LocalMatchSkills.attributes(trial); trial["attributes"] = .string("1:"+Data(LocalWorldPlayers.attributes.map{UInt8(attributes[$0]!)}).base64EncodedString())
        trials.append(.object(trial)); saveTrials(&career,trials)
    }
    static func signTrialist(_ career: inout LocalLivingCareer, key: String) throws {
        try career.ensure(); var trials = try trialists(career)
        let squad = career.players.filter{$0["club_key"] == .integer(Int64(career.human))}, under18 = squad.filter{($0["age"]?.integer ?? 0) < 18}
        guard let i = trials.firstIndex(where:{$0["trialist_key"] == .string(key)}) else { throw Failure.business("That trialist is no longer available.") }
        var trial = trials[i].object!
        guard trial.matchBool("review_pending") else { throw Failure.business("A trialist must complete a trial match before a youth contract can be offered.") }
        guard trial.matchInt("age") < 18 else { throw Failure.business("Trialists can only be signed as youth players before they turn 18.") }
        guard under18.count < 10 else { throw Failure.business("The youth squad is full. You may register up to ten players under 18.") }
        guard LocalPlayerViews.counts(try career.snapshot()).total < 35 else { throw Failure.business("The club squad is full. You may have up to 35 players across the main and reserve squads.") }
        let next = try add(career.players.compactMap{$0["player_key"]?.integer}.max().flatMap(Int.init(exactly:)) ?? -1,1), years = max(1,18-trial.matchInt("age"))
        for field in ["trialist_key","trial_matches_remaining","trial_matches_completed","review_pending"] { trial.removeValue(forKey:field) }
        trial["player_key"] = .integer(Int64(next)); trial["club_key"] = .integer(Int64(career.human)); trial["proficiency"] = .string("Natural"); trial["preferred_foot"] = .string(trial["position"] == .string("Left back") ? "Left":"Right")
        trial["potential"] = .integer(Int64(trial.matchInt("potential",default:min(255,trial.matchInt("ability")+35)))); trial["maximum_ability"] = .integer(Int64(trial.matchInt("ability")))
        trial["fitness"] = .integer(230); trial["form"] = .integer(128); trial["confidence"] = .integer(128); trial["registered"] = .bool(true); trial["squad_status"] = .string("reserve"); trial["assessment_seed"] = .integer(Int64(next%255))
        trial["contract"] = .object(["expires_tick":.integer(Int64(try LocalContractClock.expiryAfterYears(career.snapshot(),years:years))),"weekly_wage_minor_units":.integer(25000),"promised_role":.string("Prospect"),"renewal_cooldown_until_tick":.null,"youth_contract":.bool(true)])
        trial["listed"] = .bool(false); trial["last_transfer_tick"] = .null; career.players.append(.object(trial)); trials.remove(at:i); saveTrials(&career,trials)
    }
    static func retainTrialist(_ career: inout LocalLivingCareer, key: String) throws {
        try career.ensure(); var trials = try trialists(career)
        guard let i = trials.firstIndex(where:{$0["trialist_key"] == .string(key)}), var row = trials[i].object, row.matchBool("review_pending") else { throw Failure.business("That trialist does not have a pending review.") }
        guard row.matchInt("trial_matches_remaining") > 0 else { throw Failure.business("The trial has ended. Sign the player as a youth or release them.") }
        row["review_pending"] = .bool(false); trials[i] = .object(row); saveTrials(&career,trials)
    }
    static func releaseTrialist(_ career: inout LocalLivingCareer, key: String) throws {
        try career.ensure(); var trials = try trialists(career)
        guard let i = trials.firstIndex(where:{$0["trialist_key"] == .string(key)}) else { throw Failure.business("That trialist is no longer available.") }
        trials.remove(at:i); saveTrials(&career,trials)
    }
    static func requestStadium(_ career: inout LocalLivingCareer, capacity: Int) throws {
        try career.ensure(); guard var stadium = career.living["stadium"]?.object else { throw Failure.malformedWorld }
        let current = stadium.matchInt("capacity")
        guard stadium["project"] == nil || stadium["project"] == .null, capacity > current, capacity <= (try add(current,20000)) else { throw Failure.business("That stadium project cannot be approved.") }
        let cost = try multiply(capacity-current,85000)
        guard var economy = career.world["economy"]?.object, cost <= economy.matchInt("cash_minor_units") else { throw Failure.business("The club cannot make the exact stadium commitment.") }
        let cash = try add(economy.matchInt("cash_minor_units"),-cost); economy["cash_minor_units"] = .integer(Int64(cash))
        var ledger = economy["ledger"]?.array ?? []; ledger.append(.object(["tick":economy["market_tick"] ?? .null,"category":.string("stadium-commitment"),"amount_minor_units":.integer(Int64(-cost)),"balance_minor_units":.integer(Int64(cash)),"description":.string("Stadium expansion commitment")])); economy["ledger"] = .array(ledger); career.world["economy"] = .object(economy)
        stadium["project"] = .object(["target_capacity":.integer(Int64(capacity)),"cost_minor_units":.integer(Int64(cost)),"home_matches_remaining":.integer(Int64(10+career.season%6))]); career.living["stadium"] = .object(stadium)
        var club = career.clubs[career.human].object!; club["stadium_capacity"] = .integer(Int64(try multiply(current,9)/10)); career.clubs[career.human] = .object(club)
    }
}
