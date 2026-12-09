import Foundation

internal enum A030 {
    typealias V=LocalJSONValue
    typealias Failure=LocalLivingAnnualLifecycle.Failure
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func int(_ v:V?)throws->Int{guard let i=v?.integer,let x=Int(exactly:i) else{throw Failure.unsupportedShape};return x}
    static func fields(_ v:V?)throws->[String:V]{if v == nil || v == .null || v == .array([]){return [:]};guard let o=v?.object else{throw Failure.unsupportedShape};return o}
    static func add(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func sub(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.subtractingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func mul(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.multipliedReportingOverflow(by:b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func truth(_ v:V?)->Bool{guard let v=v else{return false};switch v{case .null:return false;case .bool(let b):return b;case .integer(let i):return i != 0;case .number(let d):return d != 0;case .string(let s):return !s.isEmpty && s != "0";case .array(let a):return !a.isEmpty;case .object(let o):return !o.isEmpty}}
    static func refresh(_ original:[String:V])->[String:V]{
        var p=original,fresh=original;fresh.removeValue(forKey:"attributes")
        let attributes=LocalMatchSkills.attributes(fresh),bytes=LocalWorldPlayers.attributes.map{UInt8(attributes[$0]!)}
        p["attributes"] = .string("1:"+Data(bytes).base64EncodedString())
        p["skill"] = .string(LocalWorldPlayers.skill(LocalMatchSkills.observedRating(p.matchInt("ability"),assessmentSeed:p.matchInt("assessment_seed"),skillIndex:0,form:p.matchInt("form"),confidence:p.matchInt("confidence"))));return p
    }
    static func validate(_ input:LocalWorldState)throws {
        let w=input.state
        try LocalSeasonSupport028.bounds(w)
        guard let clubs=w["clubs"]?.array,!clubs.isEmpty,let h=w["human_club_key"]?.integer,h>=0,h<clubs.count,let players=w["players"]?.array,let divisions=w["divisions"]?.array,let fixtures=w["fixtures"]?.array,w["base_seed"]?.integer != nil,let year=w["calendar"]?["season"]?.integer,year>=1,w["calendar"]?["tick"]?.integer != nil else{throw Failure.malformedWorld}
        for c in clubs{guard c.object != nil,c["name"]?.string != nil,c["club_key"]?.integer != nil,c["stadium_capacity"]?.integer != nil else{throw Failure.unsupportedShape}}
        var required:Set<Int>=[Int(h)]
        for d in divisions{guard let keys=d["clubs"]?.array,d["name"]?.string != nil else{throw Failure.unsupportedShape};for k in keys{let i=try int(k);guard clubs.indices.contains(i) else{throw Failure.unsupportedShape};required.insert(i)}}
        if let tables=w["tables"],tables != .null,!LocalLivingCareer.admitsIndexedTables(tables,requiredClubKeys:required){throw Failure.unsupportedShape}
        for p in players{
            guard p.object != nil,p["name"]?.string != nil,p["position"]?.string != nil,p["skill"]?.string != nil else{throw Failure.unsupportedShape}
            for field in ["player_key","club_key","age","ability","potential","assessment_seed","form","confidence"]{_=try int(p[field])}
            _=try fields(p["contract"])
            if let history=p["player_history"],history != .null,history.array == nil{throw Failure.unsupportedShape}
        }
        for f in fixtures{guard f.object != nil,let goals=f["home_goals"],goals == .null || goals.integer != nil else{throw Failure.unsupportedShape}}
        if let value=w["living"],value != .null && value != .array([]){
            let l=try fields(value)
            for key in ["manager","board","youth","stadium","job_search","narrative"]{_=try fields(l[key])}
            for(section,keys)in [("manager",["reputation_scores","reputation_markers","reputation"]),("board",["assessment","chairman_profile"])]{for key in keys{if let value=l[section]?[key],value != .null, value.object == nil{throw Failure.unsupportedShape}}}
            for key in ["ai_managers","unemployed_managers","vacancies","world_history","manager_news"]{if let v=l[key],v != .null{guard let rows=v.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}
            for(section,keys)in [("manager",["history","employment_history","transfer_history"]),("board",["expectations"]),("job_search",["approaches"]),("youth",["trialists"])]{for key in keys{if let v=l[section]?[key],v != .null{guard let rows=v.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}}
            if let sequence=l["manager_sequence"]?.integer,sequence<0{throw Failure.unsupportedShape}
            for key in ["ai_managers","unemployed_managers"]{for row in l[key]?.array ?? []{if let name=row["name"],name.string == nil{throw Failure.unsupportedShape};if (row["name_version"]?.integer ?? 1)>=3 && row["name"]?.string == nil{throw Failure.unsupportedShape}}}
        }
        let economy=try fields(w["economy"])
        for field in ["free_agents","ledger","transfer_history"]{if let v=economy[field],v != .null{guard let rows=v.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}
        guard let cups=w["cups"],cups.object != nil || cups == .array([]) else{throw Failure.unsupportedShape}
    }
}

extension LocalLivingCareer {
    mutating func a030Regenerate(_ source:LocalJSONValue,year:Int,key:Int)throws {
        let ability=try A030.int(source["ability"]),potential=min(255,try A030.add(ability,55)),owner=try A030.int(source["club_key"])
        guard let position=source["position"]?.string else{throw LocalLivingAnnualLifecycle.Failure.unsupportedShape}
        var random=SeededRandom.named(baseSeed:baseSeed,stream:"regenerated-player-\(year)-\(key)")
        let country:String
        if let actual=source["country"]?.string{country=actual}else{country=try countries.generate(random:&random)}
        let name=try regeneratedPlayerName(country:country,random:&random,trialists:living["youth"]?["trialists"]?.array ?? [])
        var journeyman=false
        if position != "Goalkeeper"{let roll=try random.between(0,31);journeyman=roll==0 && !players.contains{$0["development_profile"] == .string("journeyman")}}
        let assessment=try A030.add(key,year)%255
        var p:[String:LocalJSONValue] = ["player_key":A030.n(key),"club_key":A030.n(owner),"name":.string(name),"source_name":.string(name.replacingOccurrences(of:"^\\S+\\s+",with:"",options:.regularExpression)),"country":.string(country),"position":.string(position),"proficiency":.string("Natural"),"preferred_foot":.string("Right"),"age":A030.n(16),"ability":A030.n(ability),"skill":.string(LocalWorldPlayers.skill(ability)),"potential":A030.n(potential),"fitness":A030.n(230),"form":A030.n(128),"confidence":A030.n(128),"registered":.bool(true),"assessment_seed":A030.n(assessment),"contract":.object(["expires_tick":A030.n(try LocalContractClock.expiryAfterYears(snapshot(),years:3)),"weekly_wage_minor_units":A030.n(25000),"promised_role":.string("Prospect"),"renewal_cooldown_until_tick":.null,"youth_contract":.bool(true)]),"listed":.bool(false),"last_transfer_tick":.null]
        if potential>=230{p["talent_tag"] = .string("Wunder Kid");p["development_profile"] = .string("wunder-kid")}
        if journeyman {
            let variant=Int(try random.between(0,255)),first=["Gerd","Rashad","Franck"][variant%3],changed=name.replacingOccurrences(of:"^\\S+",with:first,options:.regularExpression),newName=changed.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? first+" Nomad":changed,newAbility=105+variant%25
            p["name"] = .string(newName);p["source_name"] = .string(newName.replacingOccurrences(of:"^\\S+\\s+",with:"",options:.regularExpression));p["age"]=A030.n(29+variant%5);p["ability"]=A030.n(newAbility);p["skill"] = .string(LocalWorldPlayers.skill(newAbility));p["potential"]=A030.n(newAbility);p["development_profile"] = .string("journeyman");p.removeValue(forKey:"talent_tag");var c=p["contract"]!.object!;c["promised_role"] = .string("Squad player");p["contract"] = .object(c)
        }
        p["skill_variant"]=A030.n(assessment&15)
        // compact attributes only here; source keeps the direct ability-derived skill on regeneration.
        var fresh=p;fresh.removeValue(forKey:"attributes");let attrs=LocalMatchSkills.attributes(fresh);p["attributes"] = .string("1:"+Data(LocalWorldPlayers.attributes.map{UInt8(attrs[$0]!)}).base64EncodedString())
        var updated=players;updated.append(.object(p));players=updated
    }
    mutating func a030Budgets(rank:Int,division:String,cupWins:[String])throws {
        let size=(world["divisions"]?.array ?? []).first{$0["name"] == .string(division)}?["clubs"]?.array?.count ?? 16,position=max(1,min(size,rank))
        let allocation=LocalClubFinance.transferBudget(division:division,rank:position,size:size,overall:1,total:1),percent=(rank==1 ? 15:0)+(cupWins.contains("FA Cup") ? 10:0)+(cupWins.contains("League Cup") ? 5:0),proposed=try A030.add(allocation,A030.mul(allocation,percent)/100)
        var state=LocalEconomyState(root:try snapshot().state.object!),decision=LocalClubFinance.allocate(&state,proposed:proposed)
        world=state.root;world.removeValue(forKey:"living")
        var economy=world["economy"]?.object ?? [:],payroll=0
        for p in players where p["club_key"] == A030.n(human){payroll=try A030.add(payroll,p["contract"]?.object?.matchInt("weekly_wage_minor_units") ?? 0)}
        let headroom=rank<=6 ? 115:rank>=max(17,size-3) ? 90:105,wage=max(500000,try A030.mul(payroll,headroom)/100),overage=max(0,try A030.sub(payroll,wage))
        economy["wage_budget_minor_units"]=A030.n(wage);economy["base_wage_budget_minor_units"]=A030.n(wage)
        economy["budget_review"] = .object(["season":A030.n(try A030.add(season,1)),"transfer_allocation_funded":.bool(true),"transfer_allocation_decision":decision["decision"]!,"proposed_transfer_budget_minor_units":decision["proposed_budget_minor_units"]!,"chairman_cash_input_minor_units":decision["chairman_cash_input_minor_units"]!,"weekly_payroll_minor_units":A030.n(payroll),"wage_overage_minor_units":A030.n(overage),"over_budget_weeks":.integer(0),"board_confidence_change":.integer(0),"status":.string(overage>0 ? "action-required":"within-budget"),"warning":overage>0 ? .string("The chairman expects players to be transfer listed until the wage bill is brought under control."):.null]);world["economy"] = .object(economy)
    }
    mutating func a030Stadium()throws {
        var stadium=living["stadium"]?.object ?? [:]
        guard let raw=stadium["project"] else{return}
        guard var project=raw.object else{if raw.array != nil{throw LocalLivingAnnualLifecycle.Failure.unsupportedShape};return}
        let remaining=max(0,try A030.sub(project.matchInt("home_matches_remaining"),19));project["home_matches_remaining"]=A030.n(remaining)
        if remaining==0 {
            guard let capacity=project["target_capacity"] else{throw LocalLivingAnnualLifecycle.Failure.unsupportedShape};_=try A030.int(capacity)
            stadium["capacity"]=capacity;var cs=clubs,c=cs[human].object!;c["stadium_capacity"]=capacity;cs[human] = .object(c);clubs=cs;stadium["project"] = .null
            var scores=manager["reputation_scores"]!.object!;scores["infrastructure"]=A030.n(min(120,try A030.add(scores.matchInt("infrastructure"),15)));manager["reputation_scores"] = .object(scores);let level=Self.reputation(scores.matchInt("infrastructure"));stadium["infrastructure_reputation"] = .string(level);var rep=manager["reputation"]!.object!;rep["infrastructure"] = .string(level);manager["reputation"] = .object(rep)
        }else{stadium["project"] = .object(project)};living["stadium"] = .object(stadium)
    }
    mutating func a030Moves(year:Int)throws {
        var managers=ai;guard managers.count>=2 else{return};let first=year%managers.count,second=try A030.add(year,1)%managers.count
        guard first>=0,second>=0 else{throw LocalLivingAnnualLifecycle.Failure.unsupportedShape}
        var a=managers[first].object!,b=managers[second].object!;let name=a["club_name"];a["club_name"]=b["club_name"];b["club_name"]=name;managers[first] = .object(a);managers[second] = .object(b);ai=managers
    }
}

// Parameterized source dismissal overlap;023 hardcodes review text and is intentionally not invoked.
extension LocalLivingCareer {
    mutating func a030Dismiss(warning:String,event historyEvent:String)throws {
        let name=humanClub.matchString("name")
        players=players.map{v in var p=v.object!;if p.matchInt("club_key") == human{p.removeValue(forKey:"squad_status")};return .object(p)}
        var jobs=manager["employment_history"]?.array ?? []
        if let i=jobs.lastIndex(where:{$0["club_name"] == .string(name) && $0["to_season"] == .null}) {var job=jobs[i].object!;job["to_season"]=A030.n(season);job["departure"] = .string("sacked");jobs[i] = .object(job);manager["employment_history"] = .array(jobs)}
        board["dismissed"] = .bool(true);board.removeValue(forKey:"performance_review");board.removeValue(forKey:"season_grace_through_match");board["warning"] = .string(warning);board["dismissal_reason"] = .string(warning)
        manager["status"] = .string("unemployed");manager["club_name"] = .null
        manager["last_dismissal"] = .object(["club_name":.string(name),"reason":.string(warning),"season":A030.n(season),"week":A030.n(calendar.matchInt("week"))])
        if historyEvent == "Dismissed after board performance review",let assessment=board["assessment"],assessment != .null{var last=manager["last_dismissal"]!.object!;last["assessment"]=assessment;manager["last_dismissal"] = .object(last)}
        var history=living["world_history"]?.array ?? [];history.append(.object(["season":A030.n(season),"event":.string(historyEvent),"club_name":.string(name)]));living["world_history"] = .array(Array(history.suffix(200)))
        try a030RestoreFinances(name)
        let replacement=try appointAI(name),replacementName=replacement["name"]!.string!;var managers=ai;managers.append(replacement);ai=managers
        let index=try A030.add(A030.add(season,calendar.matchInt("tick")),human)%4
        guard index>=0 else{throw A030.Failure.unsupportedShape}
        let headlines=["SACKED! \(name) wield the axe","GAFFER GONE in \(name) bombshell","THE END: \(name) dismiss their manager","BOARDROOM SHOCK as \(name) sack the gaffer"]
        let details=["The board called time after its latest review. \(replacementName) has already been installed as the new manager.","A dramatic boardroom decision ends the manager's reign, with \(replacementName) appointed immediately.","The club moved without delay after confirming the dismissal and handed control to \(replacementName).","There was no reprieve after the final assessment. \(replacementName) now takes charge of the first team."]
        let quotes=["The board believes a change is necessary to restore stability and meet the standards expected of this club.","This was a difficult decision, but results and confidence left us convinced that a new direction was required.","We thank the manager for their work, but the club must now move forward under new leadership.","Our responsibility is to protect the future of the club, and we could not allow the present run to continue."]
        let fans=["The supporters wanted something to believe in. Now the new manager has to give us that quickly.","It is a sad ending, but the terraces had lost faith that results were going to turn around.","Nobody enjoys seeing a manager lose their job, though too many afternoons had ended in frustration.","The fans will remember the good days, but football moves quickly and the club needs a response."]
        let event:LocalJSONValue = .object(["type":.string("dismissal"),"headline":.string(headlines[index]),"detail":.string(details[index]),"board_quote":.string(quotes[index]),"fan_quote":.string(fans[index]),"club_name":.string(name),"manager_name":.string("The Gaffer"),"replacement_manager":.string(replacementName),"dismissal_reason":.string(warning),"player_manager":.bool(true),"season":A030.n(season),"tick":A030.n(calendar.matchInt("tick"))])
        var news=living["manager_news"]?.array ?? [];news.append(event);living["manager_news"] = .array(Array(news.suffix(20)))
        history=living["world_history"]?.array ?? [];history.append(.object(["season":A030.n(season),"event":event["headline"]!,"club_name":.string(name)]));living["world_history"] = .array(Array(history.suffix(200)))
        ensureRecoveryVacancy()
    }
    private mutating func a030RestoreFinances(_ name:String)throws {
        var economy=world["economy"]?.object ?? [:],payroll=0
        for p in players where p["club_key"] == A030.n(human){payroll=try A030.add(payroll,p["contract"]?.object?.matchInt("weekly_wage_minor_units") ?? 0)}
        let wage=max(500000,try A030.mul(payroll,11)/10),budget=max(20000000,economy.matchInt("transfer_budget_minor_units")),old=economy.matchInt("cash_minor_units"),cash=max(old,try A030.add(budget,max(10000000,A030.mul(payroll,13)/2)))
        economy["cash_minor_units"]=A030.n(cash);economy["transfer_budget_minor_units"]=A030.n(budget);economy["base_wage_budget_minor_units"]=A030.n(wage);economy["wage_budget_minor_units"]=A030.n(wage)
        let valid=Set(["World","Continental","National","Regional","Local","Obscure","Minnow"]),rep=humanClub.matchString("reputation")
        economy["overdraft_limit_minor_units"]=A030.n(try LocalWorldClubRules.overdraft(baseSeed,human,valid.contains(rep) ? rep:"Minnow"));economy["embargo"] = .bool(false)
        economy["overdraft_review"] = .object(["active":.bool(false),"listed_player_count":.integer(0),"warning":.null]);economy["pending_bids"] = .array([]);economy["free_agent_negotiations"] = .array([])
        economy["budget_review"] = .object(["season":A030.n(season),"weekly_payroll_minor_units":A030.n(payroll),"wage_overage_minor_units":.integer(0),"over_budget_weeks":.integer(0),"board_confidence_change":.integer(0),"status":.string("within-budget"),"warning":.null])
        var ledger=economy["ledger"]?.array ?? [];ledger.append(.object(["tick":A030.n(economy.matchInt("market_tick")),"category":.string("board-recapitalisation"),"amount_minor_units":A030.n(try A030.sub(cash,old)),"balance_minor_units":A030.n(cash),"description":.string("\(name) board financial reset after managerial change")]));economy["ledger"] = .array(Array(ledger.suffix(100)));world["economy"] = .object(economy)
    }
}
