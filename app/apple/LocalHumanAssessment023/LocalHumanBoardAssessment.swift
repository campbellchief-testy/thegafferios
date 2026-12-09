import Foundation

/// Complete human after-match assessment; input remains unchanged on success or failure.
public enum LocalHumanBoardAssessment {
    public enum Failure:Error,Equatable {case malformedWorld,unsupportedShape,arithmeticOverflow}
    public struct Review:Equatable {
        public enum Stage:String {case scheduled,backed,deferred,cleared}
        public let stage:Stage
        public let season:Int
        public let week:Int
        public let detail:String
    }
    public struct Result:Equatable {public let world:LocalWorldState;public let review:Review?}
    fileprivate static func n(_ x:Int)->LocalJSONValue{.integer(Int64(x))}
    fileprivate static func add(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    fileprivate static func sub(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.subtractingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    fileprivate static func mul(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.multipliedReportingOverflow(by:b);guard !o else{throw Failure.arithmeticOverflow};return v}
    private static func validate(_ input:LocalWorldState)throws {
        let w=input.state
        guard w["base_seed"]?.integer != nil,let clubs=w["clubs"]?.array,!clubs.isEmpty,let h=w["human_club_key"]?.integer,h>=0,h<clubs.count,let cal=w["calendar"]?.object,cal["season"]?.integer != nil,cal["week"]?.integer != nil,let players=w["players"]?.array,let ds=w["divisions"]?.array,let fs=w["fixtures"]?.array else{throw Failure.malformedWorld}
        // Explicit conservative native bounds for counters also consumed by unchecked reused helpers.
        func bounds(_ v:LocalJSONValue,_ path:[String])throws {switch v {case .integer(let x):if path != ["base_seed"] && (x>Int64(Int.max/4096) || x<Int64(Int.min/4096)){throw Failure.arithmeticOverflow};case .array(let a):for(i,v)in a.enumerated(){try bounds(v,path+[String(i)])};case .object(let o):for(k,v)in o{try bounds(v,path+[k])};default:break}}
        try bounds(w,[])
        for c in clubs {guard c.object != nil,c["name"]?.string != nil,c["club_key"]?.integer != nil,c["stadium_capacity"]?.integer != nil else{throw Failure.malformedWorld}}
        for p in players {guard p.object != nil,p["player_key"]?.integer != nil,p["club_key"]?.integer != nil else{throw Failure.malformedWorld};if let c=p["contract"],c != .null && c != .array([]) && c.object == nil{throw Failure.unsupportedShape}}
        var requiredTables:Set<Int>=[Int(h)]
        for d in ds {guard let keys=d["clubs"]?.array,d["name"]?.string != nil else{throw Failure.malformedWorld};for k in keys{guard let i=k.integer,i>=0,i<clubs.count else{throw Failure.unsupportedShape};requiredTables.insert(Int(i))}}
        if let t=w["tables"],t != .null {guard LocalLivingCareer.admitsIndexedTables(t,requiredClubKeys:requiredTables) else{throw Failure.unsupportedShape}}
        for f in fs {guard f.object != nil,let home=f["home_club_key"]?.integer,let away=f["away_club_key"]?.integer,home>=0,away>=0,home<clubs.count,away<clubs.count,let goals=f["home_goals"],goals == .null || goals.integer != nil else{throw Failure.unsupportedShape};if goals != .null && f["away_goals"]?.integer == nil{throw Failure.unsupportedShape}}
        if let v=w["living"],v != .null && v != .array([]) {
            guard let l=v.object else{throw Failure.unsupportedShape}
            for section in ["manager","board","job_search","youth","stadium","narrative"]{if let x=l[section],x != .null && x != .array([]) && x.object == nil{throw Failure.unsupportedShape}}
            for section in ["ai_managers","unemployed_managers","vacancies","manager_news","world_history"]{if let x=l[section],x != .null{guard let rows=x.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}
            for(section,fields)in [("manager",["reputation_scores","reputation","reputation_markers"]),("board",["performance_review"])] {for field in fields{if let x=l[section]?[field],x != .null && x.object == nil{throw Failure.unsupportedShape}}}
            for field in ["chairman_profile","assessment"]{if let x=l["board"]?[field],x != .null && x != .array([]) && x.object == nil{throw Failure.unsupportedShape}}
            for(section,fields)in [("manager",["employment_history","history","transfer_history"]),("board",["expectations"]),("job_search",["approaches"]),("youth",["trialists"])] {for field in fields{if let x=l[section]?[field],x != .null{guard let rows=x.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}}
            if let seq=l["manager_sequence"]?.integer,seq<0{throw Failure.unsupportedShape}
            for field in ["confidence","appointment_matches_played","appointment_grace_matches","season_grace_through_match"] {if let x=l["board"]?[field],x != .null && x.integer == nil{throw Failure.unsupportedShape}}
            for key in ["ai_managers","unemployed_managers"]{for row in l[key]?.array ?? [] {if let name=row["name"],name.string == nil{throw Failure.unsupportedShape};if (row["name_version"]?.integer ?? 1)>=3 && row["name"]?.string == nil{throw Failure.unsupportedShape}}}
        }
        if let e=w["economy"],e != .null {guard e.object != nil else{throw Failure.unsupportedShape};for key in ["ledger","transfer_history"]{if let rows=e[key],rows != .null{guard let a=rows.array,a.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}}
    }
    public static func assessAfterMatch(world:LocalWorldState,catalogue:LocalCountryCatalogue,matchWeek:Int?=nil)throws->Result {
        try validate(world)
        if let week=matchWeek,week>Int.max/4096 || week<Int.min/4096{throw Failure.arithmeticOverflow}
        var career=LocalLivingCareer(world:world,catalogue:catalogue);try career.ensure()
        let review=try career.h023Assess(matchWeek:matchWeek)
        return Result(world:try career.snapshot(),review:review)
    }
}

extension LocalLivingCareer {
    fileprivate typealias H023=LocalHumanBoardAssessment
    private func h023RecentPoints()->Int {
        let division=humanClub.matchString("division")
        return (world["fixtures"]?.array ?? []).filter{f in f["home_goals"] != .null && f["competition"] == .string(division) && (f["home_club_key"] == H023.n(human) || f["away_club_key"] == H023.n(human))}.suffix(5).reduce(0){sum,f in let home=f["home_club_key"] == H023.n(human),gf=(home ? f["home_goals"]:f["away_goals"])?.integer ?? 0,ga=(home ? f["away_goals"]:f["home_goals"])?.integer ?? 0;return sum+(gf>ga ? 3:gf==ga ? 1:0)}
    }
    private func h023Match()throws->[String:LocalJSONValue] {
        var a:[String:LocalJSONValue] = ["change":.integer(0),"reason":.null,"european":.bool(false),"deep_rival":.bool(false),"severe_upset":.bool(false),"won":.bool(false)]
        guard let index=world["active_fixture_index"]?.integer,let fs=world["fixtures"]?.array,index>=0,index<fs.count,let f=fs[Int(index)].object,f["home_goals"] != .null,(f["home_club_key"] == H023.n(human) || f["away_club_key"] == H023.n(human)) else{return a}
        let home=f["home_club_key"] == H023.n(human),opponent=Int((home ? f["away_club_key"]:f["home_club_key"])!.integer!),gf=Int((home ? f["home_goals"]:f["away_goals"])!.integer!),ga=Int((home ? f["away_goals"]:f["home_goals"])!.integer!)
        let margin=try H023.sub(ga,gf),difference=try H023.sub(humanClub.matchInt("strength"),clubs[opponent].object!.matchInt("strength")),expected=difference>=12,underdog=difference<=(-12)
        let competition=f.matchString("competition"),european=["European Cup","Cup Winners' Cup","UEFA Cup"].contains(competition)
        let name=humanClub.matchString("name"),other=clubs[opponent]["name"]!.string!,rival=[["Liverpool","Manchester Utd"],["Manchester Utd","Arsenal"],["Arsenal","Chelsea"],["Rangers","Celtic"]].contains{$0.contains(name) && $0.contains(other)}
        var change=0,reasons:[String]=[]
        if european {
            if gf>ga {change=underdog ? 5:2;reasons.append(underdog ? "European upset victory":"European victory")}
            else if gf==ga {change=expected ? -2:underdog ? 2:0;reasons.append("European draw")}
            else {change=expected ? -6:-3;reasons.append(expected ? "European defeat below expectations":"European defeat")}
            if f["leg"] == .integer(2),let winner=f["winner_club_key"]?.integer,winner != human {change=try H023.sub(change,expected ? 4:1);reasons.append("Eliminated from Europe")}
        }
        if rival {change=try H023.add(change,gf>ga ? 5:gf<ga ? -6:0);reasons.append(gf>ga ? "Deep-rival victory":gf<ga ? "Deep-rival defeat":"Deep-rival draw")}
        let severe=margin>=4 && expected
        if severe {change=try H023.sub(change,margin>=5 ? 9:7);reasons.append("Humiliating defeat against weaker opposition")}
        a["change"]=H023.n(change);a["reason"]=reasons.isEmpty ? .null:.string(reasons.joined(separator:"; "));a["european"] = .bool(european);a["deep_rival"] = .bool(rival);a["severe_upset"] = .bool(severe);a["won"] = .bool(gf>ga || gf==ga && f["winner_club_key"] == H023.n(human));return a
    }
    fileprivate mutating func h023Assess(matchWeek:Int?)throws->H023.Review? {
        guard manager.matchString("status",default:"employed") == "employed",!board.matchBool("dismissed") else{return nil}
        board["appointment_matches_played"]=H023.n(min(65535,try H023.add(board.matchInt("appointment_matches_played"),1)))
        let rank=table(human).matchInt("rank",default:1),expected=boardTargetRank(),recent=h023RecentPoints(),position=max(-6,min(6,try H023.sub(expected,rank))),form=recent>=10 ? 3:recent>=7 ? 1:recent<=1 ? -4:recent<=4 ? -2:0,match=try h023Match()
        var change=try H023.add(H023.add(position,form),match.matchInt("change"))
        let patience=max(0,min(100,board["chairman_profile"]?.object?.matchInt("patience",default:55) ?? 55)),earned=board.matchInt("appointment_matches_played")<=board.matchInt("season_grace_through_match")
        if change<0 {let scaled=ceil(Double(-change)*Double(140-patience)/85*(earned ? 0.8:1));guard scaled.isFinite,scaled<Double(Int.max) else{throw H023.Failure.arithmeticOverflow};change = -max(1,Int(scaled))}
        else if change>0 {let scaled=ceil(Double(change)*Double(70+patience)/125);guard scaled.isFinite,scaled<Double(Int.max) else{throw H023.Failure.arithmeticOverflow};change=max(1,Int(scaled))}
        let confidence=max(0,min(100,try H023.add(board.matchInt("confidence"),change))),week=matchWeek ?? calendar.matchInt("week")
        board["confidence"]=H023.n(confidence);board["league_position"]=H023.n(rank);board["expected_league_position"]=H023.n(expected);board["last_assessment"]=H023.n(change);board["last_match_assessment"] = .object(match)
        board["assessment"] = .object(["season":H023.n(season),"week":H023.n(week),"objective":board["objective"] ?? .string(""),"league_position":H023.n(rank),"recent_points":H023.n(recent),"confidence_change":H023.n(change),"match_reason":match["reason"]!,"decision":.string("Monitoring performance"),"explanation":.string("The board considers progress against the league objective, points from up to five recent league matches and the latest result.")])
        living["narrative"]=try LocalMatchNarrative.recordMatch(world:snapshot(),clubKey:human,narrative:living["narrative"] ?? .array([]),boardConfidence:confidence,boardChange:change)
        board["expectations"]=living["narrative"]?["expectations"] ?? .array([])
        if earned || board.matchInt("appointment_matches_played")<board.matchInt("appointment_grace_matches",default:Self.grace(patience)) {
            h023Assessment(decision:"Monitoring performance",explanation:"The board considers the league objective, the wider record and recent form.");board["warning"] = .null;return nil
        }
        return try h023Review(week:week,patience:patience,won:match.matchBool("won"))
    }
    private mutating func h023Assessment(decision:String,explanation:String) {var a=board["assessment"]!.object!;a["decision"] = .string(decision);a["explanation"] = .string(explanation);board["assessment"] = .object(a)}
    private mutating func h023Review(week:Int,patience:Int,won:Bool)throws->H023.Review? {
        let confidence=board.matchInt("confidence"),dismissal=20-patience/10,warning=36-patience/10,now=try H023.add(H023.mul(H023.sub(season,1),52),week)
        var review=board["performance_review"]?.object
        func date(_ due:Int)throws->(Int,Int){let n=try H023.sub(due,1);return(try H023.add(n/52,1),try H023.add(n%52,1))}
        if let r=review {let(s,w)=try date(r.matchInt("due"));var a=board["assessment"]!.object!;a["review_season"]=H023.n(s);a["review_week"]=H023.n(w);board["assessment"] = .object(a)}
        var stage:H023.Review.Stage = .scheduled
        let backingBoundary=try review.map {try H023.sub($0.matchInt("due"),1)}
        if review == nil {
            if confidence>warning {board["warning"] = .null;return nil}
            review=["due":H023.n(try H023.add(now,2)),"backed":.bool(false)]
        } else if !review!.matchBool("backed") && now >= backingBoundary! {
            stage = .backed;review=["due":H023.n(max(review!.matchInt("due"),try H023.add(now,1))),"backed":.bool(true)]
        } else if now>=review!.matchInt("due") {
            if confidence>dismissal {
                board.removeValue(forKey:"performance_review");board["warning"] = .null
                h023Assessment(decision:"Manager retained",explanation:"Board support recovered enough at the announced review for the manager to remain in charge.")
                return H023.Review(stage:.cleared,season:season,week:week,detail:"The board reviewed the manager’s position and agreed that the manager will stay.")
            }
            if !won {
                h023Assessment(decision:"Manager dismissed",explanation:"Support remained too low at the announced review. The decision reflects the wider league record and recent form, not only the latest result.")
                try h023Dismiss();var last=manager["last_dismissal"]!.object!;last["week"]=H023.n(week);manager["last_dismissal"] = .object(last);return nil
            }
            stage = .deferred;review!["due"]=H023.n(try H023.add(now,1))
        } else if review!.matchBool("backed") {stage = .backed}
        board["performance_review"] = .object(review!)
        let(s,w)=try date(review!.matchInt("due")),label="Week \(w)"+(s == season ? "":" of Season \(s)"),announcement="The manager’s future will be reviewed after \(label).",detail=stage == .backed ? "The chairman has given the manager a full vote of confidence. \(announcement)":announcement
        var a=board["assessment"]!.object!;a["decision"] = .string(stage == .backed ? "Review confirmed":"Performance review scheduled");a["review_season"]=H023.n(s);a["review_week"]=H023.n(w)
        if stage == .deferred {a["explanation"] = .string("The board considers the league objective, the wider record and recent form.")};board["assessment"] = .object(a);board["warning"] = .string(detail)
        return H023.Review(stage:stage,season:s,week:w,detail:detail)
    }
    private mutating func h023Dismiss()throws {
        let name=humanClub.matchString("name"),warning="The board has terminated your contract after reviewing league performance."
        players=players.map{v in var p=v.object!;if p.matchInt("club_key") == human{p.removeValue(forKey:"squad_status")};return .object(p)}
        var jobs=manager["employment_history"]?.array ?? []
        if let i=jobs.lastIndex(where:{$0["club_name"] == .string(name) && $0["to_season"] == .null}) {var job=jobs[i].object!;job["to_season"]=H023.n(season);job["departure"] = .string("sacked");jobs[i] = .object(job);manager["employment_history"] = .array(jobs)}
        board["dismissed"] = .bool(true);board.removeValue(forKey:"performance_review");board.removeValue(forKey:"season_grace_through_match");board["warning"] = .string(warning);board["dismissal_reason"] = .string(warning)
        manager["status"] = .string("unemployed");manager["club_name"] = .null
        manager["last_dismissal"] = .object(["club_name":.string(name),"reason":.string(warning),"season":H023.n(season),"week":H023.n(calendar.matchInt("week")),"assessment":board["assessment"]!])
        var history=living["world_history"]?.array ?? [];history.append(.object(["season":H023.n(season),"event":.string("Dismissed after board performance review"),"club_name":.string(name)]));living["world_history"] = .array(Array(history.suffix(200)))
        try h023RestoreFinances(name)
        let replacement=try appointAI(name),replacementName=replacement["name"]!.string!;var managers=ai;managers.append(replacement);ai=managers
        let index=try H023.add(H023.add(season,calendar.matchInt("tick")),human)%4
        guard index>=0 else{throw H023.Failure.unsupportedShape}
        let headlines=["SACKED! \(name) wield the axe","GAFFER GONE in \(name) bombshell","THE END: \(name) dismiss their manager","BOARDROOM SHOCK as \(name) sack the gaffer"]
        let details=["The board called time after its latest review. \(replacementName) has already been installed as the new manager.","A dramatic boardroom decision ends the manager's reign, with \(replacementName) appointed immediately.","The club moved without delay after confirming the dismissal and handed control to \(replacementName).","There was no reprieve after the final assessment. \(replacementName) now takes charge of the first team."]
        let quotes=["The board believes a change is necessary to restore stability and meet the standards expected of this club.","This was a difficult decision, but results and confidence left us convinced that a new direction was required.","We thank the manager for their work, but the club must now move forward under new leadership.","Our responsibility is to protect the future of the club, and we could not allow the present run to continue."]
        let fans=["The supporters wanted something to believe in. Now the new manager has to give us that quickly.","It is a sad ending, but the terraces had lost faith that results were going to turn around.","Nobody enjoys seeing a manager lose their job, though too many afternoons had ended in frustration.","The fans will remember the good days, but football moves quickly and the club needs a response."]
        let event:LocalJSONValue = .object(["type":.string("dismissal"),"headline":.string(headlines[index]),"detail":.string(details[index]),"board_quote":.string(quotes[index]),"fan_quote":.string(fans[index]),"club_name":.string(name),"manager_name":.string("The Gaffer"),"replacement_manager":.string(replacementName),"dismissal_reason":.string(warning),"player_manager":.bool(true),"season":H023.n(season),"tick":H023.n(calendar.matchInt("tick"))])
        var news=living["manager_news"]?.array ?? [];news.append(event);living["manager_news"] = .array(Array(news.suffix(20)))
        history=living["world_history"]?.array ?? [];history.append(.object(["season":H023.n(season),"event":event["headline"]!,"club_name":.string(name)]));living["world_history"] = .array(Array(history.suffix(200)))
        ensureRecoveryVacancy()
    }
    private mutating func h023RestoreFinances(_ name:String)throws {
        var economy=world["economy"]?.object ?? [:],payroll=0
        for p in players where p["club_key"] == H023.n(human){payroll=try H023.add(payroll,p["contract"]?.object?.matchInt("weekly_wage_minor_units") ?? 0)}
        let wage=max(500000,try H023.mul(payroll,11)/10),budget=max(20000000,economy.matchInt("transfer_budget_minor_units")),old=economy.matchInt("cash_minor_units"),cash=max(old,try H023.add(budget,max(10000000,H023.mul(payroll,13)/2)))
        economy["cash_minor_units"]=H023.n(cash);economy["transfer_budget_minor_units"]=H023.n(budget);economy["base_wage_budget_minor_units"]=H023.n(wage);economy["wage_budget_minor_units"]=H023.n(wage)
        let valid=Set(["World","Continental","National","Regional","Local","Obscure","Minnow"]),rep=humanClub.matchString("reputation")
        economy["overdraft_limit_minor_units"]=H023.n(try LocalWorldClubRules.overdraft(baseSeed,human,valid.contains(rep) ? rep:"Minnow"));economy["embargo"] = .bool(false)
        economy["overdraft_review"] = .object(["active":.bool(false),"listed_player_count":.integer(0),"warning":.null]);economy["pending_bids"] = .array([]);economy["free_agent_negotiations"] = .array([])
        economy["budget_review"] = .object(["season":H023.n(season),"weekly_payroll_minor_units":H023.n(payroll),"wage_overage_minor_units":.integer(0),"over_budget_weeks":.integer(0),"board_confidence_change":.integer(0),"status":.string("within-budget"),"warning":.null])
        var ledger=economy["ledger"]?.array ?? [];ledger.append(.object(["tick":H023.n(economy.matchInt("market_tick")),"category":.string("board-recapitalisation"),"amount_minor_units":H023.n(try H023.sub(cash,old)),"balance_minor_units":H023.n(cash),"description":.string("\(name) board financial reset after managerial change")]));economy["ledger"] = .array(Array(ledger.suffix(100)));world["economy"] = .object(economy)
    }
}
