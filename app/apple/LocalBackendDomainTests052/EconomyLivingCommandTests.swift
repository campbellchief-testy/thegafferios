import Foundation

enum EconomyLivingCommandTests {
    typealias V=DomainValue
    static func run(_ t:BackendDomainTestSupport)throws {
        typealias E=LocalEconomyCommands;typealias L=LocalLivingCommands
        // Real command normalization is future test INPUT preparation, not an expected formula.
        let prepared=try E.apply(state:t.economy(t.normal()),command:.removeShortlistPlayer(key:"absent-input-preparation"))
        let input=prepared.world,original=input
        let own=input.state["players"]!.array!.first{$0["club_key"]==input.state["human_club_key"] && ($0["age"]?.integer ?? 0)>=18}!
        let foreign=input.state["players"]!.array!.first{$0["club_key"] != input.state["human_club_key"] && ($0["age"]?.integer ?? 0)>=18}!
        let ownKey=Int(own["player_key"]!.integer!),foreignKey=Int(foreign["player_key"]!.integer!)
        try t.test("029 shortlist add duplicate remove preserves explicit selection") {
            let key="player-\(foreignKey)",added=try E.apply(state:prepared,command:.shortlistPlayer(key:key))
            try t.check(added.world.state["economy"]?["shortlist_keys"] == .array([.string(key)]),"one shortlist entry")
            let duplicate=try E.apply(state:added,command:.shortlistPlayer(key:key))
            try t.check(duplicate.world.state["economy"]?["shortlist_keys"] == .array([.string(key)]),"duplicate not appended")
            let removed=try E.apply(state:duplicate,command:.removeShortlistPlayer(key:key))
            try t.check(removed.world.state["economy"]?["shortlist_keys"] == .array([]),"explicit removal")
            try t.check(input==original,"shortlist caller immutable")
        }
        try t.test("029 listing and main reserve membership are explicit") {
            let listed=try E.apply(state:prepared,command:.listPlayer(playerKey:ownKey))
            try t.check(t.player(listed.world,ownKey)?["listed"] == .bool(true),"owned adult listed")
            let withdrawn=try E.apply(state:listed,command:.withdrawListing(playerKey:ownKey))
            try t.check(t.player(withdrawn.world,ownKey)?["listed"] == .bool(false),"listing withdrawn")
            let reserves=try E.apply(state:withdrawn,command:.moveToReserves(playerKey:ownKey))
            try t.check(t.player(reserves.world,ownKey)?["squad_status"] == .string("reserve"),"moved to reserves")
            let main=try E.apply(state:reserves,command:.moveToMainSquad(playerKey:ownKey))
            try t.check(t.player(main.world,ownKey)?["squad_status"] == .string("main"),"returned to main")
            try t.check(main.world.state["calendar"]==input.state["calendar"],"commands do not advance match calendar")
        }
        try t.test("029 foreign listing and zero allocation reject exactly") {
            try t.expect(E.Failure.business("Only your players can be listed."),"foreign listing"){_=try E.apply(state:prepared,command:.listPlayer(playerKey:foreignKey))}
            try t.expect(E.Failure.business("Choose a weekly wage-budget amount greater than zero."),"zero allocation"){_=try E.apply(state:prepared,command:.allocateBudget(direction:.transferToWage,weeklyAmount:0))}
            try t.check(input==original,"rejections publish no input mutation")
        }
        try t.test("029 ordered rejection history rejects duplicate sidecar") {
            let w=try t.patch(input,["economy","rejected_offers"],.object(["offer-A":.object([:])]))
            try t.expect(E.Failure.invalidArgument,"duplicate rejection order"){_=try LocalEconomyCommandState(world:w,rejectedOfferOrder:["offer-A","offer-A"])}
        }
        try t.test("029 Keep open changes only reviewed flags and duplicate keys are harmless") {
            let offers:V = .array([.object(["offer_key":.string("A"),"status":.string("pending"),"amount":.integer(123)]),.object(["offer_key":.string("B"),"status":.string("accepted"),"reviewed":.bool(false)])])
            let w=try t.patch(input,["economy","incoming_offers"],offers)
            let actual=try E.applyOfferReview(world:w,offerKeys:["A","A"]),expected=try t.patch(w,["economy","incoming_offers","0","reviewed"],.bool(true))
            try t.check(actual==expected,"exact flag-only world effect, no sale or reject")
            try t.check(try E.applyOfferReview(world:w,offerKeys:[])==w,"empty lower helper no-op")
            try t.check(w.state["economy"]?["incoming_offers"]==offers,"input flags unchanged")
        }
        try t.test("029 late review failure discards partial flag edits") {
            let w=try t.patch(input,["economy","incoming_offers"],.array([.object(["offer_key":.string("A"),"status":.string("pending")])]))
            try t.expect(E.Failure.business("One of these offers is no longer available. Refresh the offers before reviewing them."),"late review failure"){_=try E.applyOfferReview(world:w,offerKeys:["A","missing"])}
            try t.check(w.state["economy"]?["incoming_offers"]?.array?.first?["reviewed"]==nil,"partial local edit not published")
        }
        try t.test("029 expired release registers free agent without charging cash") {
            let row=input.state["players"]!.array!.firstIndex{$0["player_key"]==own["player_key"]}!
            let expired=try t.patch(input,["players",String(row),"contract","expires_tick"],input.state["calendar"]!["contract_tick"]!)
            let result=try E.applyContractDecision(state:t.economy(expired),decision:.releaseExpired(playerKey:ownKey))
            try t.check(t.player(result.world,ownKey)==nil,"expired senior removed")
            try t.check(result.world.state["economy"]?["free_agents"]?.array?.contains{$0["name"]==own["name"]}==true,"released player retained in free agents")
            try t.check(result.world.state["economy"]?["last_contract_outcome"]?["status"] == .string("released"),"source release outcome")
            try t.check(result.world.state["economy"]?["cash_minor_units"]==expired.state["economy"]?["cash_minor_units"],"expired release cash neutral")
        }
        try t.test("029 rejected renewals preserve terms until third expired rejection releases player") {
            let row=input.state["players"]!.array!.firstIndex{$0["player_key"]==own["player_key"]}!
            var expired=try t.patch(input,["players",String(row),"contract","expires_tick"],input.state["calendar"]!["contract_tick"]!)
            expired=try t.patch(expired,["players",String(row),"contract","renewal_attempts"],.integer(0))
            expired=try t.patch(expired,["players",String(row),"contract","renewal_status"],.string("pending"))
            let first=try E.applyContractDecision(state:t.economy(expired),decision:.renew(playerKey:ownKey,weeklyWage:0,years:1,signingFee:0))
            try t.check(first.world.state["economy"]?["last_contract_outcome"]?["status"] == .string("rejected"),"low offer is successful rejected outcome")
            try t.check(t.player(first.world,ownKey)?["contract"]?["weekly_wage_minor_units"]==own["contract"]?["weekly_wage_minor_units"],"rejection keeps existing wage")
            try t.check(t.player(first.world,ownKey)?["contract"]?["renewal_attempts"] == .integer(1),"one negotiation attempt recorded")
            let second=try E.applyContractDecision(state:first,decision:.renew(playerKey:ownKey,weeklyWage:0,years:1,signingFee:0))
            let final=try E.applyContractDecision(state:second,decision:.renew(playerKey:ownKey,weeklyWage:0,years:1,signingFee:0))
            try t.check(final.world.state["economy"]?["last_contract_outcome"]?["status"] == .string("failed") && t.player(final.world,ownKey)==nil,"third expired rejection releases")
            try t.check(final.world.state["economy"]?["cash_minor_units"]==expired.state["economy"]?["cash_minor_units"],"rejected fees not charged")
        }
        let living=try t.living(t.normal()),livingBefore=living.world
        try t.test("031 job interest changes flag without weekly advancement") {
            let stopped=try L.apply(state:living,command:.setJobInterest(consideringMoves:false),catalogue:t.catalogue)
            try t.check(stopped.state.world.state["living"]?["job_search"]?["not_considering_moves_season"] == .integer(1),"declined moves this season")
            let resumed=try L.apply(state:stopped.state,command:.setJobInterest(consideringMoves:true),catalogue:t.catalogue)
            try t.check(resumed.state.world.state["living"]?["job_search"]?["not_considering_moves_season"] == .null,"explicitly considering again")
            try t.check(resumed.careerMetadataChanges.season==nil && resumed.careerMetadataChanges.gameWeek==nil,"no invented season/week patch")
            try t.check(resumed.state.world.state["calendar"]==livingBefore.state["calendar"],"no calendar tick")
        }
        try t.test("031 employed and phase guards are not silent advances") {
            try t.expect(L.Failure.business("Only an unemployed manager can advance without a club fixture."),"employed skip"){_=try L.apply(state:living,command:.advanceUnemployedWeek,catalogue:t.catalogue)}
            try t.expect(L.Failure.business("The pre-season programme is not currently active."),"wrong preseason phase"){_=try L.apply(state:living,command:.advancePreseasonWeek,catalogue:t.catalogue)}
            try t.check(living.world==livingBefore,"failed advance caller unchanged")
        }
        try t.test("031 academy explicit add and release preserve other trialists") {
            let added=try L.apply(state:living,command:.addTrialist(position:"Centre back",trialMatches:2),catalogue:t.catalogue)
            let before=living.world.state["living"]!["youth"]!["trialists"]!.array!,after=added.state.world.state["living"]!["youth"]!["trialists"]!.array!
            try t.check(after.count==before.count+1 && Array(after.dropLast())==before,"only one trial appended")
            let trial=after.last!,key=trial["trialist_key"]!.string!
            try t.check(trial["trial_matches_remaining"] == .integer(2),"explicit trial length")
            try t.check(trial["review_pending"] == .bool(false),"new trial not falsely awaiting review")
            let released=try L.apply(state:added.state,command:.releaseTrialist(key:key),catalogue:t.catalogue)
            try t.check(released.state.world.state["living"]?["youth"]?["trialists"] == .array(before),"exact original trial list restored")
        }
        try t.test("031 trialist capacity and unreviewed signing have exact guards") {
            let added=try L.apply(state:living,command:.addTrialist(position:"Centre back",trialMatches:1),catalogue:t.catalogue)
            let sample=added.state.world.state["living"]!["youth"]!["trialists"]!.array!.last!,key=sample["trialist_key"]!.string!
            try t.expect(L.Failure.business("A trialist must complete a trial match before a youth contract can be offered."),"unreviewed signing"){_=try L.apply(state:added.state,command:.signTrialist(key:key),catalogue:t.catalogue)}
            let ten=(0..<10).map{i->V in var row=sample.object!;row["trialist_key"] = .string("derived-limit-\(i)");return .object(row)}
            let full=try t.patch(added.state.world,["living","youth","trialists"],.array(ten))
            try t.expect(L.Failure.business("The reserve squad may host no more than ten trialists at once."),"eleventh trial"){_=try L.apply(state:t.living(full),command:.addTrialist(position:"Centre back",trialMatches:1),catalogue:t.catalogue)}
            try t.check(full.state["living"]?["youth"]?["trialists"]?.array?.count==10,"capacity rejection preserves all ten")
        }
        try t.test("031 invalid academy request is typed and immutable") {
            try t.expect(L.Failure.business("Choose a valid position and a trial lasting between one and four matches."),"invalid trial"){_=try L.apply(state:living,command:.addTrialist(position:"Wizard",trialMatches:0),catalogue:t.catalogue)}
            try t.check(living.world==livingBefore,"bad trial caller unchanged")
        }
    }
}
