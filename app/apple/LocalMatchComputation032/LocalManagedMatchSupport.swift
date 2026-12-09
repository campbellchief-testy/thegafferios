import Foundation
import CryptoKit

internal enum M032 {
    typealias V=LocalJSONValue
    typealias Failure=LocalManagedMatchComputation.Failure
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func int(_ v:V?,default fallback:Int?=nil)throws->Int{guard let v=v,v != .null else{if let f=fallback{return f};throw Failure.malformedWorld};guard let i=v.integer,let x=Int(exactly:i) else{throw Failure.unsupportedShape};return x}
    static func fields(_ v:V?)throws->[String:V]{if v==nil || v == .null || v == .array([]){return [:]};guard let o=v?.object else{throw Failure.unsupportedShape};return o}
    static func list(_ v:V?)throws->[V]{guard let a=v?.array else{throw Failure.unsupportedShape};return a}
    static func change(_ world:inout LocalWorldState,_ body:(inout [String:V])throws->Void)throws{var w=world.state.object!;try body(&w);world=try LocalWorldState(state:.object(w))}
    static func add(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func sub(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.subtractingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func indexed(_ value:V?,_ key:Int)->V?{LocalEconomyState.indexed(value,key)}
    static func put(_ value:inout V,_ key:Int,_ row:V)throws{try LocalCompetitiveRecordSupport.put(&value,key,row)}
    static func club(_ world:LocalWorldState,_ key:Int)throws->V{let a=try list(world.state["clubs"]);guard a.indices.contains(key),a[key].object != nil else{throw Failure.malformedWorld};return a[key]}
    static func validate(_ world:LocalWorldState)throws {
        let w=world.state;try LocalSeasonSupport028.bounds(w)
        guard let clubs=w["clubs"]?.array,let human=w["human_club_key"]?.integer,human>=0,human<clubs.count,let players=w["players"]?.array,let fixtures=w["fixtures"]?.array,w["base_seed"]?.integer != nil,w["calendar"]?.object != nil,w["calendar"]?["season"]?.integer != nil,w["calendar"]?["tick"]?.integer != nil,w["divisions"]?.array != nil else{throw Failure.malformedWorld}
        for c in clubs{guard c.object != nil,c["name"]?.string != nil,c["club_key"]?.integer != nil,c["stadium_capacity"]?.integer != nil else{throw Failure.unsupportedShape}}
        var required:Set<Int>=[Int(human)]
        for division in w["divisions"]!.array!{guard division["name"]?.string != nil,let members=division["clubs"]?.array else{throw Failure.unsupportedShape};for key in members{let i=try int(key);guard clubs.indices.contains(i) else{throw Failure.unsupportedShape};required.insert(i)}}
        if let tables=w["tables"],tables != .null,!LocalLivingCareer.admitsIndexedTables(tables,requiredClubKeys:required){throw Failure.unsupportedShape}
        var seen=Set<Int64>()
        for p in players{guard p.object != nil,let key=p["player_key"]?.integer,seen.insert(key).inserted,p["club_key"]?.integer != nil,p["name"]?.string != nil,p["position"]?.string != nil,p["skill"]?.string != nil else{throw Failure.unsupportedShape};for field in ["age","ability","assessment_seed","form","confidence","fitness"]{_=try int(p[field])};_=try fields(p["contract"])}
        for f in fixtures{guard f.object != nil,let goals=f["home_goals"],goals == .null || goals.integer != nil,f["date"]?.string != nil else{throw Failure.unsupportedShape};let h=try int(f["home_club_key"]),a=try int(f["away_club_key"]);guard clubs.indices.contains(h),clubs.indices.contains(a) else{throw Failure.unsupportedShape}}
        if let v=w["living"],v != .null && v != .array([]){let living=try fields(v)
            for section in ["manager","board","youth","stadium","job_search","narrative"]{_=try fields(living[section])}
            for(section,keys)in [("manager",["reputation_scores","reputation_markers","reputation"]),("board",["chairman_profile"])]{for key in keys{if let value=living[section]?[key],value != .null,value.object == nil{throw Failure.unsupportedShape}}}
            for key in ["ai_managers","unemployed_managers","manager_news","world_history","vacancies"]{if let value=living[key],value != .null{guard let rows=value.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}
            for(section,keys)in [("manager",["history","employment_history","transfer_history"]),("board",["expectations"]),("narrative",["expectations"]),("job_search",["approaches"]),("youth",["trialists"])]{for key in keys{if let value=living[section]?[key],value != .null{guard let rows=value.array,rows.allSatisfy({$0.object != nil}) else{throw Failure.unsupportedShape}}}}
        }
    }
    /// Legacy014/020/028 mutate in sorted cup order. Reject a conflicting supplied sidecar only when reached.
    static func requireDomesticOrder(_ world:LocalWorldState,_ order:[String])throws {
        let names=try cupNames(world);guard order.count==Set(order).count,Set(order)==names else{throw Failure.invalidCupOrder}
        let supported=["FA Cup","League Cup"],effective=order+supported.filter{!names.contains($0)}
        guard effective==supported else{throw Failure.unsupportedCupTraversalOrder}
    }
    static func cupNames(_ world:LocalWorldState)throws->Set<String>{Set(try fields(world.state["cups"]).keys)}
    static func validateOrders(_ world:LocalWorldState,cups:[String],plans:[String])throws {
        guard cups.count==Set(cups).count,Set(cups)==(try cupNames(world)) else{throw Failure.invalidCupOrder}
        _=try LocalPlayerDevelopmentPlanState(world:world,planOrder:plans)
    }
    static func cupOrder(after world:LocalWorldState,previous:[String])throws->[String]{
        let actual=try cupNames(world);var order=previous
        for name in ["FA Cup","League Cup"] where !order.contains(name) && actual.contains(name){order.append(name)}
        guard Set(order)==actual else{throw Failure.invalidCupOrder};return order
    }
    static func selection(_ value:V)throws->LocalMatchSelection {
        let row=try fields(value),start=try list(row["starting"]).map{try int($0)},bench=try list(row["bench"]).map{try int($0)}
        guard let formation=row["formation"]?.string else{throw Failure.unsupportedShape}
        var individual:[Int:[String:String]]=[:]
        for(k,v)in row["individual_tactics"]?.object ?? [:]{guard let key=Int(k),String(key)==k else{throw Failure.unsupportedShape};let t=try fields(v);guard t.values.allSatisfy({$0.string != nil}) else{throw Failure.unsupportedShape};individual[key]=t.mapValues{$0.string!}}
        let tactics=try fields(row["tactics"]);guard tactics.values.allSatisfy({$0.string != nil}) else{throw Failure.unsupportedShape}
        return LocalMatchSelection(starting:start,bench:bench,formation:formation,mentality:row["mentality"]?.string ?? "balanced",tactics:tactics.mapValues{$0.string!},individualTactics:individual,plannedSubstitutions:row["planned_substitutions"]?.array ?? [])
    }
    static func controlled(_ selection:LocalMatchSelection,_ flag:Bool)->LocalMatchSelection {
        LocalMatchSelection(starting:selection.starting,bench:selection.bench,formation:selection.formation,mentality:selection.mentality,tactics:selection.tactics,individualTactics:selection.individualTactics,plannedSubstitutions:selection.plannedSubstitutions,userControlled:flag,compactFrames:true)
    }
    static func seed(_ base:Int64,_ label:String,_ index:Int)->Int64{let hash=Array(SHA256.hash(data:Data("\(base):\(label):\(index)".utf8)));return Int64(hash[0]) | Int64(hash[1])<<8}
    static func keyedValues(_ pairs:[(Int,V)])->V {
        var order:[Int]=[],rows:[String:V]=[:]
        for(k,v)in pairs{if rows[String(k)]==nil{order.append(k)};rows[String(k)]=v}
        if order==Array(0..<order.count){return .array(order.map{rows[String($0)]!})};return .object(rows)
    }
    static func compactHistory(_ input:LocalWorldState)throws->LocalWorldState {
        func report(_ value:V)throws->V {
            guard var r=value.object else{return value};if try int(r["report_version"],default:1)>=2{return value}
            r.removeValue(forKey:"frames")
            if let timeline=r["timeline"]?.array{r["timeline"] = .array(try timeline.map{a in guard var o=a.object else{throw Failure.unsupportedShape};for key in ["player_positions","actor_position","ball_from","ball_to","frame_start","play_frame_start","frame_end","tactical_context"]{o.removeValue(forKey:key)};return .object(o)})}
            for key in ["goals","assists","cards","injuries","substitutions","assistant_decisions"]{r.removeValue(forKey:key)};r["report_version"]=n(2);return .object(r)
        }
        func collection(_ value:V)throws->V{if let a=value.array{return .array(try a.map(report))};if let o=value.object{var out:[String:V]=[:];for(k,v)in o{out[k]=try report(v)};return .object(out)};return value}
        var world=input
        try change(&world){w in if let v=w["match_reports"],v != .null{w["match_reports"]=try collection(v)};if var calendar=w["calendar"]?.object,let v=calendar["friendly_match_reports"],v != .null{calendar["friendly_match_reports"]=try collection(v);w["calendar"] = .object(calendar)}}
        return world
    }
    static func friendly(_ world:LocalWorldState,_ index:Int)throws->V? {
        let slot=try add(index,4);guard (0...3).contains(slot) else{return nil}
        guard let opponent=indexed(world.state["calendar"]?["friendly_opponents"],slot)?.integer else{return nil}
        let human=try int(world.state["human_club_key"]),home=slot%2==0,result=indexed(world.state["calendar"]?["friendly_results"],slot)
        let fixtures=try list(world.state["fixtures"]);guard let anchor=fixtures.first?["date"]?.string else{throw Failure.malformedWorld}
        let formatter=DateFormatter();formatter.locale=Locale(identifier:"en_US_POSIX");var calendar=Calendar(identifier:.gregorian);calendar.timeZone=TimeZone(secondsFromGMT:0)!;formatter.calendar=calendar;formatter.timeZone=calendar.timeZone;formatter.dateFormat="yyyy-MM-dd";formatter.isLenient=false
        guard let date=formatter.date(from:anchor),formatter.string(from:date)==anchor,let shifted=calendar.date(byAdding:.day,value:-(4-slot)*7,to:date) else{throw Failure.unsupportedDate}
        return .object(["competition":.string("Pre-season friendly"),"round":n(slot+1),"date":.string(formatter.string(from:shifted)),"home_club_key":home ? n(human):.integer(opponent),"away_club_key":home ? .integer(opponent):n(human),"home_goals":result?["home_goals"] ?? .null,"away_goals":result?["away_goals"] ?? .null])
    }
    static func knockoutWinner(_ fixture:V,_ result:V)throws->V {
        let home=try int(fixture["home_club_key"]),away=try int(fixture["away_club_key"]),hg=try int(result["home_goals"]),ag=try int(result["away_goals"])
        return n(hg != ag ? (hg>ag ? home:away):result["penalties"]?["winner"] == .string("home") ? home:away)
    }
    static func progression(_ world:LocalWorldState,_ index:Int,_ human:Int)throws->V {
        let rows=try list(world.state["fixtures"]);guard rows.indices.contains(index) else{throw Failure.malformedWorld};let f=rows[index],name=f["competition"]?.string ?? ""
        if let cup=world.state["cups"]?[name],cup != .null{return .string(try int(f["winner_club_key"],default:-1)==human ? "advanced":"eliminated")}
        guard let competition=world.state["european_competitions"]?[name],competition != .null else{return .null}
        if f["leg"] == n(2){return .string(try int(f["winner_club_key"],default:-1)==human ? "advanced":"eliminated")}
        if f["group_matchday"] == n(6){guard let i=competition["fixture_indexes"]?.array?.first?.integer,rows.indices.contains(Int(i)) else{return .string("eliminated")};let final=rows[Int(i)];return .string(final["home_club_key"] == n(human) || final["away_club_key"] == n(human) ? "advanced":"eliminated")};return .null
    }
    static func seasonFinance(_ finance:V,_ world:LocalWorldState)throws->V {
        var output=try fields(finance);let economy=try fields(world.state["economy"])
        var reserved=0
        for bid in try list(economy["pending_bids"]){guard bid.object != nil else{throw Failure.unsupportedShape};if ["pending","contract_pending"].contains(bid["status"]?.string ?? ""){reserved=try add(reserved,int(bid["amount_minor_units"],default:0))}}
        let cash=try int(economy["cash_minor_units"]),budget=try int(economy["transfer_budget_minor_units"]),wage=try int(economy["wage_budget_minor_units"]),tick=try int(economy["market_tick"])
        output["closing_balance"]=n(cash);output["transfer_budget_minor_units"]=n(budget);output["available_transfer_funds_minor_units"]=n(max(0,try sub(min(cash,budget),reserved)))
        output["entries"] = .array(try list(economy["ledger"]).filter{row in guard row.object != nil else{throw Failure.unsupportedShape};return try int(row["tick"],default:0)==tick})
        output["wage_budget_minor_units"]=n(wage);output["wage_variance_minor_units"]=n(try sub(wage,int(output["weekly_payroll_minor_units"])));return .object(output)
    }
    static func review(_ value:LocalHumanBoardAssessment.Review?)->V{guard let v=value else{return .null};return .object(["stage":.string(v.stage.rawValue),"season":n(v.season),"week":n(v.week),"detail":.string(v.detail)])}
}
