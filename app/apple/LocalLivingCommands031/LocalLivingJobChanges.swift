import Foundation

internal enum LocalLivingJobChanges {
    typealias Failure = LocalLivingCommands.Failure
    static func recentlyManaged(_ career: LocalLivingCareer, name: String) -> Bool {
        let minimum = career.season-2
        return (career.manager["employment_history"]?.array ?? []).contains { row in
            let end = row["to_season"], from = row["from_season"]?.integer ?? 0
            return row["club_name"] == .string(name) && (end == nil || end == .null ? from : end?.integer ?? 0) >= Int64(minimum)
        }
    }
    static func hiringScore(_ career: LocalLivingCareer) -> Int {
        let s = career.manager["reputation_scores"]?.object ?? [:]
        return (s.matchInt("results")*6+s.matchInt("transfers")*2+s.matchInt("development")+s.matchInt("infrastructure"))/10
    }
    static func applyJob(_ career: inout LocalLivingCareer, name: String) throws {
        try career.ensure()
        guard career.playable(name) else { throw Failure.business("Non-league clubs are not available as management jobs.") }
        guard career.search["offer"] == nil || career.search["offer"] == .null else { throw Failure.business("Accept or decline the current job offer before applying elsewhere.") }
        guard career.manager["club_name"] != .string(name) else { throw Failure.business("You already manage this club.") }
        guard let club = career.club(named:name) else { throw Failure.malformedWorld }
        if recentlyManaged(career,name:name) || hiringScore(career) < LocalLivingCareer.score(club.matchString("reputation")) { career.search["last_outcome"] = .string("\(name) are not interested."); return }
        career.createJobOffer(name)
    }
    static func respondOffer(_ career: inout LocalLivingCareer, id: String, accept: Bool) throws {
        try career.ensure()
        guard let offer = career.search["offer"]?.object, offer["offer_id"] == .string(id) else { throw Failure.business("That job offer is no longer available.") }
        let name = offer.matchString("club_name"); career.search["offer"] = .null
        if !accept { career.search["last_outcome"] = .string("You declined \(name)'s job offer."); return }
        if recentlyManaged(career,name:name) { career.search["last_outcome"] = .string("\(name) are not interested."); return }
        try appoint(&career,name:name,reason:"Accepted job offer"); career.search["last_outcome"] = .string("You accepted \(name)'s job offer.")
    }
    static func respondApproach(_ career: inout LocalLivingCareer, identifier: String, accept: Bool) throws {
        try career.ensure(); var approaches = career.search["approaches"]?.array ?? []
        let index = approaches.firstIndex{($0["approach_id"] == .string(identifier) || $0["club_name"] == .string(identifier)) && $0["status"] == .string("pending")}
        let historical = approaches.first{$0["approach_id"] == .string(identifier) || $0["club_name"] == .string(identifier)}
        let name = index.flatMap{approaches[$0]["club_name"]?.string} ?? historical?["club_name"]?.string ?? identifier
        guard let i = index else {
            if !accept { career.search["last_outcome"] = .string("You declined \(name)'s approach."); return }
            throw Failure.business("That approach is no longer available.")
        }
        guard var approach = approaches[i].object else { throw Failure.malformedWorld }
        if accept && recentlyManaged(career,name:name) {
            approach["status"] = .string("rejected"); approaches[i] = .object(approach); career.search["approaches"] = .array(approaches)
            career.search["last_outcome"] = .string("\(name) withdrew their approach because you worked there within the last two seasons."); return
        }
        approach["status"] = .string(accept ? "accepted":"rejected"); approaches[i] = .object(approach); career.search["approaches"] = .array(approaches)
        career.search["last_outcome"] = .string(accept ? "You accepted \(name)'s approach.":"You declined \(name)'s approach.")
        if accept { try appoint(&career,name:name,reason:"Accepted unsolicited approach") }
    }
    static func departure(_ career: inout LocalLivingCareer, name: String) {
        var history = career.manager["employment_history"]?.array ?? []
        if let i = history.lastIndex(where:{$0["club_name"] == .string(name) && ($0["to_season"] == nil || $0["to_season"] == .null)}), var row = history[i].object {
            row["to_season"] = .integer(Int64(career.season)); row["departure"] = .string("left"); history[i] = .object(row); career.manager["employment_history"] = .array(history)
        }
    }
    static func closeApproaches(_ career: inout LocalLivingCareer) {
        guard career.manager.matchString("status",default:"employed") == "employed" else { return }
        let name = career.manager.matchString("club_name")
        career.search["approaches"] = .array((career.search["approaches"]?.array ?? []).map { value in
            var row = value.object!; let club = row.matchString("club_name")
            if row.matchString("status",default:"pending") == "pending" && (club == name || !career.worthConsidering(club)) { row["status"] = .string("rejected") }
            return .object(row)
        })
    }
    static func appoint(_ career: inout LocalLivingCareer, name: String, reason: String) throws {
        guard career.playable(name) else { throw Failure.business("Non-league clubs are not available as management jobs.") }
        guard let key = career.clubs.firstIndex(where:{$0["name"] == .string(name)}) else { throw Failure.business("That club is no longer available.") }
        career.search["offer"] = .null
        let finances = try LocalClubFinance.package(LocalEconomyState(root:career.snapshot().state.object!),club:key)
        let previousHuman = career.human
        career.players = career.players.map { value in var p = value.object!; if p.matchInt("club_key") == previousHuman { p.removeValue(forKey:"squad_status") }; return .object(p) }
        if let previous = career.manager["club_name"]?.string, previous != name { departure(&career,name:previous) }
        var managers = career.ai, unemployed = career.living["unemployed_managers"]?.array ?? []
        for i in managers.indices where managers[i]["club_name"] == .string(name) && managers[i].object!.matchString("status",default:"employed") == "employed" {
            var displaced = managers[i].object!; displaced["club_name"] = .null; displaced["previous_club_name"] = .string(name); displaced["status"] = .string("unemployed"); unemployed.append(.object(displaced))
            var prior = managers[i].object!; prior["status"] = .string("departed"); managers[i] = .object(prior)
        }
        career.ai = managers; career.living["unemployed_managers"] = .array(unemployed)
        career.world["human_club_key"] = .integer(Int64(key))
        var economy = career.world["economy"]?.object ?? [:]
        for (target,source) in [("cash_minor_units","balance_minor_units"),("transfer_budget_minor_units","transfer_budget_minor_units"),("base_wage_budget_minor_units","wage_budget_minor_units"),("wage_budget_minor_units","wage_budget_minor_units"),("overdraft_limit_minor_units","overdraft_limit_minor_units")] { economy[target] = finances[source]! }
        economy["embargo"] = .bool(false); economy["overdraft_review"] = .object(["active":.bool(false),"listed_player_count":.integer(0),"warning":.null]); economy.removeValue(forKey:"chairman_support")
        for field in ["pending_bids","free_agent_negotiations","incoming_offers"] { economy[field] = .array([]) }
        economy["budget_review"] = .object(["season":.integer(Int64(career.season)),"weekly_payroll_minor_units":finances["weekly_payroll_minor_units"]!,"wage_overage_minor_units":.integer(0),"over_budget_weeks":.integer(0),"board_confidence_change":.integer(0),"status":.string("within-budget"),"warning":.null]); career.world["economy"] = .object(economy)
        career.manager["status"] = .string("employed"); career.manager["club_name"] = .string(name); closeApproaches(&career)
        var history = career.manager["employment_history"]?.array ?? []; history.append(.object(["club_name":.string(name),"from_season":.integer(Int64(career.season)),"to_season":.null,"departure":.null])); career.manager["employment_history"] = .array(Array(history.suffix(50)))
        career.board["dismissed"] = .bool(false); career.board["confidence"] = .integer(55); career.board["warning"] = .null
        for field in ["performance_review","season_grace_through_match","assessment"] { career.board.removeValue(forKey:field) }
        let chairman: LocalJSONValue
        if let existing = career.clubs[key]["chairman_profile"], existing != .null {
            guard existing.object != nil || existing.array != nil else { throw Failure.unsupportedShape }
            chairman = existing
        } else {
            let sourceName: String
            if let source = career.clubs[key]["source_name"], source != .null {
                guard let text = source.string else { throw Failure.unsupportedShape }; sourceName = text
            } else { sourceName = name }
            // PHP forClub(sourceName) uses National and the source-name CRC when optional arguments are omitted.
            let generated = LocalWorldClubRules.chairman(sourceName,"National",LocalWorldClubRules.crc(sourceName))
            chairman = .object(try generated.mapValues { value in
                if let number = value as? Int { return LocalJSONValue.integer(Int64(number)) }
                if let text = value as? String { return LocalJSONValue.string(text) }
                throw Failure.unsupportedShape
            })
        }
        career.board["chairman_profile"] = chairman; let patience = max(0,min(100,(chairman.object ?? [:]).matchInt("patience",default:55)))
        career.board["appointment_matches_played"] = .integer(0); career.board["appointment_grace_matches"] = .integer(Int64(LocalLivingCareer.grace(patience)))
        let context = appointmentContext(career,key:key)
        career.board["appointment_context"] = .object(context); career.board["objective"] = context["objective"]!; career.board["expected_league_position"] = context["target_rank"]!
        career.living["vacancies"] = .array((career.living["vacancies"]?.array ?? []).filter{$0["club_name"] != .string(name)})
        var events = career.living["world_history"]?.array ?? []; events.append(.object(["season":.integer(Int64(career.season)),"event":.string(reason),"club_name":.string(name)])); career.living["world_history"] = .array(Array(events.suffix(200)))
        career.search["recovery_club_name"] = .null
        career.search["appointment_announcement"] = .object(["appointment_id":.string("appointment-\(career.season)-\(career.calendar.matchInt("tick"))-\(key)-\(history.suffix(50).count)"),"club_name":.string(name),"division":career.clubs[key]["division"]!,"balance_minor_units":finances["balance_minor_units"]!,"transfer_budget_minor_units":finances["transfer_budget_minor_units"]!,"wage_budget_minor_units":finances["wage_budget_minor_units"]!,"available_wage_budget_minor_units":finances["available_wage_budget_minor_units"]!,"objective":context["objective"]!,"objective_detail":context["detail"]!,"inherited_position":context["inherited_position"]!,"league_matches_remaining":context["matches_remaining"]!,"season":.integer(Int64(career.season)),"tick":.integer(Int64(career.calendar.matchInt("tick"))),"chairman_quote":.string("We believe this manager can take \(name) forward, and the board has provided a clear budget to do it."),"fan_quote":.string("A new boss means a fresh start. We want ambition, smart signings and a team we can believe in.")])
        career.ensureSeasonNarrative(); try career.ensureAICoverage()
    }
    static func appointmentContext(_ career: LocalLivingCareer, key: Int) -> [String:LocalJSONValue] {
        let division = (career.world["divisions"]?.array ?? []).first{($0["clubs"]?.array ?? []).contains(.integer(Int64(key)))}?.object ?? [:]
        let name = division.matchString("name",default:career.clubs[key].object!.matchString("division")), size = max(1,division["clubs"]?.array?.count ?? 0), rank = max(1,min(size,career.table(key).matchInt("rank",default:size)))
        let remaining = (career.world["fixtures"]?.array ?? []).filter{$0["competition"] == .string(name) && $0["home_goals"] == .null && ($0["home_club_key"] == .integer(Int64(key)) || $0["away_club_key"] == .integer(Int64(key)))}.count
        let relegation = name == "Euro Super League" ? 0:name == "League Two" ? 1:3, safe = relegation > 0 ? max(1,size-relegation):size, half = (size+1)/2, objective: String, target: Int
        if relegation > 0 && rank > safe { objective = "Climb out of the relegation places"; target = safe }
        else if remaining <= 8 { objective = "Stabilise the club through the run-in"; target = rank }
        else if rank <= min(6,size) { objective = "Protect a top-six place"; target = min(6,size) }
        else if rank <= half { objective = "Secure a top-half finish"; target = half }
        else { objective = "Secure a stable league finish"; target = min(safe,rank) }
        let ordinal = String(rank)+((11...13).contains(rank%100) ? "th":[1:"st",2:"nd",3:"rd"][rank%10] ?? "th"), word = remaining == 1 ? "match":"matches"
        return ["season":.integer(Int64(career.season)),"club_key":.integer(Int64(key)),"inherited_position":.integer(Int64(rank)),"matches_remaining":.integer(Int64(remaining)),"objective":.string(objective),"detail":.string("You inherit the club in \(ordinal) place with \(remaining) league \(word) remaining. The board will judge the recovery from that starting point."),"target_rank":.integer(Int64(target))]
    }
}
