import Foundation

enum LivingProgressionTests {
    typealias V = DomainValue
    typealias L = LocalLivingCommands
    static func apply(_ t:BackendDomainTestSupport,_ state:LocalLivingCommandState,_ command:LocalLivingCommand)throws->LocalLivingCommandResult {
        try L.apply(state:state,command:command,catalogue:t.catalogue)
    }
    static func eligible(_ t:BackendDomainTestSupport)throws->LocalLivingCommandState {
        var w = try t.normal()
        // Explicit INPUT reputation makes a generated playable vacancy a positive application case.
        w = try t.patch(w,["living","manager","reputation_scores"],.object(Dictionary(uniqueKeysWithValues:["results","transfers","development","infrastructure"].map{($0,V.integer(120))})))
        return try t.living(w)
    }
    static func target(_ state:LocalLivingCommandState)throws->V {
        guard let c = state.world.state["clubs"]?.array?.first(where:{$0["division"] == .string("League Two") && $0["club_key"] != state.world.state["human_club_key"]}) else { throw BackendDomainTestFailure(description:"No generated League Two target") }; return c
    }
    static func unemployed(_ t:BackendDomainTestSupport)throws->LocalLivingCommandState {
        let input = try eligible(t), club = try target(input), name = club["name"]!, key = club["club_key"]!
        var w = try t.patch(input.world,["living","manager","status"],.string("unemployed"))
        w = try t.patch(w,["living","manager","club_name"],.null)
        w = try t.patch(w,["living","board","dismissed"],.bool(true))
        let managers = w.state["living"]!["ai_managers"]!.array!, i = managers.firstIndex{$0["club_name"] == name}!
        w = try t.patch(w,["living","ai_managers",String(i),"status"],.string("dismissed"))
        w = try t.patch(w,["living","vacancies"],.array([.object(["club_key":key,"club_name":name,"manager_index":.integer(Int64(i)),"dismissed_manager":.string("Derived vacancy input"),"age":.integer(0),"status":.string("open")])]))
        w = try t.patch(w,["living","job_search","recovery_club_name"],name)
        return try t.living(w)
    }
    static func run(_ t:BackendDomainTestSupport)throws {
        let input = try eligible(t), original = input.world, club = try target(input), name = club["name"]!.string!, clubKey = club["club_key"]!
        try t.test("031 application creates offer without appointing then decline rejects stale reply") {
            let offered = try apply(t,input,.applyJob(clubName:name)), offer = offered.state.world.state["living"]!["job_search"]!["offer"]!, id = offer["offer_id"]!.string!
            try t.check(offer["club_name"] == .string(name),"actual job offer targets requested playable club")
            try t.check(offered.state.world.state["human_club_key"] == original.state["human_club_key"],"application is not appointment")
            let declined = try apply(t,offered.state,.respondJobOffer(id:id,accept:false))
            try t.check(declined.state.world.state["living"]?["job_search"]?["offer"] == .null,"declined offer consumed")
            try t.check(declined.state.world.state["human_club_key"] == original.state["human_club_key"],"decline preserves managed club")
            try t.expect(L.Failure.business("That job offer is no longer available."),"stale offer") { _ = try apply(t,declined.state,.respondJobOffer(id:id,accept:true)) }
            try t.check(input.world == original,"job command caller unchanged")
        }
        try t.test("031 acceptance switches club finances roster board history and real announcement") {
            let offered = try apply(t,input,.applyJob(clubName:name)), id = offered.state.world.state["living"]!["job_search"]!["offer"]!["offer_id"]!.string!
            let accepted = try apply(t,offered.state,.respondJobOffer(id:id,accept:true)), w = accepted.state.world
            try t.check(w.state["human_club_key"] == clubKey && w.state["living"]?["manager"]?["club_name"] == .string(name),"actual appointment changes control")
            try t.check(accepted.careerMetadataChanges.clubName == name && accepted.careerMetadataChanges.season == nil,"explicit club metadata patch only")
            let announcement = w.state["living"]!["job_search"]!["appointment_announcement"]!
            try t.check(w.state["economy"]?["cash_minor_units"] == announcement["balance_minor_units"],"inherited balance matches real announcement")
            try t.check(w.state["economy"]?["wage_budget_minor_units"] == announcement["wage_budget_minor_units"],"inherited wage budget matches announcement")
            let beforeTarget = original.state["players"]!.array!.filter{$0["club_key"] == clubKey}.map{$0["player_key"]!}
            try t.check(w.state["players"]!.array!.filter{$0["club_key"] == clubKey}.map{$0["player_key"]!} == beforeTarget,"inherited squad identities restored without regeneration")
            try t.check(w.state["players"]!.array!.filter{$0["club_key"] == original.state["human_club_key"]}.allSatisfy{$0["squad_status"] == nil},"old controlled squad markers removed")
            try t.check(w.state["living"]?["board"]?["confidence"] == .integer(55) && w.state["living"]?["board"]?["dismissed"] == .bool(false),"new board appointment baseline")
            let history = w.state["living"]!["manager"]!["employment_history"]!.array!
            try t.check(history.last?["club_name"] == .string(name) && history.dropLast().last?["departure"] == .string("left"),"departure and new employment retained")
            try t.check(w.state["living"]?["unemployed_managers"]?.array?.contains{$0["previous_club_name"] == .string(name)} == true,"displaced AI manager retained")
            for field in ["pending_bids","free_agent_negotiations","incoming_offers"] { try t.check(w.state["economy"]?[field] == .array([]),"old club market context cleared: \(field)") }
            let appointmentID = announcement["appointment_id"]!.string!
            try t.expect(L.Failure.business("This appointment announcement is no longer current."),"wrong appointment ID") { _ = try apply(t,accepted.state,.acknowledgeAppointment(id:"stale")) }
            let ack = try apply(t,accepted.state,.acknowledgeAppointment(id:appointmentID))
            try t.check(ack.state.world.state["living"]?["job_search"]?["appointment_announcement"] == .null,"exact announcement acknowledged")
            try t.check(ack.state.world.state["human_club_key"] == clubKey,"ack does not appoint twice")
        }
        try t.test("031 recent employer rejects application without creating offer") {
            let season = original.state["calendar"]!["season"]!
            let w = try t.patch(original,["living","manager","employment_history"],.array([.object(["club_name":.string(name),"from_season":season,"to_season":season,"departure":.string("left")])]))
            let rejected = try apply(t,t.living(w),.applyJob(clubName:name))
            try t.check(rejected.state.world.state["living"]?["job_search"]?["offer"] == .null,"two-season cooling period")
            try t.check(rejected.state.world.state["living"]?["job_search"]?["last_outcome"] == .string("\(name) are not interested."),"actual rejection outcome")
            try t.check(rejected.state.world.state["human_club_key"] == original.state["human_club_key"],"rejected application no switch")
        }
        try t.test("031 unsolicited approach accepts actual pending item and duplicate accept fails") {
            let approach:V = .object(["approach_id":.string("derived-approach"),"club_name":.string(name),"status":.string("pending")])
            let w = try t.patch(unemployed(t).world,["living","job_search","approaches"],.array([approach]))
            let accepted = try apply(t,t.living(w),.respondApproach(idOrClubName:"derived-approach",accept:true))
            try t.check(accepted.state.world.state["human_club_key"] == clubKey,"approach appoints target")
            try t.check(accepted.state.world.state["living"]?["job_search"]?["approaches"]?.array?.first?["status"] == .string("accepted"),"approach status retained")
            try t.expect(L.Failure.business("That approach is no longer available."),"duplicate approach") { _ = try apply(t,accepted.state,.respondApproach(idOrClubName:"derived-approach",accept:true)) }
        }
        try t.test("031 unemployed recovery application appointments preserve nil metadata semantics") {
            let jobless = try unemployed(t), before = jobless.world
            let offered = try apply(t,jobless,.applyJob(clubName:name)), id = offered.state.world.state["living"]!["job_search"]!["offer"]!["offer_id"]!.string!
            try t.check(offered.careerMetadataChanges.clubName == nil,"unemployed offer does not clear stored club metadata")
            try t.check(offered.state.world.state["living"]?["manager"]?["status"] == .string("unemployed"),"offer not premature reemployment")
            let employed = try apply(t,offered.state,.respondJobOffer(id:id,accept:true))
            try t.check(employed.state.world.state["living"]?["manager"]?["status"] == .string("employed"),"accepted recovery job")
            try t.check(employed.state.world.state["living"]?["job_search"]?["recovery_club_name"] == .null,"recovery target cleared after appointment")
            try t.check(jobless.world == before,"recovery caller unchanged")
        }
        try progression(t)
        try academyAndStadium(t)
    }
    static func progression(_ t:BackendDomainTestSupport)throws {
        try t.test("031 unemployed advance actually plays earliest league date and increments clocks once") {
            let state = try unemployed(t), before = state.world
            let names = Set(before.state["divisions"]!.array!.map{$0["name"]!.string!})
            let league = before.state["fixtures"]!.array!.filter{names.contains($0["competition"]!.string!) && $0["home_goals"] == .null}
            let earliest = league.map{$0["date"]!.string!}.min()!, affected = league.filter{$0["date"] == .string(earliest)}
            let advanced = try apply(t,state,.advanceUnemployedWeek), w = advanced.state.world
            try t.check(!affected.isEmpty,"actual scheduled league inputs")
            let played = w.state["fixtures"]!.array!.filter{$0["date"] == .string(earliest) && names.contains($0["competition"]!.string!)}
            try t.check(played.count == affected.count && played.allSatisfy{$0["home_goals"]?.integer != nil},"whole earliest league day computed")
            try t.check(w.state["calendar"]?["week"]!.integer! == before.state["calendar"]!["week"]!.integer!+1,"one game week")
            try t.check(w.state["calendar"]?["tick"]!.integer! == before.state["calendar"]!["tick"]!.integer!+1,"one calendar tick")
            try t.check(w.state["living"]?["manager"]?["status"] == .string("unemployed") && advanced.careerMetadataChanges.clubName == nil,"no involuntary appointment/metadata clearing")
            try t.check(state.world == before,"league compute caller immutable")
        }
        try t.test("031 positive preseason five weeks emits own retirement news then opens friendlies") {
            var w = try t.normal()
            w = try t.patch(w,["calendar","stage"],.string("preseason-weeks")); w = try t.patch(w,["calendar","close_season_week"],.integer(0))
            let human = w.state["human_club_key"]!, players = w.state["players"]!.array!, own = players.firstIndex{$0["club_key"] == human}!, other = players.firstIndex{$0["club_key"] != human}!
            // Derive precise retirement candidates, not precomputed future world outputs.
            w = try t.edit(w) { root in
                var updated = players
                for i in updated.indices {
                    var player = updated[i].object!
                    player["age"] = .integer(i == own || i == other ? 37:25)
                    updated[i] = .object(player)
                }
                root["players"] = .array(updated)
            }
            var state = try t.living(w)
            let first = try apply(t,state,.advancePreseasonWeek); state = first.state
            try t.check(state.world.state["living"]?["retirement_news"]?["players"] == .array([players[own]["name"]!]),"week one own retirement only")
            try t.check(state.world.state["calendar"]?["close_season_week"] == .integer(1),"preseason week one")
            let second = try apply(t,state,.advancePreseasonWeek); state = second.state
            try t.check(state.world.state["living"]?["retirement_news"] == nil,"retirement bulletin not repeated")
            for _ in 0..<3 { state = try apply(t,state,.advancePreseasonWeek).state }
            try t.check(state.world.state["calendar"]?["stage"] == .string("pre-season") && state.world.state["calendar"]?["close_season_week"] == .integer(0),"fifth week returns to friendly programme")
            try t.check(state.world.state["economy"]?["market_tick"]!.integer! == w.state["economy"]!["market_tick"]!.integer!+5,"five actual financial ticks")
            try t.check(first.careerMetadataChanges.season == nil && first.careerMetadataChanges.gameWeek == nil,"no annual rollover metadata invented")
        }
    }
    static func academyAndStadium(_ t:BackendDomainTestSupport)throws {
        let state = try t.living(t.normal())
        try t.test("031 reviewed trial retained once then signed with unique reserve youth contract") {
            let added = try apply(t,state,.addTrialist(position:"Centre back",trialMatches:2)), index = added.state.world.state["living"]!["youth"]!["trialists"]!.array!.count-1
            var reviewed = LocalLivingCareer(world:added.state.world,catalogue:t.catalogue)
            try reviewed.advanceTrialistsAfterMatch()
            let w = try reviewed.snapshot()
            let trial = w.state["living"]!["youth"]!["trialists"]!.array![index], key = trial["trialist_key"]!.string!, input = try t.living(w)
            let retained = try apply(t,input,.retainTrialist(key:key))
            try t.check(retained.state.world.state["living"]?["youth"]?["trialists"]?.array?[index]["review_pending"] == .bool(false),"retain clears decision flag")
            try t.expect(L.Failure.business("That trialist does not have a pending review."),"duplicate retain") { _ = try apply(t,retained.state,.retainTrialist(key:key)) }
            var secondMatch = LocalLivingCareer(world:retained.state.world,catalogue:t.catalogue)
            try secondMatch.advanceTrialistsAfterMatch()
            let ready = try t.living(secondMatch.snapshot())
            try t.check(ready.world.state["living"]?["youth"]?["trialists"]?.array?[index]["trial_matches_remaining"] == .integer(0),"two real trial advancements exhausted trial")
            try t.expect(L.Failure.business("The trial has ended. Sign the player as a youth or release them."),"ended trial cannot be retained") { _ = try apply(t,ready,.retainTrialist(key:key)) }
            let signed = try apply(t,ready,.signTrialist(key:key)), before = Set(ready.world.state["players"]!.array!.map{$0["player_key"]!.integer!}), after = signed.state.world.state["players"]!.array!, new = after.filter{!before.contains($0["player_key"]!.integer!)}
            try t.check(new.count == 1 && new[0]["name"] == trial["name"],"actual trialist becomes one new player")
            try t.check(new[0]["squad_status"] == .string("reserve") && new[0]["contract"]?["youth_contract"] == .bool(true),"registered reserve youth")
            try t.check(new[0]["contract"]?["weekly_wage_minor_units"] == .integer(25000),"flat youth wage")
            try t.check(new[0]["trialist_key"] == nil && new[0]["review_pending"] == nil,"private trial state not retained as player fields")
            try t.check(Set(after.map{$0["player_key"]!.integer!}).count == after.count,"academy key collision avoided")
            try t.check(signed.state.world.state["economy"]?["cash_minor_units"] == ready.world.state["economy"]?["cash_minor_units"],"youth signing has no invented fee")
        }
        try t.test("031 development command preserves player attributes and explicit plan traversal") {
            let p = state.world.state["players"]!.array!.first{$0["club_key"] == state.world.state["human_club_key"] && $0["age"]!.integer! <= 23}!, key = Int(p["player_key"]!.integer!), role = p["position"]!.string!
            let saved = try apply(t,state,.setDevelopmentPlan(playerKey:key,position:role,minutesGoal:900)), planKey = "\(state.world.state["human_club_key"]!.integer!)-\(key)"
            try t.check(saved.state.planOrder == [planKey],"new plan appended exactly once")
            let plan = saved.state.world.state["living"]!["development_plans"]![planKey]!
            try t.check(plan["minutes_goal"] == .integer(900) && plan["minutes"] == .integer(0),"plan goal recorded without fake minutes")
            let revised = try apply(t,saved.state,.setDevelopmentPlan(playerKey:key,position:role,minutesGoal:1200))
            try t.check(revised.state.planOrder == [planKey],"revision does not duplicate plan key")
            try t.check(revised.state.world.state["players"] == state.world.state["players"],"saving plan does not grow ability")
            try t.check(revised.state.world.state["calendar"] == state.world.state["calendar"],"saving plan does not simulate matches")
        }
        try t.test("031 stadium commitment spends once and rejects second overlapping project") {
            let w = try t.patch(state.world,["economy","cash_minor_units"],.integer(50_000_000_000))
            let capacity = Int(w.state["living"]!["stadium"]!["capacity"]!.integer!), before = w
            let result = try apply(t,t.living(w),.requestStadium(capacity:capacity+1000)), project = result.state.world.state["living"]!["stadium"]!["project"]!
            try t.check(project["target_capacity"] == .integer(Int64(capacity+1000)),"requested capacity committed")
            let entry = result.state.world.state["economy"]!["ledger"]!.array!.last!
            try t.check(entry["category"] == .string("stadium-commitment") && entry["amount_minor_units"]!.integer! < 0,"real negative commitment ledger")
            try t.check(result.state.world.state["economy"]?["cash_minor_units"]!.integer! == before.state["economy"]!["cash_minor_units"]!.integer!+entry["amount_minor_units"]!.integer!,"cash reconciles ledger")
            try t.expect(L.Failure.business("That stadium project cannot be approved."),"overlapping commitment") { _ = try apply(t,result.state,.requestStadium(capacity:capacity+2000)) }
            try t.check(w == before,"stadium input unchanged")
        }
    }
}
