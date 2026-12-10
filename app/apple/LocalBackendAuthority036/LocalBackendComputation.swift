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
        if case let .acknowledgePresentation(action)=d.request {
            guard let source,let current,let match,current.record == source,current.descriptor.context == d.context else{throw LocalBackendFailure.invalidEvidence}
            return try acknowledgePresentation(source:presentationSource(current),action:action,match:presentationSource(match),weekly:weekly.map(presentationSource))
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
        case .adoptLegacy,.legacyContinuation,.acknowledgePresentation:throw LocalBackendFailure.invalidRequest // handled without ordinary game recomputation above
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
            guard let match,let weekly else{throw LocalBackendFailure.unavailable}
            if !["weekly","decision"].contains(current.descriptor.request.family) {
                try requireFinancialAcknowledgement(presentationSource(current),match:presentationSource(match),weekly:presentationSource(weekly))
            }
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
    /// Computational projections of already authenticated sources, NOT owned-proof constructors.
    typealias PresentationSource = (record:LocalCareerRecord,reference:LocalCareerReference,descriptor:LocalBackendDescriptor,outcome:LocalBackendOutcome,command:LocalPendingCommand,accountKey:String,genesisID:String)
    static func presentationSource(_ proof:SQLiteOwnedBackendOperation)->PresentationSource {
        (proof.record,proof.reference,proof.descriptor,proof.outcome,proof.command,proof.accountKey,proof.genesisID)
    }
    private static func active(_ source:PresentationSource,_ key:String)->V {
        let value=source.outcome.value[key]!
        return value == .string("self") ? source.reference.json:value
    }
    /// Exact phase-only successor. No reopen, ensure, settlement, season work or proof minting.
    static func acknowledgePresentation(source:PresentationSource,action:LocalBackendPresentationAcknowledgement,match:PresentationSource,weekly:PresentationSource?)throws->Result {
        guard !LocalLegacyContinuation.isBridgeFamily(source.descriptor.request.family),
              match.descriptor.request.family == "match",match.outcome.value["family"] == .string("match"),
              source.record.careerID == match.record.careerID,source.reference.careerID == source.record.careerID,
              match.reference.careerID == source.record.careerID,source.accountKey == match.accountKey,source.genesisID == match.genesisID,
              source.descriptor.context == match.descriptor.context,source.reference.revision>=match.reference.revision,
              active(source,"active_match") == match.reference.json else{throw LocalBackendFailure.invalidEvidence}
        _=try LocalOwnedMatchSummary.validateMatch(record:match.record,outcome:match.outcome)
        let matchID:String,weeklyID:V,mode:String
        switch action {
        case let .weekly(requestedMatch,requestedWeekly):
            guard let weekly,source.record.continuation == .weeklyPresentation,let payload=source.record.weekly,
                  requestedMatch == match.descriptor.operationID,requestedWeekly == weekly.descriptor.operationID,
                  match.reference.blobKey == requestedMatch,weekly.reference.blobKey == requestedWeekly,
                  match.outcome.value["season_advanced"] == .bool(false),
                  weekly.record.careerID == source.record.careerID,weekly.reference.careerID == source.record.careerID,
                  weekly.accountKey == source.accountKey,weekly.genesisID == source.genesisID,weekly.descriptor.context == source.descriptor.context,
                  weekly.reference.revision>match.reference.revision,weekly.reference.revision<=source.reference.revision,
                  weekly.descriptor.request.family == "weekly",weekly.outcome.value["family"] == .string("weekly"),
                  case let .weekly(originalMatch)=weekly.descriptor.request,originalMatch == requestedMatch,
                  weekly.outcome.value["source_match"] == .string(requestedMatch),
                  active(weekly,"active_match") == match.reference.json,active(source,"active_weekly") == weekly.reference.json,
                  let originalPayload=weekly.record.weekly else{throw LocalBackendFailure.invalidEvidence}
            let identity=match.outcome.value["report_identity"]!,index=try LocalOwnedMatchSummary.integer(identity["fixture_index"],-4)
            guard let slot=Int(exactly:index),try LocalOwnedMatchSummary.identity(report:LocalOwnedMatchSummary.retained(source.record,slot),home:identity["home_club_key"]!,away:identity["away_club_key"]!) == identity,
                  try LocalWeeklyIntervalComputation.projectLedger(world:weekly.record.world,originalMatchWorld:match.record.world,sourceMatchOperationID:requestedMatch) == weekly.outcome.value["detail"],
                  try LocalStoreCodec.bytes(payload,maximumBytes:LocalCareerRecord.detailLimit) == LocalStoreCodec.bytes(originalPayload,maximumBytes:LocalCareerRecord.detailLimit)else{throw LocalBackendFailure.invalidEvidence}
            try LocalIntervalEffectSupport.decisionContext(source.record.world,weekly.record.world)
            matchID=requestedMatch;weeklyID = .string(requestedWeekly);mode="weekly"
        case let .seasonAdvancedMatch(requestedMatch):
            guard source.record.continuation == .matchPresentation,source.record.weekly == nil,weekly == nil,
                  requestedMatch == match.descriptor.operationID,match.reference.blobKey == requestedMatch,
                  match.outcome.value["season_advanced"] == .bool(true),active(source,"active_weekly") == .null,
                  match.record.report?["season_advanced"] == .bool(true),match.record.report?["season_completed"] == .bool(true),
                  match.record.report?["season_finance"]?.object != nil,let compact=source.record.compact,
                  LocalIntervalEffectSupport.sameInterval(source.record.world,match.record.world,includeMarket:true)else{throw LocalBackendFailure.invalidEvidence}
            let identity=match.outcome.value["report_identity"]!
            guard try LocalOwnedMatchSummary.identity(report:compact,home:identity["home_club_key"]!,away:identity["away_club_key"]!) == identity else{throw LocalBackendFailure.invalidEvidence}
            matchID=requestedMatch;weeklyID = .null;mode="season-advanced-match"
        }
        let old=source.record,phase:LocalCareerContinuation=try LocalContinuationRules.requiresChoices(old.world) ? .requiredChoices:.office
        let record=try LocalCareerRecord(careerID:old.careerID,name:old.name,world:old.world,selection:old.selection,report:old.report,compact:old.compact,weekly:old.weekly,continuation:phase)
        let detail:V = .object(["acknowledgement_version":.integer(1),"mode":.string(mode),"continuation":.string(phase.rawValue)])
        let outcome=try LocalBackendOutcome(.object(["family":.string("presentation-acknowledgement"),"fixture_index":.null,"report_identity":.null,"source_match":.string(matchID),"source_weekly":weeklyID,"season_advanced":.bool(false),"detail":detail,"active_match":match.reference.json,"active_weekly":weekly.map{$0.reference.json} ?? .null]))
        return Result(record:record,outcome:outcome)
    }
    /// ONLY immediate original WEEKLY -> validated normal ACK qualifies, never saved/history provenance.
    static func requireFinancialAcknowledgement(_ acknowledgement:PresentationSource,match:PresentationSource,weekly:PresentationSource)throws {
        guard case let .acknowledgePresentation(action)=acknowledgement.descriptor.request,
              case .weekly=action,acknowledgement.command.source == weekly.reference,
              acknowledgement.accountKey == weekly.accountKey,acknowledgement.genesisID == weekly.genesisID,
              acknowledgement.descriptor.context == weekly.descriptor.context,acknowledgement.reference.revision>weekly.reference.revision,
              weekly.record.continuation == .weeklyPresentation else{throw LocalBackendFailure.unavailable}
        let expected=try acknowledgePresentation(source:weekly,action:action,match:match,weekly:weekly)
        guard try LocalStoreCodec.bytes(acknowledgement.record.json,maximumBytes:LocalSQLiteGameStore.blobLimit) == LocalStoreCodec.bytes(expected.record.json,maximumBytes:LocalSQLiteGameStore.blobLimit),
              acknowledgement.outcome.value == expected.outcome.value else{throw LocalBackendFailure.invalidEvidence}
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
