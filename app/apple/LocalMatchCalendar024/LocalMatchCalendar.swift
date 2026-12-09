import Foundation

/// Read-only source calendar/sequence computations, not complete game admission.
public enum LocalMatchCalendar {
    public enum Failure:Error,Equatable {
        case summerTrainingRequired,preseasonFinished,nextFriendlyRequired,fourFriendliesRequired
        case malformedWorld,unsupportedShape,unsupportedDate,arithmeticOverflow
        public var message:String {
            switch self {
            case .summerTrainingRequired:return "Complete summer preseason training before playing a friendly."
            case .preseasonFinished:return "Pre-season has already finished."
            case .nextFriendlyRequired:return "Play the next pre-season friendly first."
            case .fourFriendliesRequired:return "Complete the four pre-season friendlies before the league begins."
            case .malformedWorld:return "Malformed calendar input."
            case .unsupportedShape:return "Unsupported calendar input shape."
            case .unsupportedDate:return "Expected a canonical Gregorian YYYY-MM-DD date within years 1900...9999."
            case .arithmeticOverflow:return "Calendar arithmetic exceeds the native supported bounds."
            }
        }
    }
    private typealias V=LocalJSONValue
    private static var utc:Calendar {var c=Calendar(identifier:.gregorian);c.timeZone=TimeZone(secondsFromGMT:0)!;c.locale=Locale(identifier:"en_US_POSIX");return c}
    private static func parse(_ value:String)throws->Date {
        let b=Array(value.utf8)
        guard b.count==10,b[4]==45,b[7]==45,b.enumerated().allSatisfy({$0.offset==4 || $0.offset==7 || (48...57).contains($0.element)}),let y=Int(value.prefix(4)),let m=Int(value.dropFirst(5).prefix(2)),let d=Int(value.suffix(2)),(1900...9999).contains(y),(1...12).contains(m),(1...31).contains(d) else{throw Failure.unsupportedDate}
        var parts=DateComponents();parts.calendar=utc;parts.timeZone=utc.timeZone;parts.year=y;parts.month=m;parts.day=d;parts.hour=0
        guard let date=utc.date(from:parts) else{throw Failure.unsupportedDate}
        let actual=utc.dateComponents([.year,.month,.day],from:date)
        guard actual.year==y,actual.month==m,actual.day==d else{throw Failure.unsupportedDate};return date
    }
    private static func text(_ date:Date)throws->String {
        let c=utc.dateComponents([.year,.month,.day],from:date)
        guard let y=c.year,let m=c.month,let d=c.day,(1900...9999).contains(y) else{throw Failure.unsupportedDate}
        return String(format:"%04d-%02d-%02d",y,m,d)
    }
    private static func shifted(_ date:Date,_ days:Int)throws->Date {
        guard let result=utc.date(byAdding:.day,value:days,to:date) else{throw Failure.arithmeticOverflow}
        _=try text(result);return result
    }
    private static func fixtures(_ world:LocalWorldState)throws->[V] {guard let rows=world.state["fixtures"]?.array else{throw Failure.malformedWorld};return rows}
    private static func anchor(_ world:LocalWorldState)throws->Date {let rows=try fixtures(world);guard let first=rows.first?.object,let date=first["date"]?.string else{throw Failure.malformedWorld};return try parse(date)}
    public static func seasonWeek(world:LocalWorldState,date:String)throws->Int {
        let start=try shifted(anchor(world),-28),match=try parse(date)
        guard let days=utc.dateComponents([.day],from:start,to:match).day else{throw Failure.arithmeticOverflow}
        return max(1,min(52,max(0,days)/7+1))
    }
    private static func slots(_ value:V?,missingEmpty:Bool=false)throws->[Int:V] {
        guard let value=value,value != .null else{if missingEmpty{return [:]};throw Failure.malformedWorld}
        if let a=value.array {guard a.count<=4 else{throw Failure.unsupportedShape};return Dictionary(uniqueKeysWithValues:a.enumerated().map{($0.offset,$0.element)})}
        if let o=value.object {var result:[Int:V]=[:];for(k,v)in o {guard let i=Int(k),(0...3).contains(i),String(i)==k else{throw Failure.unsupportedShape};result[i]=v};return result}
        throw Failure.unsupportedShape
    }
    public static func nextScheduledWeek(world:LocalWorldState,completedWeek:Int)throws->Int {
        let leagueStart=try anchor(world) // Source parses this before even an empty-date fallback.
        guard let human=world.state["human_club_key"]?.integer else{throw Failure.malformedWorld}
        let opponents=try slots(world.state["calendar"]?["friendly_opponents"]),results=try slots(world.state["calendar"]?["friendly_results"],missingEmpty:true)
        var dates:[String]=[]
        for slot in opponents.keys where results[slot] == nil || results[slot] == .null {dates.append(try text(shifted(leagueStart,-(4-slot)*7)))}
        for row in try fixtures(world) {
            guard let f=row.object,let goals=f["home_goals"] else{throw Failure.unsupportedShape}
            if goals != .null {continue}
            guard let home=f["home_club_key"]?.integer,let away=f["away_club_key"]?.integer else{throw Failure.unsupportedShape}
            // Preserve source short-circuit: unrelated malformed final metadata is reached only if needed.
            let relevant=home==human || away==human
            let watchable:Bool
            if relevant {watchable=false}
            else {do{watchable=try LocalDomesticCupRuntime.isWatchableFinal(fixture:row)}catch is LocalDomesticCupRuntime.Failure{throw Failure.unsupportedShape}}
            if relevant || watchable {guard let date=f["date"]?.string else{throw Failure.unsupportedShape};dates.append(date)}
        }
        if let next=dates.sorted(by:{$0.utf8.lexicographicallyPrecedes($1.utf8)}).first {return try seasonWeek(world:world,date:next)}
        let (next,overflow)=completedWeek.addingReportingOverflow(1);guard !overflow else{throw Failure.arithmeticOverflow};return min(52,next)
    }
    private static func rawCount(_ value:V?)throws->Int {guard let value=value,value != .null else{return 0};if let a=value.array{return a.count};if let o=value.object{return o.count};throw Failure.unsupportedShape}
    public static func assertFixtureSequence(world:LocalWorldState,fixtureIndex:Int,isFriendly:Bool)throws {
        let results=world.state["calendar"]?["friendly_results"]
        let rows=try fixtures(world)
        var started=false
        for row in rows {guard row.object != nil,let goals=row["home_goals"] else{throw Failure.unsupportedShape};if goals != .null{started=true;break}}
        if isFriendly {
            if let stage=world.state["calendar"]?["stage"]?.string,["close-season","preseason-weeks"].contains(stage){throw Failure.summerTrainingRequired}
            if started{throw Failure.preseasonFinished}
            let(slot,overflow)=fixtureIndex.addingReportingOverflow(4);guard !overflow else{throw Failure.arithmeticOverflow}
            guard slot == (try rawCount(results)) else{throw Failure.nextFriendlyRequired};return
        }
        if !started {if try rawCount(results)<4 {throw Failure.fourFriendliesRequired}}
    }
}
