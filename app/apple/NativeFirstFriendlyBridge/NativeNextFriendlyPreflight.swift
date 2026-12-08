import Foundation
import CoreFoundation

enum NativeNextFriendlyPreflight {
    static func require(_ data:[String:Any],careerID:Int,version:Int,source:MatchEffect)throws {
        try require(data,careerID:careerID,version:version,sources:[source],targetFixtureIndex:-3)
    }
    // Exact preseason targets; server owns historical financial interval authority.
    static func require(_ data:[String:Any],careerID:Int,version:Int,sources:[MatchEffect],targetFixtureIndex:Int)throws {
        let targetSlot:Int,daysBeforeLeague:Int
        switch targetFixtureIndex {
        case -3:targetSlot=1;daysBeforeLeague=21
        case -2:targetSlot=2;daysBeforeLeague=14
        case -1:targetSlot=3;daysBeforeLeague=7
        default:throw CareerMatchFailure.forbidden
        }
        guard sources.count==targetSlot,
              let career=data["career"] as? [String:Any],try MatchJSON.integer(career["id"],min:1)==careerID,
              try MatchJSON.integer(career["version"],min:1)==version,
              let state=data["state"] as? [String:Any],let world=state["football"] as? [String:Any],
              let calendar=world["calendar"] as? [String:Any],let economy=world["economy"] as? [String:Any],
              let living=world["living"] as? [String:Any],let manager=living["manager"] as? [String:Any],
              let youth=living["youth"] as? [String:Any],let trialists=youth["trialists"] as? [[String:Any]],trialists.count<=1000,
              let players=world["players"] as? [[String:Any]],players.count<=20000,
              let results=calendar["friendly_results"] as? [[String:Any]],results.count==targetSlot,
              let reports=calendar["friendly_match_reports"] as? [[String:Any]],reports.count==targetSlot,
              let opponents=calendar["friendly_opponents"] as? [Any],opponents.count==4,
              let clubs=world["clubs"] as? [[String:Any]],clubs.count<=4096,
              let fixtures=world["fixtures"] as? [[String:Any]],!fixtures.isEmpty,
              let leagueDate=fixtures[0]["date"] as? String,MatchEffect.validDate(leagueDate) else { throw CareerMatchFailure.unavailable }
        let human=try MatchJSON.integer(world["human_club_key"],max:clubs.count-1)
        var utc=Calendar(identifier:.gregorian);utc.timeZone=TimeZone(secondsFromGMT:0)!
        let parts=leagueDate.split(separator:"-").compactMap { Int($0) }
        guard let league=utc.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2])) else { throw CareerMatchFailure.unavailable }
        let histories:[(index:Int,round:Int,days:Int,humanHome:Bool)]=[(-4,1,28,true),(-3,2,21,false),(-2,3,14,true)]
        for (slot,source) in sources.enumerated() {
            let mapping=histories[slot],opponent=try MatchJSON.integer(opponents[slot],max:clubs.count-1)
            let home=mapping.humanHome ? human:opponent,away=mapping.humanHome ? opponent:human
            guard opponent != human,source.fixtureIndex==mapping.index,source.competitionRound==mapping.round,
                  source.competition=="Pre-season friendly",source.homeClubKey==home,source.awayClubKey==away,
                  clubs[home]["name"] as? String==source.homeClub,clubs[away]["name"] as? String==source.awayClub else { throw CareerMatchFailure.unresolved }
            try MatchJSON.keys(results[slot],["home_club_key","away_club_key","home_goals","away_goals"],exact:true)
            for (field,expected) in [("home_club_key",home),("away_club_key",away),("home_goals",source.homeGoals),("away_goals",source.awayGoals)] {
                guard try MatchJSON.integer(results[slot][field])==expected else { throw CareerMatchFailure.unresolved }
            }
            let report=reports[slot]
            for (field,expected) in [("fixture_index",source.fixtureIndex),("competition_round",source.competitionRound),("home_goals",source.homeGoals),("away_goals",source.awayGoals),("final_seed",source.finalSeed),("report_version",2)] {
                guard try MatchJSON.integer(report[field],min:field == "fixture_index" ? -4:0)==expected else { throw CareerMatchFailure.unavailable }
            }
            guard report["fixture_date"] as? String==source.fixtureDate,report["competition"] as? String==source.competition,
                  report["home_club"] as? String==source.homeClub,report["away_club"] as? String==source.awayClub,
                  report["engine_version"] as? String==source.engineVersion,source.penalties==nil,report["penalties"] is NSNull,
                  let timeline=report["timeline"] as? [[String:Any]],timeline.count<=1000,
                  let date=utc.date(byAdding:.day,value:-mapping.days,to:league) else { throw CareerMatchFailure.unavailable }
            try source.validateActionIDs(timeline.map { guard let id=$0["action_id"] as? String else { throw CareerMatchFailure.unavailable };return id })
            let dateParts=utc.dateComponents([.year,.month,.day],from:date)
            guard source.fixtureDate==String(format:"%04d-%02d-%02d",dateParts.year!,dateParts.month!,dateParts.day!) else { throw CareerMatchFailure.unresolved }
        }
        let targetOpponent=try MatchJSON.integer(opponents[targetSlot],max:clubs.count-1)
        guard targetOpponent != human,utc.date(byAdding:.day,value:-daysBeforeLeague,to:league) != nil else { throw CareerMatchFailure.unresolved }
        _=try MatchEffect.text(clubs[targetOpponent]["name"])
        for fixture in fixtures {
            guard fixture["home_goals"] is NSNull,fixture["away_goals"] is NSNull else { throw CareerMatchFailure.unresolved }
        }
        let clock=try MatchJSON.integer(calendar["contract_tick"])
        _=try MatchJSON.integer(calendar["tick"]);_=try MatchJSON.integer(calendar["season"]);_=try MatchJSON.integer(economy["market_tick"])
        guard calendar["stage"] as? String == "pre-season",manager["status"] as? String == "employed" else { throw CareerMatchFailure.unresolved }
        var pending=false
        for player in players {
            let club=try MatchJSON.integer(player["club_key"],min:-1)
            if club != human { continue }
            let age=try MatchJSON.integer(player["age"])
            guard let contract=player["contract"] as? [String:Any] else { throw CareerMatchFailure.unavailable }
            let expiry=try MatchJSON.integer(contract["expires_tick"])
            if age>=18 && expiry<=clock { pending=true }
        }
        for trialist in trialists {
            guard let review=trialist["review_pending"] as? NSNumber,CFGetTypeID(review)==CFBooleanGetTypeID() else { throw CareerMatchFailure.unavailable }
            _=try MatchJSON.integer(trialist["trial_matches_remaining"]);_=try MatchJSON.integer(trialist["trial_matches_completed"])
            pending = pending || review.boolValue
        }
        guard !pending else { throw CareerMatchFailure.unresolved }
    }
}
