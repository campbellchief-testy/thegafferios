import Foundation

internal enum LocalLegacyContinuationAction {
    case settleWeekly,acknowledgeWeekly
    case resolve(LocalPendingClubDecision)
    case keepOffersOpen([String])
}
/// Explicit compatibility computation for the actual four-friendly V1 native writer, not PHP receipt identity.
internal enum LocalLegacyContinuation {
    enum Failure:Error {case unsupportedRecord,originalRecoveryRequired,unfinishedContinuation,invalidEvidence}
    struct Result {let record:LocalCareerRecord;let effect:LocalJSONValue}
    static func isBridgeFamily(_ family:String)->Bool {family == "legacy-adoption" || family == "legacy-continuation"}
    static func requireOrdinaryAdmission(request:LocalBackendRequest,record:LocalCareerRecord?,currentFamily:String?)throws {
        if let record,let currentFamily,isBridgeFamily(currentFamily),record.continuation != .office {
            guard case .legacyContinuation=request else{throw Failure.unfinishedContinuation}
        }
    }
    static func validateLegacy(_ record:LocalCareerRecord)throws {
        do{try LocalContinuationRules.validate(record)}catch{throw Failure.unsupportedRecord}
    }
    static func recordHash(_ record:LocalCareerRecord)throws->String {try GameDataBundle.hash(LocalStoreCodec.bytes(record.json,maximumBytes:LocalSQLiteGameStore.blobLimit))}
    static func adoptionDetail(record:LocalCareerRecord,reference:LocalCareerReference,context:LocalBackendRuleContext)throws->LocalJSONValue {
        try validateLegacy(record)
        guard reference.careerID == record.careerID else{throw Failure.invalidEvidence}
        return .object(["adoption_version":.integer(1),"source_reference":reference.json,"source_blob_sha256":.string(reference.blobHash),"source_record_sha256":.string(try recordHash(record)),"source_world_sha256":.string(try GameDataBundle.hash(LocalStoreCodec.bytes(record.world.state,maximumBytes:LocalCareerRecord.worldLimit))),"adopted_rule_fingerprint":.string(context.fingerprint)])
    }
    static func bridgeDetail(source:LocalCareerReference,action:LocalLegacyContinuationAction,effect:LocalJSONValue)throws->LocalJSONValue {
        .object(["continuation_version":.integer(1),"source_reference":source.json,"action":try LocalBackendOperationCodec.legacyAction(action),"effect":effect])
    }
    static func nextPhase(_ world:LocalWorldState)throws->LocalCareerContinuation {try LocalContinuationRules.requiresChoices(world) ? .requiredChoices:.office}
    static func apply(record old:LocalCareerRecord,action:LocalLegacyContinuationAction,catalogue:LocalCountryCatalogue)throws->Result {
        try validateLegacy(old)
        let record:LocalCareerRecord
        switch action {
        case .settleWeekly:
            guard [.matchPresentation,.weeklyDue].contains(old.continuation),old.weekly == nil else{throw Failure.unfinishedContinuation}
            try LocalIntervalEffectSupport.assertDomainAdmission(old.world)
            var world=old.world;let finance=try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            record=try LocalContinuationRules.replacing(old,world:world,continuation:.weeklyPresentation,weekly:finance)
        case .acknowledgeWeekly:
            guard old.continuation == .weeklyPresentation,old.weekly != nil else{throw Failure.unfinishedContinuation}
            record=try LocalContinuationRules.replacing(old,world:old.world,continuation:nextPhase(old.world))
        case let .resolve(decision):
            guard [.requiredChoices,.office].contains(old.continuation),old.weekly != nil else{throw Failure.unfinishedContinuation}
            let state=try LocalEconomyCommandState(world:old.world,rejectedOfferOrder:LocalBackendSnapshotAdapter.order(old.world.state["economy"]?["rejected_offers"]))
            //035 verifies the real pending target, then uses corrected031 academy helpers with ONE ensure.
            let result=try LocalClubDecisionComputation.apply(state:state,settledIntervalWorld:old.world,decision:decision,catalogue:catalogue)
            record=try LocalContinuationRules.replacing(old,world:result.state.world,continuation:nextPhase(result.state.world))
        case let .keepOffersOpen(keys):
            guard [.requiredChoices,.office].contains(old.continuation),try LocalContinuationRules.offerKeys(old.world)==keys,!keys.isEmpty else{throw Failure.unfinishedContinuation}
            let world=try LocalOfferReview.keepOpen(world:old.world,offerKeys:keys)
            record=try LocalContinuationRules.replacing(old,world:world,continuation:nextPhase(world))
        }
        return Result(record:record,effect:try validateResult(before:old,after:record,action:action))
    }
    /// Read-only effect validation for Store source links/recovery; never reruns the weekly kernel.
    static func validateResult(before old:LocalCareerRecord,after record:LocalCareerRecord,action:LocalLegacyContinuationAction)throws->LocalJSONValue {
        try validateLegacy(old);try validateLegacy(record)
        guard record.careerID==old.careerID,record.name.utf8.elementsEqual(old.name.utf8),
              try LocalStoreCodec.bytes(record.selection ?? .null,maximumBytes:LocalCareerRecord.detailLimit)==LocalStoreCodec.bytes(old.selection ?? .null,maximumBytes:LocalCareerRecord.detailLimit),
              try LocalStoreCodec.bytes(record.report ?? .null,maximumBytes:LocalCareerRecord.reportLimit)==LocalStoreCodec.bytes(old.report ?? .null,maximumBytes:LocalCareerRecord.reportLimit),
              try LocalStoreCodec.bytes(record.compact ?? .null,maximumBytes:LocalCareerRecord.compactLimit)==LocalStoreCodec.bytes(old.compact ?? .null,maximumBytes:LocalCareerRecord.compactLimit)else{throw Failure.invalidEvidence}
        if case .settleWeekly=action {}else {
            guard try LocalStoreCodec.bytes(record.weekly ?? .null,maximumBytes:LocalCareerRecord.detailLimit)==LocalStoreCodec.bytes(old.weekly ?? .null,maximumBytes:LocalCareerRecord.detailLimit)else{throw Failure.invalidEvidence}
        }
        switch action {
        case .settleWeekly:
            guard [.matchPresentation,.weeklyDue].contains(old.continuation),old.weekly==nil,record.continuation == .weeklyPresentation,let finance=record.weekly else{throw Failure.unfinishedContinuation}
            try validateFinance(before:old.world,after:record.world,finance:finance)
            return .object(["weekly":finance])
        case .acknowledgeWeekly:
            guard old.continuation == .weeklyPresentation,old.weekly != nil,
                  try LocalStoreCodec.bytes(record.world.state,maximumBytes:LocalCareerRecord.worldLimit)==LocalStoreCodec.bytes(old.world.state,maximumBytes:LocalCareerRecord.worldLimit),record.continuation == (try nextPhase(old.world))else{throw Failure.invalidEvidence}
            return .object(["continuation":.string(record.continuation.rawValue)])
        case let .resolve(decision):
            guard [.requiredChoices,.office].contains(old.continuation),old.weekly != nil,record.weekly==old.weekly,record.continuation == (try nextPhase(record.world))else{throw Failure.invalidEvidence}
            try LocalIntervalEffectSupport.decisionContext(record.world,old.world)
            return try LocalClubDecisionComputation.project(before:old.world,after:record.world,decision:decision)
        case let .keepOffersOpen(keys):
            guard [.requiredChoices,.office].contains(old.continuation),record.weekly==old.weekly,try LocalContinuationRules.offerKeys(old.world)==keys,!keys.isEmpty,record.continuation == (try nextPhase(record.world))else{throw Failure.invalidEvidence}
            let expected=try LocalOfferReview.keepOpen(world:old.world,offerKeys:keys)
            guard try LocalStoreCodec.bytes(expected.state,maximumBytes:LocalCareerRecord.worldLimit)==LocalStoreCodec.bytes(record.world.state,maximumBytes:LocalCareerRecord.worldLimit)else{throw Failure.invalidEvidence}
            return .object(["offer_keys":.array(keys.map(LocalJSONValue.string)),"unreviewed_pending_offer_count":.integer(0)])
        }
    }
    private static func validateFinance(before:LocalWorldState,after:LocalWorldState,finance:LocalJSONValue)throws {
        typealias S=LocalIntervalEffectSupport
        try S.assertIntervalWorld(before);try S.assertIntervalWorld(after)
        let from=try S.integer(before.state["economy"]?["market_tick"],minimum:0),to=try S.integer(after.state["economy"]?["market_tick"],minimum:1)
        guard to == (try S.add(from,1)),S.sameInterval(before,after,includeMarket:false),finance["market_tick"] == .integer(Int64(to)),
              let ledger=after.state["economy"]?["ledger"]?.array,let rows=finance["entries"]?.array,!rows.isEmpty,rows==ledger.filter({$0["tick"] == .integer(Int64(to))}),
              finance["opening_balance"]==before.state["economy"]?["cash_minor_units"],finance["closing_balance"]==after.state["economy"]?["cash_minor_units"]else{throw Failure.invalidEvidence}
        var balance=try S.integer(finance["opening_balance"])
        for row in rows {
            _=try LocalStoreCodec.object(row,keys:["tick","category","amount_minor_units","balance_minor_units","description"])
            _=try S.text(row["category"],maximum:100);_=try S.text(row["description"],maximum:2048)
            balance=try S.add(balance,S.integer(row["amount_minor_units"]))
            guard row["balance_minor_units"] == .integer(Int64(balance))else{throw Failure.invalidEvidence}
        }
        let economy=after.state["economy"]!,payroll=try S.integer(economy["budget_review"]?["weekly_payroll_minor_units"],minimum:0),wages=try S.integer(economy["wage_budget_minor_units"],minimum:0)
        guard finance["closing_balance"] == .integer(Int64(balance)),finance["transfer_budget_minor_units"]==economy["transfer_budget_minor_units"],finance["wage_budget_minor_units"] == .integer(Int64(wages)),finance["weekly_payroll_minor_units"] == .integer(Int64(payroll)),finance["wage_variance_minor_units"] == .integer(Int64(try S.subtract(wages,payroll))),finance["computer_transfers"]==economy["computer_transfers"]else{throw Failure.invalidEvidence}
        let warning:LocalJSONValue
        if S.truth(economy["overdraft_review"]?["active"]){warning=economy["overdraft_review"]?["warning"] ?? .null}
        else if try S.integer(S.coalesce(economy["budget_review"]?["wage_overage_minor_units"],.integer(0)))>0 {warning=economy["budget_review"]?["warning"] ?? .null}
        else{warning = .null}
        guard finance["chairman_warning"]==warning else{throw Failure.invalidEvidence}
    }
}
