import Foundation

/// Complete division movement component; no season-stage or once-only admission policy.
public enum LocalSeasonMovement {
    public enum Failure:Error,Equatable {
        case missingDivision(String),malformedWorld,unsupportedShape,missingRankedTable(Int),arithmeticOverflow
        public var message:String {if case .missingDivision(let name)=self{return "The \(name) division is unavailable."};return "Unsupported season movement input."}
    }
    private typealias V=LocalJSONValue
    private static let order=["Euro Super League","Premier League","Championship","League One","League Two","English non-league","European non-league"]
    private static let domestic=["Premier League","Championship","League One","League Two"]
    private static func n(_ x:Int)->V{.integer(Int64(x))}
    private static func add(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    private static func sub(_ a:Int,_ b:Int)throws->Int{let(v,o)=a.subtractingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v}
    private static func integer(_ v:V?)throws->Int{guard let i=v?.integer,let x=Int(exactly:i) else{throw Failure.unsupportedShape};return x}
    private static func keys(_ v:V?)throws->[Int]{guard let v=v,v != .null else{return []};guard let a=v.array else{throw Failure.unsupportedShape};return try a.map{try integer($0)}}
    private static func members(_ division:V)throws->[Int]{guard let value=division["clubs"],value.array != nil else{throw Failure.unsupportedShape};return try keys(value)}
    private static func unique(_ values:[Int])->[Int]{var seen=Set<Int>();return values.filter{seen.insert($0).inserted}}
    private static func truth(_ v:V?)->Bool{guard let v=v else{return false};switch v{case .null:return false;case .bool(let b):return b;case .integer(let i):return i != 0;case .number(let n):return n != 0;case .string(let s):return !s.isEmpty && s != "0";case .array(let a):return !a.isEmpty;case .object(let o):return !o.isEmpty}}
    private static func divisions(_ w:[String:V])throws->[V]{guard let a=w["divisions"]?.array else{throw Failure.malformedWorld};return a}
    private static func index(_ w:[String:V],_ name:String)throws->Int {
        for(i,d)in try divisions(w).enumerated(){guard let o=d.object else{throw Failure.unsupportedShape};if o["name"] == .string(name){return i}}
        throw Failure.missingDivision(name)
    }
    private static func club(_ w:[String:V],_ key:Int)throws->[String:V]{guard let a=w["clubs"]?.array,a.indices.contains(key),let c=a[key].object else{throw Failure.malformedWorld};return c}
    private static func english(_ w:[String:V],_ key:Int)throws->Bool{try club(w,key)["country"] == .string("England")}
    private static func table(_ w:[String:V],_ key:Int)throws->V? {
        guard let t=w["tables"] else{throw Failure.malformedWorld}
        if let a=t.array{return a.indices.contains(key) ? a[key]:nil}
        if let o=t.object{for k in o.keys{guard let i=Int(k),i>=0,String(i)==k else{throw Failure.unsupportedShape}};return o[String(key)]}
        throw Failure.unsupportedShape
    }
    // Bounded comparator overlap: does not mutate ranks or read stale rank fields.
    private static func ranked(_ w:[String:V],_ members:[Int])throws->[Int]{
        var metrics:[Int:[Int]]=[:]
        for key in members {guard key>=0 else{throw Failure.unsupportedShape};guard let row=try table(w,key),row.object != nil else{throw Failure.missingRankedTable(key)};let points=try integer(row["points"]),gf=try integer(row["goals_for"]),ga=try integer(row["goals_against"]);metrics[key]=[points,try sub(gf,ga),gf]}
        return members.sorted{a,b in let l=metrics[a]!,r=metrics[b]!;for i in 0..<3{if l[i] != r[i]{return l[i]>r[i]}};return a<b}
    }
    public static func prepareSuperLeagueExchange(world input:LocalWorldState)throws->LocalWorldState {
        var w=input.state.object!;try prepare(&w);return try LocalWorldState(state:.object(w))
    }
    private static func prepare(_ w:inout [String:V])throws {
        let superIndex=try index(w,"Euro Super League"),ds=try divisions(w),superClubs=try members(ds[superIndex])
        guard let fixtures=w["fixtures"]?.array else{throw Failure.malformedWorld}
        var finalists:[Int]=[]
        for f in fixtures {guard f.object != nil else{throw Failure.unsupportedShape};if truth(f["is_final"]) && ["European Cup","Cup Winners' Cup","UEFA Cup"].contains(f["competition"]?.string ?? ""){finalists += [try integer(f["home_club_key"]),try integer(f["away_club_key"])]}}
        finalists=unique(finalists)
        let promoted=finalists.filter{!superClubs.contains($0)},ordered=try ranked(w,superClubs),relegated=promoted.isEmpty ? []:Array(ordered.suffix(promoted.count))
        var ep=0,er=0;for k in promoted{if try english(w,k){ep+=1}};for k in relegated{if try english(w,k){er+=1}}
        w["super_league_exchange"] = .object(["finalists":.array(finalists.map(n)),"promoted":.array(promoted.map(n)),"relegated":.array(relegated.map(n)),"english_promoted":n(ep),"english_relegated":n(er)])
    }
    public static func apply(world input:LocalWorldState)throws->LocalWorldState {
        var w=input.state.object!
        guard var clubs=w["clubs"]?.array else{throw Failure.malformedWorld}
        var previous:[Int:String]=[:]
        for(i,value)in clubs.enumerated(){guard let c=value.object,try integer(c["club_key"])==i,let name=c["division"]?.string,c["name"]?.string != nil else{throw Failure.unsupportedShape};previous[i]=name}
        if w["super_league_exchange"] == nil || w["super_league_exchange"] == .null {try prepare(&w)}
        let exchange:[String:V]
        if w["super_league_exchange"] == .array([]){exchange=[:]}
        else{guard let e=w["super_league_exchange"]?.object else{throw Failure.unsupportedShape};exchange=e}
        let toSuper=try keys(exchange["promoted"]),fromSuper=try keys(exchange["relegated"])
        for k in toSuper+fromSuper{_=try club(w,k)}
        var indexes:[Int]=[];for name in domestic{indexes.append(try index(w,name))};let superIndex=try index(w,"Euro Super League")
        var ds=try divisions(w),targets:[Int]=[],ordered:[[Int]]=[]
        for i in indexes{let list=try members(ds[i]);targets.append(list.count);ordered.append(try ranked(w,list))}
        var working=ordered.map{$0.filter{!toSuper.contains($0)}}
        for k in fromSuper{if try english(w,k){working[0].append(k)}}
        for level in 0..<3 {
            let difference=try sub(working[level].count,targets[level]),promotionsCount=max(0,try sub(3,max(0,difference)),try sub(0,difference)),relegationsCount=try add(promotionsCount,difference)
            guard ordered[level+1].count>=2 else{throw Failure.unsupportedShape}
            let raw=w["playoffs"]?[domestic[level+1]],winner:Int
            if raw == nil || raw == .null{guard ordered[level+1].count>=3 else{throw Failure.unsupportedShape};winner=ordered[level+1][2]}else{winner=try integer(raw)}
            let candidates=unique([ordered[level+1][0],ordered[level+1][1],winner]+ordered[level+1])
            let up=Array(candidates.filter{working[level+1].contains($0)}.prefix(promotionsCount)),bottom=ordered[level].filter{working[level].contains($0)},down=relegationsCount==0 ? []:Array(bottom.suffix(relegationsCount))
            working[level]=working[level].filter{!down.contains($0)}+up;working[level+1]=working[level+1].filter{!up.contains($0)}+down
        }
        let difference=try sub(working[3].count,targets[3]),nationalCount=difference<0 ? try sub(0,difference):difference==0 ? 1:0,relegationCount=difference>0 ? difference:difference==0 ? 1:0
        guard let base=w["base_seed"]?.integer,let season=w["calendar"]?["season"]?.integer else{throw Failure.malformedWorld}
        var pool:[Int]=[];for c in clubs where c["division"] == .string("English non-league"){let key=try integer(c["club_key"]);if !toSuper.contains(key){pool.append(key)}}
        var rng=SeededRandom.named(baseSeed:base,stream:"season-\(season)-national-promotions"),national:[Int]=[]
        while national.count<nationalCount && !pool.isEmpty{let i=Int(try rng.between(0,Int64(pool.count-1)));national.append(pool.remove(at:i))}
        let bottom=ordered[3].filter{working[3].contains($0)},down=relegationCount==0 ? []:Array(bottom.suffix(relegationCount))
        working[3]=working[3].filter{!down.contains($0)}+national
        var superDivision=ds[superIndex].object!;superDivision["clubs"] = .array((try members(ds[superIndex]).filter{!fromSuper.contains($0)}+toSuper).map(n));ds[superIndex] = .object(superDivision)
        for(level,i)in indexes.enumerated(){var d=ds[i].object!;d["clubs"] = .array(working[level].map(n));ds[i] = .object(d)}
        for d in ds {guard let name=d["name"]?.string else{throw Failure.unsupportedShape};for k in try keys(d["clubs"]){guard clubs.indices.contains(k),var c=clubs[k].object else{throw Failure.unsupportedShape};c["division"] = .string(name);clubs[k] = .object(c);try insertTable(&w,k)}}
        for k in fromSuper{if try !english(w,k){var c=clubs[k].object!;c["division"] = .string("European non-league");clubs[k] = .object(c)}}
        for k in down{var c=clubs[k].object!;c["division"] = .string("English non-league");clubs[k] = .object(c)}
        w["divisions"] = .array(ds);w["clubs"] = .array(clubs)
        w["national_exchange"] = .object(["promoted":national.first.map(n) ?? .null,"relegated":down.first.map(n) ?? .null,"promoted_clubs":.array(national.map(n)),"relegated_clubs":.array(down.map(n))])
        w["last_season_movement"] = .object(["season":.integer(season),"divisions":.array(try report(clubs,previous))])
        return try LocalWorldState(state:.object(w))
    }
    private static func insertTable(_ w:inout [String:V],_ key:Int)throws {
        if let existing=try table(w,key),existing != .null{return}
        let zero:V = .object(["club_key":n(key),"played":n(0),"won":n(0),"drawn":n(0),"lost":n(0),"goals_for":n(0),"goals_against":n(0),"points":n(0)])
        if var a=w["tables"]?.array {
            if a.indices.contains(key){a[key]=zero;w["tables"] = .array(a)}
            else if key==a.count{a.append(zero);w["tables"] = .array(a)}
            else{var o=Dictionary(uniqueKeysWithValues:a.enumerated().map{(String($0.offset),$0.element)});o[String(key)]=zero;w["tables"] = .object(o)}
        }else if var o=w["tables"]?.object{o[String(key)]=zero;w["tables"] = .object(o)}else{throw Failure.unsupportedShape}
    }
    private static func report(_ clubs:[V],_ previous:[Int:String])throws->[V]{
        var up=Array(repeating:[V](),count:order.count),down=up
        for value in clubs {let c=value.object!,key=try integer(c["club_key"]),destination=c["division"]!.string!,from=previous[key] ?? destination
            guard from != destination,let i=order.firstIndex(of:from) else{continue}
            let name=c["name"]!.string!
            // PHP compares pairs of numeric strings numerically. Do not silently apply lexical ordering.
            if name.range(of:"^[\\t\\n\\r\\x0B\\x0C ]*[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?[\\t\\n\\r\\x0B\\x0C ]*$",options:.regularExpression) != nil{throw Failure.unsupportedShape}
            let row:V = .object(["club_name":.string(name),"destination":.string(destination)])
            if (order.firstIndex(of:destination) ?? Int.max)<i{up[i].append(row)}else{down[i].append(row)}
        }
        return order.indices.map{i in
            let sort:(V,V)->Bool = {$0["club_name"]!.string!.utf8.lexicographicallyPrecedes($1["club_name"]!.string!.utf8)}
            return .object(["division":.string(order[i]),"promoted":.array(up[i].sorted(by:sort)),"relegated":.array(down[i].sorted(by:sort))])
        }
    }
}
