import Foundation

/// Real pure domain calls; the store supplies owned sources, never caller-provided worlds.
internal enum LocalBackendComputation {
    typealias V=LocalJSONValue
    struct Result {let record:LocalCareerRecord;let outcome:LocalBackendOutcome}
    static func descriptor(operationID:String,request:LocalBackendRequest,context:LocalBackendRuleContext,source:LocalCareerRecord?)throws->LocalBackendDescriptor {
        _=try LocalBackendOperationCodec.operationParts(operationID)
        guard (source == nil) == (request.creationArguments != nil)else{throw LocalBackendFailure.invalidEvidence}
        let world=source?.world
        return try LocalBackendDescriptor(operationID:operationID,request:request,context:context,sourceWorldHash:world.map{try LocalBackendSnapshotAdapter.hash($0)},cupOrder:LocalBackendSnapshotAdapter.order(world?.state["cups"]),europeanOrder:LocalBackendSnapshotAdapter.order(world?.state["european_competitions"]),planOrder:LocalBackendSnapshotAdapter.order(world?.state["living"]?["development_plans"]),rejectedOfferOrder:LocalBackendSnapshotAdapter.order(world?.state["economy"]?["rejected_offers"]))
    }
    static func compute(careerID:String,descriptor d:LocalBackendDescriptor,source:LocalCareerRecord?,current:SQLiteOwnedBackendOperation?,match:SQLiteOwnedBackendOperation?,weekly:SQLiteOwnedBackendOperation?,factory:LocalWorldFactory,catalogue:LocalCountryCatalogue)throws->Result {
        if let source {
            guard source.careerID == careerID,d.sourceWorldHash == (try LocalBackendSnapshotAdapter.hash(source.world)) else{throw LocalBackendFailure.invalidEvidence}
            let expected=try descriptor(operationID:d.operationID,request:d.request,context:d.context,source:source)
            guard try LocalBackendOperationCodec.descriptor(expected) == LocalBackendOperationCodec.descriptor(d) else{throw LocalBackendFailure.invalidEvidence}
        }else{guard d.sourceWorldHash == nil,d.request.creationArguments != nil else{throw LocalBackendFailure.invalidEvidence}}
        if case let .adoptLegacy(reference)=d.request {
            guard let source,current == nil,match == nil,weekly == nil else{throw LocalBackendFailure.invalidEvidence}
            let detail=try LocalLegacyContinuation.adoptionDetail(record:source,reference:reference,context:d.context)
            let outcome=try LocalBackendOutcome(.object(["family":.string("legacy-adoption"),"fixture_index":.null,"report_identity":.null,"source_match":.null,"source_weekly":.null,"season_advanced":.bool(false),"detail":detail,"active_match":.null,"active_weekly":.null]))
            return Result(record:source,outcome:outcome)
        }
        try LocalLegacyContinuation.requireOrdinaryAdmission(request:d.request,record:source,currentFamily:current?.descriptor.request.family)
        if case let .legacyContinuation(action)=d.request {
            guard let source,let current,LocalLegacyContinuation.isBridgeFamily(current.descriptor.request.family),current.record == source else{throw LocalBackendFailure.invalidEvidence}
            let result=try LocalLegacyContinuation.apply(record:source,action:action,catalogue:catalogue)
            let detail=try LocalLegacyContinuation.bridgeDetail(source:current.reference,action:action,effect:result.effect)
            let outcome=try LocalBackendOutcome(.object(["family":.string("legacy-continuation"),"fixture_index":.null,"report_identity":.null,"source_match":.null,"source_weekly":.null,"season_advanced":.bool(false),"detail":detail,"active_match":.null,"active_weekly":.null]))
            return Result(record:result.record,outcome:outcome)
        }
        try LocalBackendProgressionAdmission.require(request:d.request,currentRecord:source,activeMatch:match.map{LocalBackendProgressionAdmission.projection($0)},activeWeekly:weekly.map{LocalBackendProgressionAdmission.projection($0)})
        var world:LocalWorldState
        var name=source?.name ?? "",selection=source?.selection,report=source?.report,compact=source?.compact,finance=source?.weekly,continuation=source?.continuation ?? .office
        if let source{world=source.world}else{
            guard let creation=d.request.creationArguments else{throw LocalBackendFailure.invalidRequest}
            if case .createNamed=d.request {try LocalBackendCreationArguments.validateNamedLabels(careerName:creation.careerName,clubName:creation.clubName)}
            try creation.validateCountry(catalogue)
            world=try factory.create(baseSeed:creation.seed,humanClubName:creation.clubName,country:creation.country)
            name=creation.careerName
        }
        var detail:V = .object([:]),identity:V = .null,index:V = .null,sourceMatch:V = .null,sourceWeekly:V = .null,advanced=false
        var activeMatch=current?.outcome.value["active_match"] ?? .null,activeWeekly=current?.outcome.value["active_weekly"] ?? .null
        // Resolve predecessor self markers to the authenticated predecessor reference before carry-forward.
        if activeMatch == .string("self"){guard let current else{throw LocalBackendFailure.invalidEvidence};activeMatch=current.reference.json}
        if activeWeekly == .string("self"){guard let current else{throw LocalBackendFailure.invalidEvidence};activeWeekly=current.reference.json}
        if case let .manualSave(slotName,savedAt)=d.request {
            guard let source,current?.record == source else{throw LocalBackendFailure.invalidEvidence}
            let outcome=try LocalBackendOutcome(.object(["family":.string("manual-save"),"fixture_index":.null,"report_identity":.null,"source_match":.null,"source_weekly":.null,"season_advanced":.bool(false),"detail":try LocalNamedManualSaves.detail(name:slotName,savedAt:savedAt),"active_match":activeMatch,"active_weekly":activeWeekly]))
            // Preserve the entire source record; do not reopen/ensure or derive a new continuation.
            return Result(record:source,outcome:outcome)
        }
        func european()throws->LocalEuropeanCompetitionState{try LocalEuropeanCompetitionState(world:world,competitionOrder:d.europeanOrder)}
        func economy()throws->LocalEconomyCommandState{try LocalEconomyCommandState(world:world,rejectedOfferOrder:d.rejectedOfferOrder)}
        func verifyMatch(_ id:String)throws->SQLiteOwnedBackendOperation {
            guard let match,match.descriptor.operationID == id,match.record.careerID == careerID,activeMatch == match.reference.json else{throw LocalBackendFailure.invalidEvidence}
            _=try LocalOwnedMatchSummary.validateMatch(match)
            if match.outcome.value["season_advanced"] == .bool(true){throw LocalBackendFailure.alreadySettled}
            let effect=match.outcome.value["report_identity"]!,slot=try LocalOwnedMatchSummary.integer(effect["fixture_index"],-4)
            guard let i=Int(exactly:slot),try LocalOwnedMatchSummary.identity(report:LocalOwnedMatchSummary.retained(try LocalCareerRecord(careerID:careerID,name:name,world:world),i),home:effect["home_club_key"]!,away:effect["away_club_key"]!) == effect else{throw LocalBackendFailure.invalidEvidence}
            return match
        }
        func verifyWeekly(_ id:String,_ matchID:String)throws->SQLiteOwnedBackendOperation {
            let original=try verifyMatch(matchID)
            guard let weekly,weekly.record.careerID == careerID,weekly.descriptor.operationID == id,weekly.descriptor.request.family == "weekly",weekly.outcome.value["source_match"] == .string(matchID),activeWeekly == weekly.reference.json else{throw LocalBackendFailure.invalidEvidence}
            _=try LocalWeeklyIntervalComputation.projectLedger(world:weekly.record.world,originalMatchWorld:original.record.world,sourceMatchOperationID:matchID)
            try LocalIntervalEffectSupport.decisionContext(world,weekly.record.world)
            return weekly
        }
        switch d.request {
        case .create,.createNamed:guard source == nil,current == nil else{throw LocalBackendFailure.invalidRequest};activeMatch = .null;activeWeekly = .null
        case .adoptLegacy,.legacyContinuation:throw LocalBackendFailure.invalidRequest // handled without ordinary game recomputation above
        case .manualSave:throw LocalBackendFailure.invalidRequest // handled without game computation above
        case .save:guard source != nil else{throw LocalBackendFailure.invalidRequest}
        case let .match(fixtureIndex,s,mode):
            let result=try LocalManagedMatchComputation.play(state:european(),cupOrder:d.cupOrder,planOrder:d.planOrder,fixtureIndex:fixtureIndex,selection:s,mode:mode,catalogue:catalogue)
            world=result.state.world;report=result.report;compact=result.compact;selection=LocalBackendOperationCodec.selection(s);finance=nil;continuation = .matchPresentation
            advanced=result.metadata.season != nil;index = .integer(Int64(fixtureIndex))
            identity=try LocalOwnedMatchSummary.identity(report:result.compact,home:result.fixture["home_club_key"]!,away:result.fixture["away_club_key"]!)
            detail = .object(["game_week":.integer(Int64(result.metadata.gameWeek)),"season":result.metadata.season.map{.integer(Int64($0))} ?? .null])
            activeMatch = .string("self");activeWeekly = .null
        case let .economy(command):world=try LocalEconomyCommands.apply(state:economy(),command:command).world;continuation = .office
        case let .living(command):
            let result=try LocalLivingCommands.apply(state:LocalLivingCommandState(european:european(),cupOrder:d.cupOrder,planOrder:d.planOrder),command:command,catalogue:catalogue)
            world=result.state.world;continuation = .office
            detail = .object(["club_name":result.careerMetadataChanges.clubName.map(V.string) ?? .null,"season":result.careerMetadataChanges.season.map{.integer(Int64($0))} ?? .null,"game_week":result.careerMetadataChanges.gameWeek.map{.integer(Int64($0))} ?? .null])
        case let .live(fixtureIndex,command):
            // This world comes from the authenticated stored snapshot/reopen boundary, not a raw caller map.
            let management=try LocalLiveMatchManagementSupport.report(world,fixtureIndex:fixtureIndex)["live_management"]
            let engineNameOrder=try LocalBackendSnapshotAdapter.order(management?["engine_names"])
            let result=try LocalLiveMatchManagement.update(state:LocalPlayerDevelopmentPlanState(world:world,planOrder:d.planOrder),engineNameOrder:engineNameOrder,fixtureIndex:fixtureIndex,command:command)
            world=result.state.world;detail=result.presentation;index = .integer(Int64(fixtureIndex));continuation = .matchPresentation
            compact=try LocalOwnedMatchSummary.retained(try LocalCareerRecord(careerID:careerID,name:name,world:world),fixtureIndex)
        case .completeSeason:
            guard let season=world.state["calendar"]?["season"]?.integer,let n=Int(exactly:season)else{throw LocalBackendFailure.invalidEvidence}
            let result=try LocalCompleteSeasonComputation.complete(state:european(),cupOrder:d.cupOrder,careerSeason:n)
            world=result.state.world;detail=result.summary;continuation = .office
        case let .weekly(id):
            let original=try verifyMatch(id)
            guard activeWeekly == .null else{throw LocalBackendFailure.alreadySettled}
            let result=try LocalWeeklyIntervalComputation.settle(current:world,originalMatchWorld:original.record.world,sourceMatchOperationID:id)
            world=result.world;finance=result.finance;detail=result.ledgerEffect;sourceMatch = .string(id);activeWeekly = .string("self");continuation = .weeklyPresentation
        case let .decision(matchID,weeklyID,decision):
            let settled=try verifyWeekly(weeklyID,matchID)
            let result=try LocalClubDecisionComputation.apply(state:economy(),settledIntervalWorld:settled.record.world,decision:decision,catalogue:catalogue)
            world=result.state.world;var effect=result.effect.object!;effect["source_match_operation_id"] = .string(matchID);effect["weekly_operation_id"] = .string(weeklyID);detail = .object(effect);sourceMatch = .string(matchID);sourceWeekly = .string(weeklyID)
            continuation=(effect["expired_contract_count"]?.integer ?? 0)>0 || (effect["pending_academy_review_count"]?.integer ?? 0)>0 ? .requiredChoices:.office
        case let .keepOffersOpen(keys):
            guard let current else{throw LocalBackendFailure.unavailable}
            if current.descriptor.request.family == "offer-review"{throw LocalBackendFailure.alreadyReviewed}
            guard ["weekly","decision"].contains(current.descriptor.request.family),let match,let weekly else{throw LocalBackendFailure.unavailable}
            _=try verifyWeekly(weekly.descriptor.operationID,match.descriptor.operationID)
            let before=world
            world=try LocalOfferReview.keepOpen(world:world,offerKeys:keys)
            detail=try offerReviewEffect(before:before,after:world,keys:keys,matchID:match.descriptor.operationID,weeklyID:weekly.descriptor.operationID);sourceMatch = .string(match.descriptor.operationID);sourceWeekly = .string(weekly.descriptor.operationID);continuation = .office
        }
        let published=try LocalBackendSnapshotAdapter.reopen(world)
        if let value=compact {compact=try V.decode(LocalBackendSnapshotAdapter.bytes(value,limit:LocalCareerRecord.compactLimit),maximumBytes:LocalCareerRecord.compactLimit)}
        // A carried binding is usable only in its actual original interval, never after calendar/market progression.
        if activeMatch != .null && activeMatch != .string("self") && d.request.family != "weekly" {
            guard let match else{throw LocalBackendFailure.invalidEvidence}
            let baseline=weekly?.record.world ?? match.record.world
            if !LocalIntervalEffectSupport.sameInterval(published,baseline,includeMarket:true) || published.state["living"]?["manager"]?["status"] != .string("employed") {
                activeMatch = .null;activeWeekly = .null
            }
        }
        let record=try LocalCareerRecord(careerID:careerID,name:name,world:published,selection:selection,report:report,compact:compact,weekly:finance,continuation:continuation)
        let outcome=try LocalBackendOutcome(.object(["family":.string(d.request.family),"fixture_index":index,"report_identity":identity,"source_match":sourceMatch,"source_weekly":sourceWeekly,"season_advanced":.bool(advanced),"detail":detail,"active_match":activeMatch,"active_weekly":activeWeekly]))
        // Normal reports must crosslink the actual published slot; final rollover has intentionally cleared it.
        if d.request.family == "match",!advanced,let i=index.integer,let compact {
            guard try LocalOwnedMatchSummary.identity(report:LocalOwnedMatchSummary.retained(record,Int(i)),home:identity["home_club_key"]!,away:identity["away_club_key"]!) == identity,
                  try LocalOwnedMatchSummary.identity(report:compact,home:identity["home_club_key"]!,away:identity["away_club_key"]!) == identity else{throw LocalBackendFailure.invalidEvidence}
        }
        return Result(record:record,outcome:outcome)
    }
    static func offerReviewEffect(before:LocalWorldState,after:LocalWorldState,keys:[String],matchID:String,weeklyID:String)throws->V {
        let expected=try LocalOfferReview.keepOpen(world:before,offerKeys:keys)
        guard expected == after,let offers=before.state["economy"]?["incoming_offers"]?.array,let closing=after.state["economy"]?["incoming_offers"]?.array,let clubs=before.state["clubs"]?.array else{throw LocalBackendFailure.invalidEvidence}
        let reviewed=try keys.map {key -> V in
            guard let row=offers.first(where:{$0["offer_key"] == .string(key)}),let buyer=row["club_key"]?.integer,let i=Int(exactly:buyer),clubs.indices.contains(i),let name=clubs[i]["name"]?.string else{throw LocalBackendFailure.invalidEvidence}
            return .object(["offer_key":.string(key),"selection_key":row["player_key"]!,"club_name":.string(name),"amount_minor_units":row["amount_minor_units"]!,"status":.string("pending"),"reviewed":.bool(true)])
        }
        return .object(["source_match_operation_id":.string(matchID),"weekly_operation_id":.string(weeklyID),"offer_keys":.array(keys.map(V.string)),"reviewed_offers":.array(reviewed),"pending_offer_count":.integer(Int64(closing.filter{$0["status"] == .string("pending")}.count)),"unreviewed_pending_offer_count":.integer(0)])
    }

}
