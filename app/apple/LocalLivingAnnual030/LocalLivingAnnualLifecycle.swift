import Foundation

/// The annual Living lifecycle. Does not roll the season/calendar or persist any state.
public enum LocalLivingAnnualLifecycle {
    public enum Failure:Error,Equatable{case malformedWorld,unsupportedShape,invalidCupOrder,arithmeticOverflow}
    public static func retiresThisSeason(player:LocalJSONValue)throws->Bool {
        guard let p=player.object else{throw Failure.unsupportedShape}
        if A030.truth(p["retiring_this_season"]){return true}
        let age=try A030.int(p["age"]),key=try A030.int(p["player_key"])
        return try A030.add(age,1) >= A030.add(36,key%3)
    }
    public static func advanceSeason(state input:LocalEuropeanCompetitionState,cupOrder:[String],catalogue:LocalCountryCatalogue)throws->LocalEuropeanCompetitionState {
        try A030.validate(input.world)
        let cups=try A030.fields(input.world.state["cups"])
        guard cupOrder.count==Set(cupOrder).count,Set(cupOrder)==Set(cups.keys) else{throw Failure.invalidCupOrder}
        var career=LocalLivingCareer(world:input.world,catalogue:catalogue)
        try career.ensure();try career.a030Advance(cupOrder:cupOrder,europeOrder:input.competitionOrder)
        return try LocalEuropeanCompetitionState(world:career.snapshot(),competitionOrder:input.competitionOrder)
    }
}

extension LocalLivingCareer {
    fileprivate mutating func a030Advance(cupOrder:[String],europeOrder:[String])throws {
        let year=season,club=human,rank=table(club).matchInt("rank",default:20),division=humanClub.matchString("division")
        let statistics=world["season_statistics"]?["players"]
        var snapshot:[LocalJSONValue]=[],regenerations:[LocalJSONValue]=[],survivors:[LocalJSONValue]=[],gain=0
        var nextKey=try A030.add(players.compactMap{$0["player_key"]?.integer}.max().flatMap(Int.init(exactly:)) ?? -1,1)
        for value in players {
            var p=value.object!;let key=p.matchInt("player_key"),owner=p.matchInt("club_key"),retiring=try LocalLivingAnnualLifecycle.retiresThisSeason(player:value),stats=try A030.fields(LocalEconomyState.indexed(statistics,key)),appearances=stats.matchInt("appearances")
            var history=Self.transferHistory(p["player_history"]).filter{$0.object?.matchInt("season") != year}
            let name=clubs.indices.contains(owner) ? clubs[owner]["name"]?.string ?? "Free Agent":"Free Agent"
            let average:LocalJSONValue
            if appearances>0,let total=stats["rating_total_tenths"],total != .null{let v=Double(try A030.int(total))/Double(appearances);guard v.isFinite,v<Double(Int.max),v>Double(Int.min) else{throw LocalLivingAnnualLifecycle.Failure.arithmeticOverflow};average=A030.n(LocalPHPNumber.round(v))}else{average = .null}
            let totals:LocalJSONValue = .object(["season":A030.n(year),"club":.string(name),"appearances":A030.n(appearances),"substitute_appearances":A030.n(stats.matchInt("substitute_appearances")),"goals":A030.n(stats.matchInt("goals")),"average_rating_tenths":average])
            history.append(totals)
            if owner==club{var entry:[String:LocalJSONValue] = ["name":p["name"]!,"position":p["position"]!,"age":p["age"]!,"skill":p["skill"]!];if !stats.isEmpty{entry["stats"] = .array([totals["appearances"]!,totals["substitute_appearances"]!,totals["goals"]!,A030.n(stats.matchInt("assists")),average])};snapshot.append(.object(entry))}
            p["player_history"] = .array(Array(history.suffix(30)));let age=try A030.add(p.matchInt("age"),1);p["age"]=A030.n(age)
            var contract=p["contract"]?.object ?? [:]
            if owner==club && age==18 && A030.truth(contract["youth_contract"]){contract["expires_tick"]=A030.n(try LocalContractClock.current(snapshotState()));contract["renewal_status"] = .string("pending");contract["renewal_attempts"] = .integer(0);contract["youth_contract"] = .bool(false)}
            else if age==18 && A030.truth(contract["youth_contract"]){contract["weekly_wage_minor_units"]=A030.n(LocalWorldPlayers.wage(p.matchInt("ability"),age,p.matchString("skill")));contract["youth_contract"] = .bool(false)};p["contract"] = .object(contract)
            let ratingAverage=appearances>0 ? stats.matchInt("rating_total_tenths",default:600)/appearances:60,growth:Int
            if ["late-superstar","wunder-kid"].contains(p.matchString("development_profile")) && age<=23{growth=age<=18 ? 12:45}
            else if age<=23{growth=min(4,appearances/12+(ratingAverage>=70 ? 1:0))}
            else if age<=28{growth=ratingAverage>=74 ? 1:0}else{growth = -max(1,try A030.sub(age,27)/4)}
            if owner==club{gain=try A030.add(gain,max(0,growth))}
            p["ability"]=A030.n(max(20,min(p.matchInt("potential"),try A030.add(p.matchInt("ability"),growth))));p=A030.refresh(p)
            if retiring {
                if owner != club || manager.matchString("status") == "unemployed"{regenerations.append(.object(["club_key":p["club_key"]!,"position":p["position"]!,"ability":A030.n(max(55,try A030.sub(p.matchInt("ability"),45))),"country":p["country"] ?? .null]))}
            }else{survivors.append(.object(p))}
        }
        players=survivors
        for source in regenerations{try a030Regenerate(source,year:year,key:nextKey);nextKey=try A030.add(nextKey,1)}
        var economy=world["economy"]?.object ?? [:];economy["free_agents"] = .array((economy["free_agents"]?.array ?? []).filter{!A030.truth($0["retiring_this_season"])});world["economy"] = .object(economy)
        let toSuper=(world["super_league_exchange"]?["promoted"]?.array ?? []).contains(A030.n(club)),fromSuper=(world["super_league_exchange"]?["relegated"]?.array ?? []).contains(A030.n(club)),foreignDismissal=fromSuper && humanClub["country"] != .string("England")
        board["confidence"]=A030.n(max(0,min(100,try A030.add(board.matchInt("confidence"),rank<=6 ? 8:rank>=17 ? -18:2))))
        let ds=world["divisions"]!.array!;guard ds.indices.contains(3) else{throw LocalLivingAnnualLifecycle.Failure.unsupportedShape}
        let mandatory=division == "League Two" && rank >= (ds[3]["clubs"]?.array?.count ?? 0),target=boardTargetRank()
        let cupWins=cupOrder.filter{world["cups"]?[$0]?["winner"] == A030.n(club)},europeWins=europeOrder.filter{world["european_competitions"]?[$0]?["winner"] == A030.n(club)},matches=board.matchInt("appointment_matches_played")
        board.removeValue(forKey:"season_grace_through_match");var earned=false
        if manager.matchString("status",default:"employed") == "employed" && (foreignDismissal || mandatory){try a030Dismiss(warning:foreignDismissal ? "The board has terminated your contract following relegation from the Euro Super League.":"The board has terminated your contract at the end of the season.",event:foreignDismissal ? "Dismissed after relegation from the Euro Super League":"Dismissed after the end-of-season review")}
        else if manager.matchString("status",default:"employed") == "employed" && matches>0 && (rank==1 || rank<target || rank==target && (!cupWins.isEmpty || !europeWins.isEmpty)){earned=true;board["season_grace_through_match"]=A030.n(try A030.add(matches,10));board.removeValue(forKey:"performance_review");board["warning"] = .null}
        else if (board["performance_review"] == nil || board["performance_review"] == .null) && manager.matchString("status",default:"employed") == "employed"{board["warning"] = board.matchInt("confidence")<30 ? .string("Results must improve."):.null}
        board["objective"] = .string(Self.objective(rank))
        // Read manager again after a genuine dismissal; never continue with a stale pre-dismissal copy.
        manager["seasons"]=A030.n(min(65535,try A030.add(manager.matchInt("seasons"),1)))
        let clubStats=try A030.fields(LocalEconomyState.indexed(world["season_statistics"]?["clubs"],club))
        manager["matches"]=A030.n(min(2147483647,try A030.add(manager.matchInt("matches"),clubStats.matchInt("played"))))
        manager["wins"]=A030.n(min(2147483647,try A030.add(manager.matchInt("wins"),table(club).matchInt("won"))))
        let title=rank==1;manager["trophies"]=A030.n(min(65535,try A030.add(A030.add(manager.matchInt("trophies"),title ? 1:0),europeWins.count)))
        let size=ds.first{$0["name"] == .string(division)}?["clubs"]?.array?.count ?? 0,relegation=division == "League Two" ? 1:3
        let relegated=fromSuper || division != "Euro Super League" && size>0 && rank>size-relegation,promoted=toSuper || !["Premier League","Euro Super League"].contains(division) && (rank<=2 || world["playoffs"]?[division] == A030.n(club))
        var resultGain=max(-6,min(8,try A030.sub(expectedRank(club),rank)))
        if title{resultGain=try A030.add(resultGain,["Premier League":45,"Championship":25,"League One":18][division] ?? 12)}
        if promoted && !title{resultGain=try A030.add(resultGain,8)};if relegated{resultGain=try A030.sub(resultGain,10)}
        var scores=manager["reputation_scores"]!.object!,markers=manager["reputation_markers"]!.object!
        scores["results"]=A030.n(max(0,try A030.add(scores.matchInt("results"),resultGain)))
        let transferCount=Self.transferHistory(world["economy"]?["transfer_history"]).count,newTransfers=max(0,try A030.sub(transferCount,markers.matchInt("transfer_history_count")))
        scores["transfers"]=A030.n(min(120,try A030.add(scores.matchInt("transfers"),min(10,A030.mul(newTransfers,2)))));markers["transfer_history_count"]=A030.n(transferCount)
        scores["development"]=A030.n(min(120,try A030.add(scores.matchInt("development"),min(12,gain/3))));manager["reputation_scores"] = .object(scores);manager["reputation_markers"] = .object(markers)
        var reputation=manager["reputation"]!.object!;for category in ["results","transfers","development","infrastructure"]{reputation[category] = .string(Self.reputation(scores.matchInt(category)))};manager["reputation"] = .object(reputation)
        let honours=(title ? [division]:[])+cupWins+europeWins,clubHistory=LocalEconomyState.indexed(world["club_records"],club)?["season_history"]?.array ?? [],clubSeason=clubHistory.first{$0.object?.matchInt("season") == year}
        var entry:[String:LocalJSONValue] = ["season":A030.n(year),"club_name":humanClub["name"]!,"division":.string(division),"position":A030.n(rank),"points":A030.n(table(club).matchInt("points")),"champion":.bool(title),"promoted":.bool(promoted),"relegated":.bool(relegated),"honours":.array(honours.map(LocalJSONValue.string)),"fa_cup":clubSeason?["fa_cup"] ?? .object(["result":.string("did-not-enter"),"round":.null]),"league_cup":clubSeason?["league_cup"] ?? .object(["result":.string("did-not-enter"),"round":.null]),"reputation_change":A030.n(resultGain),"squad_snapshot":.array(snapshot),"squad_statistics_recorded":.bool(true)]
        if let value=clubSeason?["reputation_change"],value != .null{entry["club_reputation_change"]=value};if earned{entry["board_grace_matches"]=A030.n(10)}
        entry["board_objectives"] = .array((board["expectations"]?.array ?? []).map{e in .object(["label":.string(e["label"]?.string ?? "Club objective"),"status":e["category"] == .string("league") ? .string(rank<=Int(e["target_rank"]?.integer ?? Int64(target)) ? "achieved":"missed"):.string(e["status"]?.string ?? "completed")])})
        entry["job_changes"] = .array((manager["employment_history"]?.array ?? []).filter{$0.object?.matchInt("from_season") == year}.map{.object(["club_name":$0["club_name"] ?? .string(""),"departure":$0["departure"] ?? .null])})
        var history=manager["history"]?.array ?? [];history.append(.object(entry));manager["history"] = .array(Array(history.suffix(100)))
        var events=living["world_history"]?.array ?? [];events.append(.object(["season":A030.n(year),"event":.string("Season completed"),"club_name":humanClub["name"]!]));living["world_history"] = .array(Array(events.suffix(200)))
        try a030Budgets(rank:rank,division:division,cupWins:cupWins);try a030Stadium();try a030Moves(year:year);try ai021Approach();try intake()
    }
    private func snapshotState()throws->LocalWorldState{try snapshot()}
}
