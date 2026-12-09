import Foundation

/// AI assessments only. Existing ensure/pool/intake/narrative dependencies run in full.
/// Source equivalence is provisional; experimental PHP parity is deferred to user approval.
public enum LocalAIManagerAssessment {
    public enum Failure: Error, Equatable { case malformedWorld, unsupportedWorldShape, arithmeticOverflow }
    fileprivate static func add(_ a: Int,_ b: Int) throws -> Int { let (v,o)=a.addingReportingOverflow(b);guard !o else { throw Failure.arithmeticOverflow };return v }
    fileprivate static func sub(_ a: Int,_ b: Int) throws -> Int { let (v,o)=a.subtractingReportingOverflow(b);guard !o else { throw Failure.arithmeticOverflow };return v }
    fileprivate static func mul(_ a: Int,_ b: Int) throws -> Int { let (v,o)=a.multipliedReportingOverflow(by:b);guard !o else { throw Failure.arithmeticOverflow };return v }
    fileprivate static func n(_ v: Int) -> LocalJSONValue { .integer(Int64(v)) }
    /// Reused helpers assume indexed game arrays. Reject unsupported adapters before their force unwraps.
    private static func validate(_ input: LocalWorldState) throws {
        let w=input.state
        guard w["base_seed"]?.integer != nil,let calendar=w["calendar"]?.object,calendar["season"]?.integer != nil,
              let clubs=w["clubs"]?.array,!clubs.isEmpty,let human=w["human_club_key"]?.integer,human>=0,human<clubs.count,
              let players=w["players"]?.array,let divisions=w["divisions"]?.array,let fixtures=w["fixtures"]?.array else { throw Failure.malformedWorld }
        // Native arithmetic adapter boundary for legacy counters used by unchecked reused helpers.
        // Keep the full Int64 seed domain: named RNG consumes its exact signed decimal representation.
        func numericSafety(_ value: LocalJSONValue,_ path: [String]) throws {
            switch value {
            case .integer(let v):if path != ["base_seed"] && (v > Int64(Int.max/4096) || v < Int64(Int.min/4096)) { throw Failure.arithmeticOverflow }
            case .array(let a):for (i,v) in a.enumerated() { try numericSafety(v,path+[String(i)]) }
            case .object(let o):for (k,v) in o { try numericSafety(v,path+[k]) }
            default:break
            }
        }
        try numericSafety(w,[])
        for c in clubs { guard c.object != nil,c["name"]?.string != nil,c["club_key"]?.integer != nil,c["stadium_capacity"]?.integer != nil else { throw Failure.malformedWorld } }
        for p in players { guard p.object != nil,p["player_key"]?.integer != nil,p["club_key"]?.integer != nil else { throw Failure.malformedWorld };if let contract=p["contract"],contract != .null && contract != .array([]) && contract.object == nil { throw Failure.unsupportedWorldShape } }
        for d in divisions { guard let keys=d["clubs"]?.array,d["name"]?.string != nil else { throw Failure.malformedWorld };for k in keys { guard let i=k.integer,i>=0,i<clubs.count else { throw Failure.malformedWorld } } }
        // Narrative and ensure table lookups reach division members, not just the human row.
        let lastReachedTable = max(Int(human),divisions.flatMap { $0["clubs"]!.array!.map { Int($0.integer!) } }.max() ?? Int(human))
        if let tables=w["tables"],tables != .null { guard let rows=tables.array,rows.count>lastReachedTable,rows.allSatisfy({$0.object != nil}) else { throw Failure.unsupportedWorldShape } }
        for f in fixtures {
            guard f.object != nil,f["date"]?.string != nil,let hg=f["home_goals"],hg == .null || hg.integer != nil,
                  let h=f["home_club_key"]?.integer,let a=f["away_club_key"]?.integer,h>=0,a>=0,h<clubs.count,a<clubs.count else { throw Failure.malformedWorld }
            if hg != .null { guard f["away_goals"]?.integer != nil else { throw Failure.unsupportedWorldShape } }
        }
        if let living=w["living"],living != .null && living != .array([]) {
            guard let l=living.object else { throw Failure.unsupportedWorldShape }
            for key in ["ai_managers","unemployed_managers","vacancies","manager_news","world_history"] {
                if let rows=l[key],rows != .null { guard let rows=rows.array,rows.allSatisfy({$0.object != nil}) else { throw Failure.unsupportedWorldShape } }
            }
            if let sequence=l["manager_sequence"]?.integer,sequence<0 { throw Failure.unsupportedWorldShape }
            for key in ["manager","board","job_search","youth","stadium"] { if let v=l[key],v != .null && v != .array([]) && v.object == nil { throw Failure.unsupportedWorldShape } }
            // These reached helpers consume object rows directly; reject malformed restored values before reuse.
            for (section,fields) in [("manager",["reputation_scores","reputation","reputation_markers"]),("board",["chairman_profile"])] {
                for field in fields { if let value=l[section]?[field],value != .null && value.object == nil { throw Failure.unsupportedWorldShape } }
            }
            for (section,fields) in [("manager",["employment_history","history","transfer_history"]),("job_search",["approaches"]),("youth",["trialists"])] {
                for field in fields { if let value=l[section]?[field],value != .null { guard let rows=value.array,rows.allSatisfy({$0.object != nil}) else { throw Failure.unsupportedWorldShape } } }
            }
            for key in ["ai_managers","unemployed_managers"] { for row in l[key]?.array ?? [] {
                if let name=row["name"],name.string == nil { throw Failure.unsupportedWorldShape }
                if (row["name_version"]?.integer ?? 1)>=3 && row["name"]?.string == nil { throw Failure.unsupportedWorldShape }
                for field in ["confidence","patience","poor_run","assessments","ability"] { if let v=row[field],v != .null && v.integer == nil { throw Failure.unsupportedWorldShape } } } }
        }
    }
    public static func assess(world input: LocalWorldState,catalogue: LocalCountryCatalogue,date: String,preferredClubKey: Int? = nil) throws -> LocalWorldState {
        try validate(input)
        var career=LocalLivingCareer(world:input,catalogue:catalogue)
        try career.ensure()
        try career.ai021ProgressVacancies()
        try career.ai021Assess(date:date,preferred:preferredClubKey)
        return try career.snapshot()
    }
}

// Uniquely named implementation members keep the selected Living source untouched.
extension LocalLivingCareer {
    private typealias A021 = LocalAIManagerAssessment
    private func ai021Table(_ key: Int) -> [String:LocalJSONValue] { world["tables"]?.array.flatMap { $0.indices.contains(key) ? $0[key].object : nil } ?? [:] }
    private func ai021RecentPoints(_ key: Int) -> Int {
        let name=clubs[key]["division"]?.string ?? ""
        let eligible=(world["fixtures"]?.array ?? []).filter { f in f["home_goals"] != .null && f["competition"] == .string(name) && (f["home_club_key"] == .integer(Int64(key)) || f["away_club_key"] == .integer(Int64(key))) }
        return eligible.suffix(5).reduce(0) { total,f in let home=f["home_club_key"] == .integer(Int64(key));let goals=Int((home ? f["home_goals"] : f["away_goals"])?.integer ?? 0),against=Int((home ? f["away_goals"] : f["home_goals"])?.integer ?? 0);return total+(goals>against ? 3 : goals==against ? 1 : 0) }
    }
    mutating func ai021Assess(date: String,preferred: Int?) throws {
        let losses=Set((world["fixtures"]?.array ?? []).compactMap { fixture -> Int? in
            guard fixture["date"] == .string(date),let home=fixture["home_goals"]?.integer,let away=fixture["away_goals"]?.integer,home != away else { return nil }
            let key=Int((home<away ? fixture["home_club_key"] : fixture["away_club_key"])!.integer!)
            return key == human ? nil : key
        })
        var managerByClub: [Int:Int]=[:]
        for (i,m) in ai.enumerated() where m["status"] == .string("employed") {
            if let key=clubs.firstIndex(where:{$0["name"] == m["club_name"]}),losses.contains(key) { managerByClub[key]=i }
        }
        var candidates=managerByClub.keys.sorted()
        if let preferred=preferred,managerByClub[preferred] != nil { candidates=[preferred]+candidates.filter{$0 != preferred} }
        for key in candidates {
            let index=managerByClub[key]!
            var rows=ai,m=rows[index].object!
            let t=ai021Table(key),rank=t.matchInt("rank",default:1),played=t.matchInt("played"),expected=expectedRank(key),points=ai021RecentPoints(key),patience=m.matchInt("patience")
            m["assessments"]=A021.n(try A021.add(m.matchInt("assessments"),1))
            m["poor_run"]=A021.n(points<=4 && rank>expected ? try A021.add(m.matchInt("poor_run"),1) : max(0,try A021.sub(m.matchInt("poor_run"),1)))
            let position=max(-8,min(4,try A021.sub(expected,rank))),form=points<=1 ? -8 : points<=4 ? -4 : points<=7 ? -1 : 2
            var change=try A021.add(position,form)
            if change<0 {
                let numerator=try A021.mul(-change,A021.sub(135,patience)),scaled=ceil(Double(numerator)/85)
                guard scaled.isFinite,scaled>=Double(Int.min),scaled < -Double(Int.min) else { throw A021.Failure.arithmeticOverflow }
                change = -max(1,Int(scaled))
            }
            m["confidence"]=A021.n(max(0,min(100,try A021.add(m.matchInt("confidence"),change))))
            rows[index] = .object(m);ai=rows
            let grace=try A021.add(5,patience/20),threshold=try A021.sub(24,patience/5)
            if played>=grace && m.matchInt("poor_run")>=2 && m.matchInt("confidence")<=threshold { try ai021Dismiss(index:index,key:key,rank:rank,points:points) }
        }
        try ai021Approach()
    }
    private static func ai021Ordinal(_ n: Int) -> String { String(n)+((11...13).contains(n%100) ? "th" : [1:"st",2:"nd",3:"rd"][n%10] ?? "th") }
    private mutating func ai021News(_ event: [String:LocalJSONValue]) {
        var news=living["manager_news"]?.array ?? [];news.append(.object(event));living["manager_news"] = .array(Array(news.suffix(20)))
        var history=living["world_history"]?.array ?? [];history.append(.object(["season":event["season"]!,"event":event["headline"]!,"club_name":event["club_name"]!]));living["world_history"] = .array(Array(history.suffix(200)))
    }
    private mutating func ai021Dismiss(index: Int,key: Int,rank: Int,points: Int) throws {
        var rows=ai,m=rows[index].object!;m["status"] = .string("dismissed");rows[index] = .object(m);ai=rows
        let name=clubs[key]["name"]!,managerName=m["name"]!
        var pool=living["unemployed_managers"]?.array ?? []
        if !pool.contains(where:{($0["manager_id"] ?? .null) == (m["manager_id"] ?? .null)}) { var copy=m;copy["club_name"] = .null;copy["previous_club_name"]=name;copy["status"] = .string("unemployed");pool.append(.object(copy));living["unemployed_managers"] = .array(pool) }
        var vacancies=living["vacancies"]?.array ?? [];vacancies.append(.object(["club_key":A021.n(key),"club_name":name,"manager_index":A021.n(index),"dismissed_manager":managerName,"age":.integer(0),"status":.string("open")]));living["vacancies"] = .array(Array(vacancies.suffix(20)))
        ai021News(["type":.string("dismissal"),"headline":.string("AXED! \(name.string!) sack \(managerName.string!)"),"detail":.string("The board acted with the club \(Self.ai021Ordinal(rank)) and only \(points) points from the last five matches. The manager's office is now vacant."),"club_name":name,"manager_name":managerName,"season":A021.n(season),"tick":A021.n(calendar.matchInt("tick"))])
    }
    mutating func ai021ProgressVacancies() throws {
        var vacancies=living["vacancies"]?.array ?? []
        for i in vacancies.indices {
            var v=vacancies[i].object!
            if v.matchString("status",default:"open") != "open" { continue }
            if manager.matchString("status",default:"employed") == "unemployed" && search["recovery_club_name"] == v["club_name"] { continue }
            let age=try A021.add(v.matchInt("age"),1);v["age"]=A021.n(age)
            if age>=3 {
                let index=v.matchInt("manager_index"),name=v.matchString("club_name")
                guard ai.indices.contains(index) else { throw A021.Failure.unsupportedWorldShape }
                let appointment=try appointAI(name),newName=appointment["name"]!
                var managers=ai;managers[index]=appointment;ai=managers;v["status"] = .string("filled")
                ai021News(["type":.string("appointment"),"headline":.string("NEW BOSS! \(newName.string!) gets \(name) job"),"detail":.string("The new manager has signed terms and takes charge immediately."),"club_name":.string(name),"manager_name":newName,"season":A021.n(season),"tick":A021.n(calendar.matchInt("tick"))])
            }
            vacancies[i] = .object(v)
        }
        living["vacancies"] = .array(vacancies.filter{$0.object!.matchString("status",default:"open") == "open"})
    }
    private func ai021HiringScore() throws -> Int {
        let s=manager["reputation_scores"]!.object!
        return try A021.add(A021.add(A021.mul(s.matchInt("results"),6),A021.mul(s.matchInt("transfers"),2)),A021.add(s.matchInt("development"),s.matchInt("infrastructure")))/10
    }
    private func ai021RecentlyManaged(_ name: String) throws -> Bool {
        let minimum=try A021.sub(season,2)
        return (manager["employment_history"]?.array ?? []).contains { row in row["club_name"] == .string(name) && Int((row["to_season"] == nil || row["to_season"] == .null ? row["from_season"] : row["to_season"])?.integer ?? 0)>=minimum }
    }
    private mutating func ai021Approach() throws {
        var approaches=search["approaches"]?.array ?? []
        let tick=calendar.matchInt("tick"),last=search.matchInt("last_approach_tick",default:-8),score=try ai021HiringScore(),unemployed=manager.matchString("status",default:"employed") == "unemployed"
        if !unemployed && search["not_considering_moves_season"] == A021.n(season) { return }
        let approached=Set(approaches.filter{$0.object!.matchInt("season") == season}.compactMap{$0["club_name"]?.string})
        if approaches.contains(where:{$0["status"] == .string("pending")}) || !unemployed && score<10 { return }
        if unemployed { ensureRecoveryVacancy() }
        let openNames=Set((living["vacancies"]?.array ?? []).filter{$0.object!.matchString("status",default:"open") == "open"}.compactMap{$0["club_name"]?.string})
        let elapsed = try A021.sub(tick,last)
        if !unemployed && (ai021Table(human).matchInt("played")<8 || elapsed<8) { return }
        var eligible: [LocalJSONValue]=[]
        for club in clubs {
            let c=club.object!,name=c.matchString("name")
            let recent = try ai021RecentlyManaged(name)
            if c.matchInt("club_key") == human || !playable(name) || !unemployed && Self.score(c.matchString("reputation"))>score || !worthConsidering(name) || recent || approached.contains(name) || !openNames.isEmpty && !openNames.contains(name) { continue }
            eligible.append(club)
        }
        eligible.sort { l,r in let a=l.object!,b=r.object!;if a.matchInt("strength") != b.matchInt("strength") { return a.matchInt("strength")>b.matchInt("strength") };return a.matchString("name").utf8.lexicographicallyPrecedes(b.matchString("name").utf8) }
        guard let club=eligible.first else { return }
        let name=club["name"]!.string!,reputation=manager["reputation"]?["results"]?.string ?? ""
        let id="approach-"+Self.hash("\(baseSeed)|\(season)|\(name)|\(approaches.count)",count:20)
        approaches.append(.object(["approach_id":.string(id),"club_name":.string(name),"division":club["division"]!,"objective":.string("\(name) have noticed your \(reputation.lowercased()) reputation and want you to lead the next stage of their project."),"club_reputation":club["reputation"]!,"status":.string("pending"),"season":A021.n(season)]))
        search["approaches"] = .array(Array(approaches.suffix(10)));search["last_approach_tick"] = A021.n(tick)
    }
}
