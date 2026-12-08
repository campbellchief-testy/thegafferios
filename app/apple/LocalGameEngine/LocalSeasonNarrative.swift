import Foundation

/// The narrative methods reached by LivingCareerEngine.ensure, including restored table contexts.
extension LocalLivingCareer {
    private func expectation(_ category: String, _ label: String, _ detail: String, status: String = "ongoing", target: Int? = nil) -> LocalJSONValue {
        var e: [String:LocalJSONValue] = ["category":.string(category),"label":.string(label),"detail":.string(detail),"status":.string(status)]; if let t = target { e["target_rank"] = .integer(Int64(t)) }; return .object(e)
    }
    private func narrativeExpectedRank() -> Int {
        let keys = division(human)["clubs"]?.array?.compactMap{$0.integer.map(Int.init)} ?? [human]
        let sorted = keys.enumerated().sorted { a,b in let l = clubs[a.element].object!.matchInt("strength"), r = clubs[b.element].object!.matchInt("strength"); return l == r ? a.offset < b.offset : l > r }
        return (sorted.firstIndex{$0.element == human} ?? 0)+1
    }
    private func leagueExpectation(target: Int? = nil, status: String = "pending") -> LocalJSONValue {
        let target = target ?? narrativeExpectedRank(), d = division(human), size = max(1,d["clubs"]?.array?.count ?? 0), name = d.matchString("name"), relegation = name == "Euro Super League" ? 0 : name == "League Two" ? 1 : 3
        let text: (String,String)
        if target <= 2 { text = ("Challenge for the title","The board expects the club to compete at the very top of the table.") }
        else if target <= min(6,size) { text = ("Finish in the top six","The board expects the club to remain among the division’s leading sides.") }
        else if target <= (size+1)/2 { text = ("Secure a top-half finish","The board expects a strong campaign in the upper half of the division.") }
        else if relegation > 0 && target >= max(1,size-relegation) { text = ("Avoid relegation","The board’s priority is to keep the club safely in the division.") }
        else { text = ("Consolidate in the division","The board expects a stable, competitive league campaign.") }
        return expectation("league",text.0,text.1,status:status,target:target)
    }
    private func initialNarrative() -> [String:LocalJSONValue] {
        let c = humanClub, p = c["chairman_profile"]!.object!, rep = c.matchString("reputation",default:"Local")
        let cup = ["World":"Challenge for major cup honours","Continental":"Reach the latter stages of a cup","National":"Make a serious cup run"][rep] ?? "Give the supporters a cup run"
        var expectations = [leagueExpectation(),expectation("cups",cup,"Cup performances will form part of the end-of-season review.")]
        if p.matchInt("youth_focus",default:50) >= 70 { expectations.append(expectation("youth","Develop the next generation",p.matchInt("youth_focus",default:50) >= 90 ? "The chairman expects academy players to earn meaningful first-team opportunities." : "Young players should have a visible route into the senior side.")) }
        let tactics = LocalTeamTactics.normalize((c["default_tactics"]?.object ?? [:]).compactMapValues{$0.string}), mentality = LocalTeamTactics.mentality(tactics)
        let identity: (String,String)
        switch mentality {
        case "all-out": identity = ("Play fearless attacking football","The crowd expects ambition, goals and front-foot football.")
        case "attacking": identity = ("Take the game to the opposition","The board wants positive football without losing control of matches.")
        case "cautious": identity = ("Build a disciplined, difficult-to-beat side","Organisation, resilience and defensive standards matter at this club.")
        default: identity = ("Play purposeful, balanced football","The team should combine control with enough ambition to excite the crowd.")
        }
        expectations.append(expectation("identity",identity.0,identity.1))
        if p.matchInt("prudence",default:50) >= 65 { let e = world["economy"]?.object ?? [:]; expectations.append(expectation("finance","Keep wages under control","Remain within the weekly wage budget while keeping the squad competitive.",status:e.matchInt("wage_budget_minor_units") > 0 && e.matchInt("weekly_payroll_minor_units") > e.matchInt("wage_budget_minor_units") ? "at-risk" : "on-track")) }
        for pair in [["Liverpool","Manchester Utd"],["Manchester Utd","Arsenal"],["Arsenal","Chelsea"],["Rangers","Celtic"]] {
            let source = c.matchString("source_name",default:c.matchString("name")); if let i = pair.firstIndex(of:source) { expectations.append(expectation("rivalry","Deliver against "+pair[1-i],"The chairman and supporters place special importance on the season’s rivalry fixtures.")); break }
        }
        return ["season":.integer(Int64(season)),"club_key":.integer(Int64(human)),"club_name":c["name"]!,"expectations":.array(expectations),"league_title_clinched":.bool(false),"league_title_clinched_tick":.null,"current":.null,"history":.array([])]
    }
    mutating func ensureSeasonNarrative() {
        var n = living["narrative"]?.object ?? [:]
        if n.isEmpty || n.matchInt("season") != season || n.matchInt("club_key",default:-1) != human { n = initialNarrative() }
        else if var current = n["current"]?.object { var fresh = tableContext(); if fresh["kind"] == .string("champions") { fresh["championship_clinched_now"] = .bool(current["context"]?.object?.matchBool("championship_clinched_now") ?? false) }; current["context"] = .object(fresh); n["current"] = .object(current) }
        n.defaultValue("league_title_clinched",.bool(false)); n.defaultValue("league_title_clinched_tick",.null)
        var expectations = n["expectations"]?.array ?? []
        if let i = expectations.firstIndex(where:{$0["category"] == .string("league")}) { expectations[i] = leagueExpectation(target:expectations[i]["target_rank"]?.integer.map(Int.init),status:expectations[i]["status"]?.string ?? "pending") }
        if let a = board["appointment_context"]?.object, a.matchInt("season") == season, a.matchInt("club_key",default:-1) == human, let i = expectations.firstIndex(where:{$0["category"] == .string("league")}) { var e = expectations[i].object!; e["label"] = .string(a.matchString("objective")); e["detail"] = .string(a.matchString("detail")); e["target_rank"] = .integer(Int64(a.matchInt("target_rank"))); expectations[i] = .object(e) }
        let competitions = (world["cups"]?.object.map{Array($0.values)} ?? [])+(world["european_competitions"]?.object.map{Array($0.values)} ?? [])
        if competitions.contains(where:{$0["winner"] == .integer(Int64(human))}) { expectations = expectations.map { value in var e = value.object!; if e["category"] == .string("cups") { e["status"] = .string("achieved") }; return .object(e) } }
        n["expectations"] = .array(expectations); living["narrative"] = .object(n); board["expectations"] = .array(expectations)
        if let e = expectations.first(where:{$0["category"] == .string("league")}) { board["expected_league_position"] = e["target_rank"] ?? .integer(Int64(expectedRank(human))); if manager.matchString("status",default:"employed") == "employed" && !board.matchBool("dismissed"), let label = e["label"]?.string { board["objective"] = .string(label) } }
    }
    private func ordinal(_ n: Int) -> String { "\(n)"+((11...13).contains(n%100) ? "th" : [1:"st",2:"nd",3:"rd"][n%10] ?? "th") }
    private func tableContext() -> [String:LocalJSONValue] {
        let d = division(human); guard let keys = d["clubs"]?.array?.compactMap({$0.integer.map(Int.init)}), !keys.isEmpty else { return ["kind":.string("none"),"label":.string("No league context"),"detail":.string(""),"points_gap":.integer(0),"matches_remaining":.integer(0)] }
        let t = table(human), rank = t.matchInt("rank",default:1), played = t.matchInt("played"), points = t.matchInt("points"), total = max(0,(keys.count-1)*2), remaining = max(0,total-played)
        func pointsAt(_ rank: Int, fallback: Int) -> Int { keys.first{table($0).matchInt("rank") == rank}.map{table($0).matchInt("points")} ?? fallback }
        let leader = keys.first{table($0).matchInt("rank") == 1} ?? keys[0], leaderPoints = table(leader).matchInt("points"), runnerPoints = pointsAt(2,fallback:points), gap = rank == 1 ? max(0,points-runnerPoints) : max(0,leaderPoints-points), gapLabel = "\(gap) "+(gap == 1 ? "point" : "points")
        let clinched = rank == 1 && keys.allSatisfy { $0 == human || table($0).matchInt("points")+max(0,total-table($0).matchInt("played"))*3 < points }
        let name = d.matchString("name"), relegation = name == "Euro Super League" ? 0 : name == "League Two" ? 1 : 3, safeRank = keys.count-relegation, unsafe = rank > safeRank
        let relegationGap = unsafe ? max(0,pointsAt(safeRank,fallback:points)-points) : max(0,points-pointsAt(safeRank+1,fallback:points))
        let europe = name == "Premier League", insideEurope = rank <= 2, europeGap = insideEurope ? max(0,points-pointsAt(3,fallback:points)) : max(0,pointsAt(2,fallback:points)-points)
        let promotion = !["Premier League","Euro Super League"].contains(name), promotionRank = min(3,keys.count), promotionGap = max(0,pointsAt(promotionRank,fallback:points)-points)
        func context(_ kind: String, _ label: String, _ detail: String, _ gap: Int, inside: Bool? = nil) -> [String:LocalJSONValue] { var c: [String:LocalJSONValue] = ["kind":.string(kind),"label":.string(label),"detail":.string(detail),"points_gap":.integer(Int64(gap)),"matches_remaining":.integer(Int64(remaining))]; if let i = inside { c["is_inside_target"] = .bool(i) }; return c }
        if clinched { var c = context("champions","League champions","Champions with \(remaining) league matches remaining after building an unassailable \(gapLabel) lead.",gap); c["championship_clinched_now"] = .bool(false); return c }
        if played >= 3 && rank <= 4 && (rank == 1 || gap <= 6) { return context("title-race",rank == 1 ? "Leading the title race" : "In the title race",rank == 1 ? (gap == 0 ? "Level on points at the top with \(remaining) league matches remaining." : "\(gapLabel) clear with \(remaining) league matches remaining.") : "\(gapLabel) off the lead with \(remaining) league matches remaining.",gap) }
        if played >= 3 && europe && (insideEurope || (rank <= 5 && europeGap <= 10)) {
            let label = "European qualification places", g = "\(europeGap) "+(europeGap == 1 ? "point" : "points")
            let detail = insideEurope ? (europeGap == 0 ? "Holding a \(label) place on goal difference with \(remaining) league matches remaining." : "\(g) clear of the \(label) line with \(remaining) league matches remaining.") : (europeGap == 0 ? "Level on points with the \(label) line with \(remaining) league matches remaining." : "\(g) short of the \(label) line with \(remaining) league matches remaining.")
            return context("european-race",insideEurope ? "In the \(label)" : "Chasing European qualification",detail,europeGap,inside:insideEurope)
        }
        if played >= 3 && promotion && rank <= promotionRank+3 && promotionGap <= 6 { return context("promotion-race",rank <= promotionRank ? "In the promotion places" : "Chasing promotion",rank <= promotionRank ? "Promotion is in reach with \(remaining) league matches remaining." : "\(promotionGap) points separate the club from the promotion places.",promotionGap) }
        if played >= 3 && relegation > 0 && (unsafe || (rank >= safeRank-3 && relegationGap <= 10)) {
            let g = "\(relegationGap) "+(relegationGap == 1 ? "point" : "points")
            let detail = unsafe ? (relegationGap == 0 ? "Safety is separated only by goal difference with \(remaining) league matches remaining." : "Safety is \(g) away with \(remaining) league matches remaining.") : (relegationGap == 0 ? "Clear of the relegation zone only on goal difference with \(remaining) league matches remaining." : "The club is \(g) clear of the relegation zone with \(remaining) league matches remaining.")
            return context("relegation-battle",unsafe ? "In the relegation places" : "Above the relegation zone",detail,relegationGap,inside:unsafe)
        }
        let top = rank <= max(6,(keys.count+1)/2); return context(top ? "top-half" : "mid-table",top ? "Pushing up the table" : "Mid-table campaign","\(ordinal(rank)) place with \(remaining) league matches remaining.",0)
    }
}
