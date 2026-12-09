import Foundation

/// Pure match-narrative mutation. Does not ensure Living or alter the supplied world.
public enum LocalMatchNarrative {
    public enum Failure: Error, Equatable { case malformedWorld, malformedNarrative, unsupportedShape, arithmeticOverflow }
    private typealias V = LocalJSONValue
    private static func n(_ x:Int)->V { .integer(Int64(x)) }
    private static func add(_ a:Int,_ b:Int)throws->Int { let(v,o)=a.addingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v }
    private static func sub(_ a:Int,_ b:Int)throws->Int { let(v,o)=a.subtractingReportingOverflow(b);guard !o else{throw Failure.arithmeticOverflow};return v }
    private static func mul(_ a:Int,_ b:Int)throws->Int { let(v,o)=a.multipliedReportingOverflow(by:b);guard !o else{throw Failure.arithmeticOverflow};return v }
    private static func integer(_ v:V?,default fallback:Int=0)throws->Int { guard let v=v,v != .null else{return fallback};guard let i=v.integer,let x=Int(exactly:i) else{throw Failure.unsupportedShape};return x }
    private static func truth(_ v:V?)->Bool { guard let v=v else{return false};switch v {case .null:return false;case .bool(let b):return b;case .integer(let i):return i != 0;case .number(let d):return d != 0;case .string(let s):return !s.isEmpty && s != "0";case .array(let a):return !a.isEmpty;case .object(let o):return !o.isEmpty} }
    private static func object(_ value:V?,failure:Failure)throws->[String:V] { guard let value=value,value != .null else{return [:]};if value == .array([]){return [:]};guard let o=value.object else{throw failure};return o }
    private static func values(_ value:V?)throws->[V] { guard let value=value,value != .null else{return []};if let a=value.array{return a};if let o=value.object{return o.keys.sorted{$0.utf8.lexicographicallyPrecedes($1.utf8)}.map{o[$0]!}};throw Failure.unsupportedShape }
    private static func orderedValues(_ value:V?)throws->[V] {
        guard let value=value,value != .null else{return []};if let a=value.array{return a};if value == .object([:]){return []};throw Failure.unsupportedShape
    }
    private static func ordinal(_ x:Int)->String { String(x)+((11...13).contains(x%100) ? "th" : [1:"st",2:"nd",3:"rd"][x%10] ?? "th") }

    public static func recordMatch(world:LocalWorldState,clubKey:Int,narrative:LocalJSONValue,boardConfidence:Int,boardChange:Int)throws->LocalJSONValue {
        let w=world.state
        // Genuine source early return: do not demand otherwise-unused tables/calendar/narrative shape.
        guard let raw=w["active_fixture_index"]?.integer,let index=Int(exactly:raw) else{return narrative}
        if let keyed=w["fixtures"]?.object,!keyed.isEmpty {throw Failure.unsupportedShape}
        guard let fixtures=w["fixtures"]?.array,fixtures.indices.contains(index),let f=fixtures[index].object else{return narrative}
        let home=try integer(f["home_club_key"]),away=try integer(f["away_club_key"])
        guard clubKey == home || clubKey == away else{return narrative}
        guard let clubs=w["clubs"]?.array,clubs.indices.contains(clubKey),clubs.indices.contains(home),clubs.indices.contains(away),let name=clubs[clubKey]["name"]?.string,let opponent=clubs[clubKey == home ? away : home]["name"]?.string,let calendar=w["calendar"]?.object else{throw Failure.malformedWorld}
        let season=try integer(calendar["season"]),tick=try integer(calendar["tick"])
        let gf=try integer(f[clubKey == home ? "home_goals":"away_goals"]),ga=try integer(f[clubKey == home ? "away_goals":"home_goals"])
        let result=gf>ga ? "win":gf<ga ? "loss":"draw"
        var output=try object(narrative,failure:.malformedNarrative),context=try tableContext(w,clubKey)
        if context["kind"] == .string("champions") {
            context["championship_clinched_now"] = .bool(!truth(output["league_title_clinched"]))
            output["league_title_clinched"] = .bool(true)
            if output["league_title_clinched_tick"] == nil || output["league_title_clinched_tick"] == .null {output["league_title_clinched_tick"]=n(tick)}
        }
        let profile=try object(w["living"]?["board"]?["chairman_profile"],failure:.unsupportedShape)
        let statement=try chairman(name,opponent,result,context,profile,boardConfidence,boardChange)
        let current:V = .object(["season":n(season),"tick":n(tick),"competition":.string(f["competition"]?.string ?? ""),"result":.string(result),"opponent":.string(opponent),"context":.object(context),"chairman_statement":.string(statement),"dressing_room_reaction":.string(dressing(name,result,context,boardChange))])
        output["expectations"] = .array(try expectations(w,clubKey,output["expectations"]))
        output["current"]=current
        var history=try orderedValues(output["history"]);history.append(current);output["history"] = .array(Array(history.suffix(20)))
        return .object(output)
    }
    private static func table(_ w:V,_ key:Int)throws->[String:V] {
        guard let tables=w["tables"],tables != .null else{return [:]}
        if let a=tables.array {return try object(a.indices.contains(key) ? a[key]:nil,failure:.unsupportedShape)}
        if let o=tables.object {return try object(o[String(key)],failure:.unsupportedShape)}
        throw Failure.unsupportedShape
    }
    // Bounded disclosed overlap with selected private table-context helper; arbitrary club, no fake human/ensure.
    private static func tableContext(_ w:V,_ key:Int)throws->[String:V] {
        guard let divisions=w["divisions"]?.array else{throw Failure.malformedWorld}
        var chosen:[String:V]?
        for d in divisions {
            guard let o=d.object,let keys=o["clubs"]?.array else{throw Failure.unsupportedShape}
            if keys.contains(n(key)){chosen=o;break}
        }
        guard let division=chosen else{return ["kind":.string("none"),"label":.string("No league context"),"detail":.string(""),"points_gap":n(0),"matches_remaining":n(0)]}
        let keys=try division["clubs"]!.array!.map {v->Int in guard let i=v.integer,let x=Int(exactly:i),x>=0 else{throw Failure.unsupportedShape};return x}
        let t=try table(w,key),rank=try integer(t["rank"],default:1),played=try integer(t["played"]),points=try integer(t["points"])
        let total=max(0,try mul(sub(keys.count,1),2)),remaining=max(0,try sub(total,played))
        func pointsAt(_ r:Int,fallback:Int)throws->Int {for k in keys {let t=try table(w,k);if try integer(t["rank"]) == r{return try integer(t["points"])}};return fallback}
        var leader=keys[0];for k in keys {if try integer(table(w,k)["rank"]) == 1{leader=k;break}}
        let leaderPoints=try integer(table(w,leader)["points"]),runner=try pointsAt(2,fallback:points)
        let gap=max(0,try sub(rank == 1 ? points:leaderPoints,rank == 1 ? runner:points)),gapLabel="\(gap) "+(gap == 1 ? "point":"points")
        var clinched=rank == 1
        if clinched {for k in keys where k != key {let rival=try table(w,k),rp=try integer(rival["points"]),remaining=max(0,try sub(total,integer(rival["played"])));if try add(rp,mul(remaining,3))>=points{clinched=false}}}
        let divisionName=division["name"]?.string ?? "",relegation=divisionName == "Euro Super League" ? 0:divisionName == "League Two" ? 1:3
        let safeRank=try sub(keys.count,relegation),unsafe=rank>safeRank,safe=try pointsAt(safeRank,fallback:points),firstUnsafe=try pointsAt(add(safeRank,1),fallback:points)
        let relegationGap=max(0,try sub(unsafe ? safe:points,unsafe ? points:firstUnsafe))
        let european=divisionName == "Premier League",insideEurope=rank<=2
        let europeGap=european ? max(0,try sub(insideEurope ? points:pointsAt(2,fallback:points),insideEurope ? pointsAt(3,fallback:points):points)):0
        let promotion = !["Premier League","Euro Super League"].contains(divisionName),promotionRank=min(3,keys.count),promotionGap=max(0,try sub(pointsAt(promotionRank,fallback:points),points))
        func context(_ kind:String,_ label:String,_ detail:String,_ gap:Int,inside:Bool?=nil)->[String:V] {var c:[String:V] = ["kind":.string(kind),"label":.string(label),"detail":.string(detail),"points_gap":n(gap),"matches_remaining":n(remaining)];if let inside=inside{c["is_inside_target"] = .bool(inside)};return c}
        if clinched {var c=context("champions","League champions","Champions with \(remaining) league matches remaining after building an unassailable \(gapLabel) lead.",gap);c["championship_clinched_now"] = .bool(false);return c}
        if played>=3 && rank<=4 && (rank == 1 || gap<=6) {return context("title-race",rank == 1 ? "Leading the title race":"In the title race",rank == 1 ? (gap == 0 ? "Level on points at the top with \(remaining) league matches remaining.":"\(gapLabel) clear with \(remaining) league matches remaining."):"\(gapLabel) off the lead with \(remaining) league matches remaining.",gap)}
        if played>=3 && european && (insideEurope || rank<=5 && europeGap<=10) {let label="European qualification places",g="\(europeGap) "+(europeGap == 1 ? "point":"points");return context("european-race",insideEurope ? "In the \(label)":"Chasing European qualification",insideEurope ? (europeGap == 0 ? "Holding a \(label) place on goal difference with \(remaining) league matches remaining.":"\(g) clear of the \(label) line with \(remaining) league matches remaining."):(europeGap == 0 ? "Level on points with the \(label) line with \(remaining) league matches remaining.":"\(g) short of the \(label) line with \(remaining) league matches remaining."),europeGap,inside:insideEurope)}
        let promotionLimit=try add(promotionRank,3),safeVicinity=try sub(safeRank,3)
        if played>=3 && promotion && rank <= promotionLimit && promotionGap<=6 {return context("promotion-race",rank<=promotionRank ? "In the promotion places":"Chasing promotion",rank<=promotionRank ? "Promotion is in reach with \(remaining) league matches remaining.":"\(promotionGap) points separate the club from the promotion places.",promotionGap)}
        if played>=3 && relegation>0 && (unsafe || rank >= safeVicinity && relegationGap<=10) {let g="\(relegationGap) "+(relegationGap == 1 ? "point":"points");return context("relegation-battle",unsafe ? "In the relegation places":"Above the relegation zone",unsafe ? (relegationGap == 0 ? "Safety is separated only by goal difference with \(remaining) league matches remaining.":"Safety is \(g) away with \(remaining) league matches remaining."):(relegationGap == 0 ? "Clear of the relegation zone only on goal difference with \(remaining) league matches remaining.":"The club is \(g) clear of the relegation zone with \(remaining) league matches remaining."),relegationGap,inside:unsafe)}
        let top=rank<=max(6,try add(keys.count,1)/2)
        return context(top ? "top-half":"mid-table",top ? "Pushing up the table":"Mid-table campaign","\(ordinal(rank)) place with \(remaining) league matches remaining.",0)
    }
    private static func expectations(_ w:V,_ key:Int,_ input:V?)throws->[V] {
        let rank=try integer(table(w,key)["rank"],default:1)
        var won=false
        for competition in try values(w["cups"])+values(w["european_competitions"]) {guard competition.object != nil || competition.array != nil else{throw Failure.unsupportedShape};if competition["winner"] == n(key){won=true}}
        return try orderedValues(input).compactMap { value in
            if value.array != nil {return value};guard var e=value.object else{return nil}
            if e["category"] == .string("cups") && won {e["status"] = .string("achieved")}
            if e["category"] == .string("league") {let target=try integer(e["target_rank"],default:rank);e["status"] = .string(rank<=max(1,try sub(target,3)) ? "exceeding":rank <= (try add(target,1)) ? "on-track":"at-risk")}
            else if e["category"] == .string("finance") {let budget=try integer(w["economy"]?["wage_budget_minor_units"]),payroll=try integer(w["economy"]?["weekly_payroll_minor_units"]);e["status"] = .string(budget>0 && payroll>budget ? "at-risk":"on-track")}
            return .object(e)
        }
    }
    private static func chairman(_ club:String,_ opponent:String,_ result:String,_ c:[String:V],_ profile:[String:V],_ confidence:Int,_ change:Int)throws->String {
        let impatient=try integer(profile["patience"],default:55)<40,ambitious=try integer(profile["ambition"],default:55)>=80,kind=c["kind"]!.string!
        if kind == "champions" {return truth(c["championship_clinched_now"]) ? "\(club) are champions. This is a magnificent achievement for the manager, the players and every supporter.":"The title has already been secured, and the champions must maintain the standards that carried them to it."}
        if kind == "title-race" {
            let commanding=(c["label"]?.string ?? "").lowercased().hasPrefix("leading") && (c["points_gap"]?.integer ?? 0)>=10
            if commanding {switch result {case "win":return "The team have strengthened an already commanding position, but the title must still be finished properly.";case "loss":return "The setback is disappointing, but our commanding lead means the title remains firmly in our hands.";default:return "Two points were dropped, but our commanding lead leaves us firmly in control of the title race."}}
            switch result {case "win":return "This is the standard \(club) must maintain. The title is there to be won, but nobody will be allowed to relax.";case "loss":return impatient ? "A club in a title race cannot accept afternoons like this. I expect an immediate response.":"The title race is not decided by one setback. We remain behind the manager and the players.";default:return "The title race remains in our hands, but fine margins now matter every week."}
        }
        if kind == "promotion-race" {return result == "win" ? "Promotion is the opportunity in front of us. This result must become another step, not a destination.":"Our promotion objective has not changed. The response in the next match will tell us plenty."}
        if kind == "european-race" {
            let inside=truth(c["is_inside_target"])
            switch result {case "win":return inside ? "European qualification is in our hands. This victory strengthens our position, but the job is not finished.":"European football remains an achievable target. This result must be the start of a sustained push.";case "loss":return inside ? "Our European position has taken a setback, but we retain the opportunity to respond.":"The route into Europe is becoming harder. The standards in the remaining matches must rise.";default:return inside ? "We remain in a European place, although the chasing clubs are applying pressure.":"European qualification is still within reach, but opportunities cannot continue to pass us by."}
        }
        if kind == "relegation-battle" {
            let inside=c["is_inside_target"].map{truth($0)} ?? true,gap=c["points_gap"]?.integer ?? 0
            if !inside && gap>=7 {switch result {case "win":return "That result gives the club a healthy cushion above the relegation zone. We must use it to keep moving forward.";case "loss":return "The defeat is disappointing, but our position above the relegation zone means there is no cause for panic.";default:return "The point preserves a useful cushion above danger, even if there was an opportunity to take more."}}
            switch result {case "win":return "That was a result of courage and character. The fight for safety is very much alive.";case "loss":return impatient || confidence<40 ? "The position is dangerous and the performance against \(opponent) was not good enough. Results must improve now.":"The situation is serious, but unity is the only way out of it. We continue to back the team.";default:return "Every point matters now, although draws alone will not carry us to safety."}
        }
        if result == "win" {return ambitious ? "A strong victory, but ambition at \(club) means building on it immediately.":"The manager and players deserve credit for a victory that moved the club forward."}
        if result == "loss" {return impatient ? "The board expects better. Standards must be restored immediately.":"We are disappointed, but the manager has the opportunity to produce the right response."}
        if change<=(-4) {return impatient ? "We needed more from that performance. The next match must show greater ambition.":"The point is welcome, although there is plenty to improve before the next match."}
        return "There is progress to recognise and work still to do. Our expectations remain unchanged."
    }
    private static func dressing(_ club:String,_ result:String,_ c:[String:V],_ change:Int)->String {
        let kind=c["kind"]!.string!
        if kind == "champions" {return truth(c["championship_clinched_now"]) ? "Jubilant players celebrated becoming league champions together before dedicating the title to the supporters.":"The champions remain determined to finish their title-winning season with the authority expected of them."}
        if kind == "title-race" {
            let commanding=(c["label"]?.string ?? "").lowercased().hasPrefix("leading") && (c["points_gap"]?.integer ?? 0)>=10
            if commanding {switch result {case "win":return "The players welcomed another decisive step while senior figures warned that the title is not won until it is secured.";case "loss":return "The dressing room was frustrated by defeat but calm about the commanding advantage still protecting the title lead.";default:return "The players were frustrated by the draw without losing sight of the commanding cushion they have built at the top."}}
            switch result {case "win":return "The dressing room was jubilant but focused: players spoke about finishing the job rather than celebrating early.";case "loss":return "The room fell quiet after the whistle, with senior players demanding the defeat becomes a turning point in the title race.";default:return "Players left frustrated by two dropped points but adamant that the title remains within reach."}
        }
        if kind == "promotion-race" {return result == "win" ? "Belief is rising inside the dressing room, where promotion is now discussed as a target rather than a dream.":"The players remain united, though the sense of a missed promotion opportunity was impossible to hide."}
        if kind == "european-race" {
            let inside=truth(c["is_inside_target"])
            switch result {case "win":return inside ? "The players celebrated another step towards European qualification while insisting the place still has to be earned.":"Belief in European qualification grew inside the dressing room after a result that closed the gap.";case "loss":return inside ? "The players were frustrated at giving the European challengers encouragement, but remain confident in their position.":"The room was subdued after a missed opportunity to close on the European places.";default:return inside ? "The players know their European place remains vulnerable and left focused on protecting it in the next match.":"The squad remain convinced Europe is attainable, despite frustration at two points left behind."}
        }
        if kind == "relegation-battle" {
            let inside=c["is_inside_target"].map{truth($0)} ?? true,gap=c["points_gap"]?.integer ?? 0
            if !inside && gap>=7 {return result == "loss" ? "The dressing room was disappointed by defeat, but senior players stressed that the survival cushion remains valuable.":"The players welcomed another result that keeps meaningful distance between the club and the relegation zone."}
            switch result {case "win":return "Relief swept through the dressing room and the players believe the escape is on.";case "loss":return "The dressing room was sombre, with senior players calling for calm and collective responsibility in the survival fight.";default:return "The players welcomed the point but know the survival battle still demands victories."}
        }
        if result == "win" {return "The \(club) players praised the collective performance and the mood inside the room was buoyant."}
        if result == "loss" && change<=(-3) {return "There were honest words between the players after the match, with nobody attempting to hide from a poor performance."}
        return result == "draw" ? "The dressing room reaction was mixed: satisfaction at the resilience, frustration at the opportunity left behind.":"The players were disappointed but determined to respond together in the next match."
    }
}
