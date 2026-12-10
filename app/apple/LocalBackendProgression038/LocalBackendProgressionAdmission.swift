import Foundation

/// Read-only admission over projections already authenticated by S2; this is not an ownership proof factory.
internal enum LocalBackendProgressionAdmission {
    enum Failure:Error,Equatable {case priorCycleUnsettled,requiredDecisionsPending,invalidEvidence}
    typealias Interval = (record:LocalCareerRecord,outcome:LocalBackendOutcome,reference:LocalCareerReference,request:LocalBackendRequest)
    static func projection(_ proof:SQLiteOwnedBackendOperation)->Interval {
        (proof.record,proof.outcome,proof.reference,proof.descriptor.request)
    }
    static func progresses(_ request:LocalBackendRequest)->Bool {
        switch request {
        case .match,.completeSeason,.living(.advanceUnemployedWeek),.living(.advancePreseasonWeek),.economy(.marketTick):return true
        default:return false
        }
    }
    static func require(request:LocalBackendRequest,currentRecord:LocalCareerRecord?,activeMatch:Interval?,activeWeekly:Interval?)throws {
        guard progresses(request)else{return}
        do {try validate(currentRecord:currentRecord,activeMatch:activeMatch,activeWeekly:activeWeekly)}
        catch let failure as Failure {throw failure}
        catch {throw Failure.invalidEvidence}
    }
    private static func integer(_ value:LocalJSONValue?,minimum:Int64=0)throws->Int64 {
        guard let n=value?.integer,n>=minimum,n<=9_007_199_254_740_991 else{throw Failure.invalidEvidence};return n
    }
    private static func validate(currentRecord:LocalCareerRecord?,activeMatch:Interval?,activeWeekly:Interval?)throws {
        guard let currentRecord,let calendar=currentRecord.world.state["calendar"]?.object else{throw Failure.invalidEvidence}
        let world=currentRecord.world
        _=try integer(world.state["human_club_key"])
        for field in ["tick","contract_tick"]{_=try integer(calendar[field])}
        _=try integer(calendar["season"],minimum:1)
        guard let stage=calendar["stage"]?.string,!stage.isEmpty,stage.utf8.count<=100 else{throw Failure.invalidEvidence}
        guard activeMatch != nil || activeWeekly == nil else{throw Failure.invalidEvidence}
        let living=world.state["living"]
        if living == nil || living == .null {
            // Actual fresh WorldFactory state has no Living yet. Do not force a fake ensure or review its opening offer.
            guard activeMatch == nil,activeWeekly == nil else{throw Failure.invalidEvidence};return
        }
        guard living?.object != nil,let manager=living?["manager"]?.object,let status=manager["status"]?.string,!status.isEmpty,status.utf8.count<=100 else{throw Failure.invalidEvidence}
        // The source domain keeps its own employment/fixture admission. There is no human weekly debt for an unmanaged route.
        guard status == "employed"else{return}
        guard let original=activeMatch else {
            // Authenticated V2 absence is initial/context-transition state, preserved by nonprogressing successors.
            // Never guess a missing financial operation from mutable reports or a continuation label.
            return
        }
        try LocalIntervalEffectSupport.assertIntervalWorld(world)
        guard original.request.family == "match",original.outcome.value["family"] == .string("match"),original.record.careerID == currentRecord.careerID,original.reference.careerID == currentRecord.careerID else{throw Failure.invalidEvidence}
        _=try LocalOwnedMatchSummary.validateMatch(record:original.record,outcome:original.outcome)
        let identity=original.outcome.value["report_identity"]!
        if original.outcome.value["season_advanced"] == .bool(true) {
            //032 already financed and rolled over. Its independent compact is authoritative after world report cleanup.
            guard activeWeekly == nil else{throw Failure.invalidEvidence}
            guard LocalIntervalEffectSupport.sameInterval(world,original.record.world,includeMarket:true)else{throw Failure.priorCycleUnsettled}
        }else{
            guard LocalIntervalEffectSupport.sameInterval(world,original.record.world,includeMarket:false)else{throw Failure.priorCycleUnsettled}
            let raw=try LocalOwnedMatchSummary.integer(identity["fixture_index"],-4)
            guard let index=Int(exactly:raw),try LocalOwnedMatchSummary.identity(report:LocalOwnedMatchSummary.retained(currentRecord,index),home:identity["home_club_key"]!,away:identity["away_club_key"]!) == identity else{throw Failure.invalidEvidence}
            guard let settled=activeWeekly else{throw Failure.priorCycleUnsettled}
            guard settled.request.family == "weekly",settled.outcome.value["family"] == .string("weekly"),settled.record.careerID == currentRecord.careerID,settled.reference.careerID == currentRecord.careerID,settled.reference.revision>original.reference.revision,
                  case let .weekly(sourceMatch)=settled.request,sourceMatch == original.reference.blobKey,settled.outcome.value["source_match"] == .string(original.reference.blobKey)else{throw Failure.invalidEvidence}
            let effect=try LocalWeeklyIntervalComputation.projectLedger(world:settled.record.world,originalMatchWorld:original.record.world,sourceMatchOperationID:original.reference.blobKey)
            guard effect == settled.outcome.value["detail"]else{throw Failure.invalidEvidence}
            guard LocalIntervalEffectSupport.sameInterval(world,settled.record.world,includeMarket:true)else{throw Failure.priorCycleUnsettled}
        }
        if try pendingQueues(world){throw Failure.requiredDecisionsPending}
    }
    private static func pendingQueues(_ world:LocalWorldState)throws->Bool {
        guard let players=world.state["players"]?.array,let trials=world.state["living"]?["youth"]?["trialists"]?.array,let offers=world.state["economy"]?["incoming_offers"]?.array else{throw Failure.invalidEvidence}
        let human=try integer(world.state["human_club_key"]),tick=try integer(world.state["calendar"]?["contract_tick"])
        var pending=false
        for player in players {
            guard player.object != nil,let owner=player["club_key"]?.integer else{throw Failure.invalidEvidence}
            if owner != human{continue}
            let age=try integer(player["age"]),expiry=try integer(player["contract"]?["expires_tick"])
            if age>=18 && expiry<=tick{pending=true}
        }
        for trial in trials {
            guard trial.object != nil,case let .bool(review)?=trial["review_pending"]else{throw Failure.invalidEvidence}
            _=try integer(trial["trial_matches_remaining"]);_=try integer(trial["trial_matches_completed"])
            if review{pending=true}
        }
        var seen=Set<String>()
        for offer in offers {
            guard offer.object != nil,let key=offer["offer_key"]?.string,!key.isEmpty,key.utf8.count<=50,key.utf8.allSatisfy({(65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || [45,46,95].contains($0)}),seen.insert(key).inserted,let status=offer["status"]?.string,!status.isEmpty else{throw Failure.invalidEvidence}
            if let value=offer["reviewed"]{guard case .bool=value else{throw Failure.invalidEvidence}}
            _=try integer(offer["player_key"]);_=try integer(offer["club_key"]);_=try integer(offer["amount_minor_units"],minimum:1)
            if status == "pending" && offer["reviewed"] != .bool(true){pending=true}
        }
        return pending
    }
}
