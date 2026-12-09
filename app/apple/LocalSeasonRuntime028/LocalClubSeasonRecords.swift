import Foundation

/// Annual records and one-tier reputation movement; no implicit league honour in recordSeason.
public enum LocalClubSeasonRecords {
    public enum Failure:Error,Equatable{case malformedWorld,unsupportedShape,arithmeticOverflow}
    private typealias S=LocalSeasonSupport028
    private typealias V=LocalJSONValue
    public static func recordLeagueWinner(world input:LocalWorldState,division:String,clubKey:Int)throws->LocalWorldState {
        var w=input.state.object!;try S.bounds(.object(w));try ensure(&w)
        let season=try S.int(w["calendar"]?["season"]),honour="\(season):\(division)"
        var records=w["club_records"]!,row=try S.fields(S.at(records,clubKey)),honours=try S.list(row["honours"])
        if honours.contains(.string(honour)){return try S.world(w)}
        row["league_wins"]=S.n(try S.add(S.int(row["league_wins"]),1));honours.append(.string(honour));row["honours"] = .array(honours);try S.put(&records,clubKey,.object(row));w["club_records"]=records;return try S.world(w)
    }
    public static func recordSeason(world input:LocalWorldState)throws->LocalWorldState {
        var w=input.state.object!;try S.bounds(.object(w));try ensure(&w)
        let season=try S.int(w["calendar"]?["season"]),divisions=try S.list(w["divisions"])
        for d in divisions {
            let keys=try S.keys(d["clubs"]),ordered=try S.ordered(keys,tables:w["tables"])
            for(index,key)in ordered.enumerated(){
                var records=w["club_records"]!,record=try S.fields(S.at(records,key)),history=try S.list(record["season_history"])
                var already=false
                for entry in history{guard entry.object != nil || entry.array != nil else{throw Failure.unsupportedShape};if try S.int(entry["season"],default:0)==season{already=true;break}}
                if already{continue}
                guard let division=d["name"]?.string else{throw Failure.unsupportedShape}
                let row:V = .object(["season":S.n(season),"division":.string(division),"position":S.n(try S.add(index,1)),"points":S.n(try S.int(S.at(w["tables"],key)?["points"])),"fa_cup":try cup(w,"FA Cup",key),"league_cup":try cup(w,"League Cup",key)])
                history.append(row)
                var clubs=try S.list(w["clubs"]);guard clubs.indices.contains(key),var club=clubs[key].object,let current=club["reputation"]?.string else{throw Failure.malformedWorld}
                // Source slices the raw history first, then filters the final three entries.
                let recent=Array(history.suffix(3)).filter{$0.object != nil || $0.array != nil},updated=try reputation(w,key,current,ordered.count,recent)
                if updated != current{club["reputation"] = .string(updated);clubs[key] = .object(club);w["clubs"] = .array(clubs);var last=history[history.count-1].object!;last["reputation_change"] = .object(["from":.string(current),"to":.string(updated)]);history[history.count-1] = .object(last)}
                record["season_history"] = .array(Array(history.suffix(100)));try S.put(&records,key,.object(record));w["club_records"]=records
            }
        }
        return try S.world(w)
    }
    private static func ensure(_ w:inout [String:V])throws {
        var records=w["club_records"] ?? .array([]);if records == .null{records = .array([])}
        let names=["league_wins","fa_cup_wins","league_cup_wins","longest_winning_run","longest_unbeaten_run","longest_winless_run","longest_losing_run","most_goals_scored","most_goals_conceded","current_winning_run","current_unbeaten_run","current_winless_run","current_losing_run"]
        for c in try S.list(w["clubs"]){let key=try S.int(c["club_key"]);var row:[String:V]
            if let existing=S.at(records,key),existing != .null{row=try S.fields(existing)}else{row=Dictionary(uniqueKeysWithValues:names.map{($0,S.n(0))});row["honours"] = .array([]);row["season_history"] = .array([])}
            if row["season_history"] == nil || row["season_history"] == .null{row["season_history"] = .array([])};try S.put(&records,key,.object(row))
        };w["club_records"]=records
    }
    private static func cup(_ w:[String:V],_ name:String,_ key:Int)throws->V {
        if w["cups"]?[name]?["winner"] == S.n(key){return .object(["result":.string("winner"),"round":.null])}
        var round:Int?
        for f in try S.list(w["fixtures"]){guard f.object != nil else{throw Failure.unsupportedShape};if f["competition"] != .string(name){continue};let h=try S.int(f["home_club_key"]),a=try S.int(f["away_club_key"]);if h==key || a==key{round=max(round ?? 0,try S.int(f["round"]))}}
        return .object(["result":.string(round == nil ? "did-not-enter":"eliminated"),"round":round.map(S.n) ?? .null])
    }
    private static func tier(_ division:String)->Int {["Euro Super League":5,"Premier League":4,"Championship":3,"League One":2,"League Two":1][division] ?? 0}
    private static func reputation(_ w:[String:V],_ key:Int,_ current:String,_ size:Int,_ recent:[V])throws->String {
        let tiers=["Minnow","Obscure","Local","Regional","National","Continental","World"]
        guard let currentTier=tiers.firstIndex(of:current),let latest=recent.last else{return current}
        let division=latest["division"]?.string ?? "",baseline=tier(division),season=try S.int(latest["season"],default:0),minimum=try S.sub(season,2)
        var podiums=0;for row in recent{if row["division"] == .string(division),try S.int(row["season"],default:0)>=minimum,try S.int(row["position"],default:0)<=3{podiums+=1}}
        let won=latest["fa_cup"]?["result"] == .string("winner") || latest["league_cup"]?["result"] == .string("winner")
        let cupTier:Int
        if w["european_competitions"]?["European Cup"]?["winner"] == S.n(key){cupTier=6}
        else if w["european_competitions"]?["Cup Winners' Cup"]?["winner"] == S.n(key) || w["european_competitions"]?["UEFA Cup"]?["winner"] == S.n(key){cupTier=5}else{cupTier=won ? 4:0}
        let position=try S.int(latest["position"],default:0),earned=max(cupTier,position==1 ? try S.add(baseline,1):podiums>=2 ? baseline:0)
        if earned>currentTier{return currentTier+1<tiers.count ? tiers[currentTier+1]:current}
        if earned>0 || recent.count<2{return current}
        let previous=recent[recent.count-2]
        if try S.int(previous["season"],default:0) != S.sub(season,1){return current}
        if previous["fa_cup"]?["result"] == .string("winner") || previous["league_cup"]?["result"] == .string("winner"){return current}
        let previousPosition=try S.int(previous["position"],default:0),quarter=try S.mul(size,3)/4
        let poor=previous["division"] == .string(division) && currentTier>baseline && position>quarter && previousPosition>quarter
        let standing=currentTier>baseline+1 && currentTier>tier(previous["division"]?.string ?? "")+1 && position>3 && previousPosition>3
        return poor || standing ? (currentTier>0 ? tiers[currentTier-1]:current):current
    }
}

/// Private batch support: indexed writes/ranking reuse accepted record primitives without side effects.
internal enum LocalSeasonSupport028 {
    typealias V=LocalJSONValue
    typealias Failure=LocalClubSeasonRecords.Failure
    static func n(_ x:Int)->V{.integer(Int64(x))}
    static func fields(_ v:V?)throws->[String:V]{try LocalCompetitiveRecordSupport.fields(v)}
    static func list(_ v:V?)throws->[V]{guard let a=v?.array else{throw Failure.unsupportedShape};return a}
    static func int(_ v:V?,default fallback:Int?=nil)throws->Int{guard let v=v,v != .null else{if let f=fallback{return f};throw Failure.malformedWorld};guard let i=v.integer,let x=Int(exactly:i) else{throw Failure.unsupportedShape};return x}
    static func keys(_ v:V?)throws->[Int]{try list(v).map{try int($0)}}
    static func at(_ v:V?,_ k:Int)->V?{LocalCompetitiveRecordSupport.at(v,k)}
    static func put(_ v:inout V,_ k:Int,_ row:V)throws{try LocalCompetitiveRecordSupport.put(&v,k,row)}
    static func world(_ w:[String:V])throws->LocalWorldState{try LocalWorldState(state:.object(w))}
    static func add(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func sub(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.subtractingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func mul(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.multipliedReportingOverflow(by:b);guard !o else{throw Failure.arithmeticOverflow};return v}
    static func truth(_ v:V?)->Bool{guard let v=v else{return false};switch v{case .null:return false;case .bool(let b):return b;case .integer(let i):return i != 0;case .number(let d):return d != 0;case .string(let s):return !s.isEmpty && s != "0";case .array(let a):return !a.isEmpty;case .object(let o):return !o.isEmpty}}
    static func bounds(_ value:V,_ path:[String]=[])throws{switch value{case .integer(let i):if path != ["base_seed"] && (i>Int64(Int.max/4096) || i<Int64(Int.min/4096)){throw Failure.arithmeticOverflow};case .array(let a):for(i,v)in a.enumerated(){try bounds(v,path+[String(i)])};case .object(let o):for(k,v)in o{try bounds(v,path+[k])};default:break}}
    static func ordered(_ members:[Int],tables:V?)throws->[Int]{
        var metrics:[Int:[Int]]=[:]
        for k in members{let t=try fields(at(tables,k));metrics[k]=[try int(t["points"]),try sub(int(t["goals_for"]),int(t["goals_against"])),try int(t["goals_for"])]}
        return members.sorted{a,b in let l=metrics[a]!,r=metrics[b]!;for i in 0..<3{if l[i] != r[i]{return l[i]>r[i]}};return a<b}
    }
}
