import Foundation
import Dispatch

internal struct LocalBackendFrontendReply {
    let wire:LocalJSONValue
    let committed:Bool
    var isSuccess:Bool {wire["kind"] == .string("library") || wire["kind"] == .string("snapshot") || wire["kind"] == .string("advice")}
    static func success(_ kind:String,_ value:LocalJSONValue,committed:Bool=false)->Self {.init(wire:.object(["kind":.string(kind),"value":value]),committed:committed)}
    static func failure(_ code:String,_ disposition:String)->Self {
        let kind=disposition == "rejectedBeforeAcceptance" ? "rejectedBeforeAcceptance":disposition == "outcomeUnknown" ? "outcomeUnknown":"unavailableRead"
        return .init(wire:.object(["kind":.string(kind),"error":.object(["code":.string(code),"disposition":.string(disposition)])]),committed:disposition == "snapshotUnavailable")
    }
    var conversionFailure:Self {isSuccess ? .failure("projectionUnavailable",committed ? "snapshotUnavailable":"readUnavailable"):self}
    func withCommitted()->Self {.init(wire:wire,committed:true)}
}

/// One document-facing serial worker borrowing the SAME native backend owner. No constructor opens an account.
internal final class LocalBackendFrontendController:@unchecked Sendable {
    let origin:LocalOrigin
    private let store:LocalSQLiteGameStore,authority:LocalBackendAuthority,catalogue:LocalCountryCatalogue,ruleContext:LocalBackendRuleContext,setup:LocalBackendFrontendSetup
    private let nativeAuthorize:(LocalOrigin)throws->Void
    private let queue=DispatchQueue(label:"gaffer.backend061.commands",qos:.userInitiated)
    private let stateLock=NSLock()
    private var active=true
    init(store:LocalSQLiteGameStore,authority:LocalBackendAuthority,bundle:GameDataBundle,catalogue:LocalCountryCatalogue,ruleContext:LocalBackendRuleContext,origin:LocalOrigin,authorize:@escaping(LocalOrigin)throws->Void)throws {
        guard !origin.nativeAccountEpoch.isEmpty,!origin.viewEpoch.isEmpty,origin.nativeAccountEpoch.utf8.count<=128,origin.viewEpoch.utf8.count<=128 else{throw LocalBackendFrontendFailure.contextInvalid}
        self.store=store;self.authority=authority;self.catalogue=catalogue;self.ruleContext=ruleContext;self.origin=origin;nativeAuthorize=authorize;setup=try LocalBackendFrontendSetup(bundle:bundle,catalogue:catalogue)
    }
    /// Synchronous invalidation; the host retains the original authority independently across document changes.
    func invalidate(){stateLock.lock();active=false;stateLock.unlock()}
    func isCurrent(_ expected:LocalOrigin)->Bool {stateLock.lock();defer{stateLock.unlock()};return active && expected == origin}
    private func authorize(_ expected:LocalOrigin)throws {
        guard isCurrent(expected)else{throw LocalBackendFrontendFailure.contextInvalid}
        // Mandatory native owner/scene admission, no JS selectors and no UI actor wait or IO under stateLock.
        try nativeAuthorize(expected)
    }
    func execute(_ request:LocalBackendFrontendRequest,origin captured:LocalOrigin)async->LocalBackendFrontendReply {
        // Transfer only immutable bytes/strings/epochs; revalidate the exact accepted bytes on the worker.
        let bytes=request.validatedData,binding=request.nativeBinding
        return await withCheckedContinuation { continuation in
            queue.async {
                do {
                    let decoded=try LocalBackendFrontendRequest(data:bytes,binding:binding)
                    continuation.resume(returning:self.run(decoded,origin:captured))
                }catch{continuation.resume(returning:.failure("invalidRequest","rejectedBeforeAcceptance"))}
            }
        }
    }
    private struct Availability {let pending:LocalJSONValue,canSave:Bool;var current:SQLiteOwnedBackendOperation?=nil,match:SQLiteOwnedBackendOperation?=nil,weekly:SQLiteOwnedBackendOperation?=nil,enabled:Set<String>=[]}
    private func summary(_ action:String,_ compatibility:String,_ finish:Bool)->LocalJSONValue {.object(["action":.string(action),"compatibility":.string(compatibility),"canFinish":.bool(finish)])}
    private func availability(_ capture:SQLiteStoreCapture,version:Int=1)throws->Availability {
        if authority.hasUnresolvedPaidLoad{return Availability(pending:summary("loadLocalCareer","compatible",true),canSave:false)}
        if capture.pendingCleanup != nil{return Availability(pending:summary("deleteCareer","compatible",true),canSave:false)}
        if let p=capture.account.pending {
            let backend=LocalBackendOperationCodec.isBackend(p.input)
            let compatible:Bool
            if backend{compatible=try LocalBackendOperationCodec.descriptor(p.input).context == ruleContext}else{compatible=false}
            return Availability(pending:summary("game."+p.action.rawValue,backend ? (compatible ? "compatible":"incompatible"):"unavailable",compatible),canSave:false)
        }
        if authority.hasUnresolvedGameOperation{return Availability(pending:summary("nativeUncertain","compatible",true),canSave:false)}
        if authority.hasUnresolvedFrontendOperation{return Availability(pending:summary("deleteCareer","compatible",true),canSave:false)}
        guard let record=capture.currentRecord else{return Availability(pending:.null,canSave:false)}
        let proof:SQLiteOwnedBackendOperation?
        do{proof=try store.currentBackend(capture:capture)}catch LocalBackendFailure.unavailable{return Availability(pending:summary("legacyAdoption","unavailable",false),canSave:false)}
        guard let proof,proof.descriptor.context == ruleContext else{return Availability(pending:summary("incompatibleContext","incompatible",false),canSave:false)}
        if version == 1 {
            guard record.continuation == .office else{return Availability(pending:summary("required."+record.continuation.rawValue,"unavailable",false),canSave:false)}
            try LocalLegacyContinuation.requireOrdinaryAdmission(request:.save,record:record,currentFamily:proof.descriptor.request.family)
            return Availability(pending:.null,canSave:true)
        }
        let active=try store.activeBackendSources(proof)
        var state=Availability(pending:.null,canSave:false,current:proof,match:active.match,weekly:active.weekly)
        state.enabled=try generalCapabilities(capture,state)
        return Availability(pending:.null,canSave:state.enabled.contains("currentSave"),current:proof,match:active.match,weekly:active.weekly,enabled:state.enabled)
    }
    private func view(_ capture:SQLiteStoreCapture,origin:LocalOrigin,library:Bool,mutation:Bool=false,version:Int=1)throws->LocalBackendFrontendReply {
        let state=try availability(capture,version:version)
        let kind:String,value:LocalJSONValue
        if library || capture.currentRecord==nil || state.pending != .null {
            guard !mutation else{throw LocalBackendFrontendFailure.projectionUnavailable}
            kind="library";value=try LocalBackendFrontendProjection.library(capture,origin:origin,setup:setup,pending:state.pending,canSave:state.canSave,version:version)
        }else{kind="snapshot";value=try LocalBackendFrontendProjection.snapshot(capture,origin:origin,catalogue:catalogue,canSave:state.canSave,version:version,current:state.current,match:state.match,weekly:state.weekly,enabled:state.enabled)}
        try authorize(origin);try store.requireCurrent(capture);try authorize(origin)
        return .success(kind,value,committed:mutation)
    }
    private func run(_ request:LocalBackendFrontendRequest,origin captured:LocalOrigin)->LocalBackendFrontendReply {
        var committed=false
        do {
            try authorize(captured)
            guard request.origin == captured || (request.action == "localLibrary" && request.origin == nil)else{throw LocalBackendFrontendFailure.contextInvalid}
            switch request.action {
            case "localLibrary":return try view(store.captureCurrent(),origin:captured,library:true,version:request.version)
            case "resumeLocalCareer":return try view(store.captureCurrent(),origin:captured,library:false,version:request.version)
            case "createLocalCareer":
                let expected=request.revision!,capture=try store.captureCurrent(expectedAccountRevision:expected)
                guard try availability(capture,version:request.version).pending == .null else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let options=try setup.resolve(request.fields)
                // One actual native intent: immutable identifiers/seed are chosen once before this authority call.
                let careerID=UUID().uuidString.lowercased(),seed=Int64(UInt16.random(in:UInt16.min...UInt16.max))
                let key=try LocalBackendOperationCodec.operationKey(careerID:careerID,reservedRevision:expected+1)
                let reply=try authority.createNamed(careerID:careerID,operationID:key,expectedAccountRevision:expected,seed:seed,careerName:options.career,clubName:options.club,country:options.country,authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured,version:request.version)
            case "saveLocalCareer":
                let expected=request.revision!,capture=try store.readForAction(careerID:request.careerID!,expectedAccountRevision:expected)
                guard try availability(capture,version:request.version).canSave else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let key=try LocalBackendOperationCodec.operationKey(careerID:request.careerID!,reservedRevision:expected+1)
                let reply=try authority.perform(careerID:request.careerID!,operationID:key,expectedAccountRevision:expected,request:.save,authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured,version:request.version)
            case "saveLocalNamedSlot":
                let expected=request.revision!,capture=try store.readForAction(careerID:request.careerID!,expectedAccountRevision:expected)
                guard request.version == 2,try availability(capture,version:2).enabled.contains("namedSaveSlots") else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let key=try LocalBackendOperationCodec.operationKey(careerID:request.careerID!,reservedRevision:expected+1)
                let reply=try authority.saveNamed(careerID:request.careerID!,operationID:key,expectedAccountRevision:expected,slotName:try LocalBackendFrontendRequest.rawText(request.fields["slotName"],limit:160),authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured,version:2)
            case "deleteLocalCareer":
                guard request.version == 2 else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let result=try authority.deleteCareer(careerID:request.careerID!,expectedAccountRevision:request.revision!,authorize:{try self.authorize(captured)})
                committed=true
                let capture=try store.captureCurrent()
                guard capture.account.revision == result.observedAccountRevision,!capture.account.careers.contains(where:{$0.careerID == request.careerID!}) else{throw LocalBackendFrontendFailure.projectionUnavailable}
                return try view(capture,origin:captured,library:true,version:2).withCommitted()
            case "loadLocalCareer":
                let capture=try store.captureCurrent(expectedAccountRevision:request.revision!)
                guard try availability(capture,version:request.version).pending == .null else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let reply=try authority.beginPaidLoad(careerID:request.careerID!,expectedAccountRevision:request.revision!,authorize:{try self.authorize(captured)})
                committed=true;return try view(reply.capture,origin:captured,library:false,mutation:true,version:request.version)
            case "localTeamAdvice":
                let capture=try store.readForAction(careerID:request.careerID!,expectedAccountRevision:request.revision!),state=try availability(capture,version:2)
                guard state.pending == .null,state.enabled.contains("teamAdvice"),let record=capture.currentRecord,let human=record.world.state["human_club_key"]?.integer,let clubs=record.world.state["clubs"]?.array,human>=0,human<Int64(clubs.count),let formation=request.fields["formation"]?.string,clubs[Int(human)]["default_formation"] == .string(formation)else{throw LocalBackendFrontendFailure.unsupportedProgression};var world=record.world
                if let target=try nextFixture(record),target.managed,target.index>=0 {var root=world.state.object!;root["active_fixture_index"] = .integer(Int64(target.index));world=try LocalWorldState(state:.object(root))}
                guard var selected=try LocalSeasonSelection.selection(world:&world,clubKey:Int(human)).object else{throw LocalBackendFrontendFailure.projectionUnavailable}
                if selected["individual_tactics"] == .array([]){selected["individual_tactics"] = .object([:])}
                if selected["planned_substitutions"] == nil{selected["planned_substitutions"] = .array([])}
                let selection=LocalJSONValue.object(selected);_=try LocalGameAction.selection(selection)
                let value=try LocalBackendFrontendProjection.advice(capture,origin:captured,selection:selection)
                try authorize(captured);try store.requireCurrent(capture);try authorize(captured);return .success("advice",value)
            case "playLocalMatch","advanceLocalPreseasonWeek","processLocalWeekly","acknowledgeLocalWeekly","renewLocalExpiredPlayer","releaseLocalExpiredPlayer","signLocalTrialist","retainLocalTrialist","releaseLocalTrialist","keepLocalOffersOpen","listLocalPlayer","withdrawLocalPlayerListing","shortlistLocalPlayer","removeLocalShortlistPlayer","acceptLocalIncomingOffer","rejectLocalIncomingOffer","moveLocalPlayerToReserves","moveLocalPlayerToMainSquad","submitLocalTransferBid","offerLocalTransferContract","reopenLocalTransferContract","cancelLocalTransferContract","negotiateLocalFreeAgent","offerLocalFreeAgentContract","reopenLocalFreeAgentContract","cancelLocalFreeAgentContract","renewLocalPlayer","releaseLocalPlayer","reallocateLocalWageBudget","allocateLocalBudget","addLocalTrialist","setLocalDevelopmentPlan","advanceLocalUnemployedWeek","acknowledgeLocalAppointment","setLocalJobInterest","applyLocalJob","respondLocalJobOffer","respondLocalApproach","requestLocalStadium","setLocalLiveFormation","makeLocalLiveSubstitution":
                let capture=try store.readForAction(careerID:request.careerID!,expectedAccountRevision:request.revision!),state=try availability(capture,version:2)
                let caps=["playLocalMatch":"playMatch","advanceLocalPreseasonWeek":"advancePreseasonWeek","processLocalWeekly":"processWeekly","acknowledgeLocalWeekly":"acknowledgeWeekly","renewLocalExpiredPlayer":"renewExpiredPlayer","releaseLocalExpiredPlayer":"releaseExpiredPlayer","signLocalTrialist":"signTrialist","retainLocalTrialist":"retainTrialist","releaseLocalTrialist":"releaseTrialist","keepLocalOffersOpen":"keepOffersOpen","listLocalPlayer":"listPlayer","withdrawLocalPlayerListing":"withdrawListing","shortlistLocalPlayer":"shortlistPlayer","removeLocalShortlistPlayer":"removeShortlistPlayer","acceptLocalIncomingOffer":"acceptIncomingOffer","rejectLocalIncomingOffer":"rejectIncomingOffer","moveLocalPlayerToReserves":"moveToReserves","moveLocalPlayerToMainSquad":"moveToMainSquad","submitLocalTransferBid":"bidPlayer","offerLocalTransferContract":"offerTransferContract","reopenLocalTransferContract":"reopenTransferContract","cancelLocalTransferContract":"cancelTransferContract","negotiateLocalFreeAgent":"negotiateFreeAgent","offerLocalFreeAgentContract":"offerFreeAgentContract","reopenLocalFreeAgentContract":"reopenFreeAgentContract","cancelLocalFreeAgentContract":"cancelFreeAgentContract","renewLocalPlayer":"renewPlayer","releaseLocalPlayer":"releasePlayer","reallocateLocalWageBudget":"reallocateWageBudget","allocateLocalBudget":"allocateBudget","addLocalTrialist":"addTrialist","setLocalDevelopmentPlan":"setDevelopmentPlan","advanceLocalUnemployedWeek":"advanceUnemployedWeek","acknowledgeLocalAppointment":"acknowledgeAppointment","setLocalJobInterest":"setJobInterest","applyLocalJob":"applyJob","respondLocalJobOffer":"respondJobOffer","respondLocalApproach":"respondApproach","requestLocalStadium":"requestStadium","setLocalLiveFormation":"setLiveFormation","makeLocalLiveSubstitution":"makeLiveSubstitution"]
                guard state.pending == .null,let cap=caps[request.action],state.enabled.contains(cap)else{throw LocalBackendFrontendFailure.unsupportedProgression}
                let action=try generalRequest(request,capture:capture,state:state),key=try LocalBackendOperationCodec.operationKey(careerID:request.careerID!,reservedRevision:request.revision!+1)
                let reply=try authority.perform(careerID:request.careerID!,operationID:key,expectedAccountRevision:request.revision!,request:action,authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured,version:request.version)
            case "finishLocalPendingAction":
                // The echoed revision cannot replace the retained operation/source/paid target. No new intent is assembled.
                if authority.hasUnresolvedPaidLoad {
                    let reply=try authority.finishOriginalPaidLoad(authorize:{try self.authorize(captured)})
                    committed=true;return try view(reply.capture,origin:captured,library:false,mutation:true,version:request.version)
                }
                let deletionPending=(try store.captureCurrent()).pendingCleanup != nil
                if (!authority.hasUnresolvedPaidLoad && !authority.hasUnresolvedGameOperation && authority.hasUnresolvedFrontendOperation) || deletionPending {
                    _=try authority.finishDeletion(authorize:{try self.authorize(captured)})
                    committed=true;return try view(store.captureCurrent(),origin:captured,library:true,version:request.version).withCommitted()
                }
                let reply=try authority.finishPending(authorize:{try self.authorize(captured)})
                committed=true;return try afterMutation(reply,origin:captured,version:request.version)
            default:throw LocalBackendFrontendFailure.unsupportedProgression
            }
        }catch {
            if !isCurrent(captured) || (error as? LocalBackendFrontendFailure).map({if case .contextInvalid=$0{return true};return false}) == true{return .failure("contextInvalid","contextInvalid")}
            if committed{return .failure("projectionUnavailable","snapshotUnavailable")}
            let mutation = !["localLibrary","resumeLocalCareer","localTeamAdvice"].contains(request.action)
            if mutation && authority.hasUnresolvedFrontendOperation{return .failure("persistenceUnknown","outcomeUnknown")}
            return classify(error,mutation:mutation,recovery:request.action == "finishLocalPendingAction")
        }
    }
    private func afterMutation(_ reply:LocalBackendReply,origin:LocalOrigin,version:Int=1)throws->LocalBackendFrontendReply {
        let capture=try store.captureCurrent()
        guard capture.currentReference == reply.reference,capture.account.revision == reply.observedAccountRevision else{throw LocalBackendFrontendFailure.projectionUnavailable}
        return try view(capture,origin:origin,library:false,mutation:true,version:version)
    }
    private func progressionAllowed(_ capture:SQLiteStoreCapture,_ state:Availability)throws->Bool {
        do {
            //038 uses the request only to select its common read-only progression guard; no completeSeason computation runs.
            try LocalBackendProgressionAdmission.require(request:.completeSeason,currentRecord:capture.currentRecord,activeMatch:state.match.map{LocalBackendProgressionAdmission.projection($0)},activeWeekly:state.weekly.map{LocalBackendProgressionAdmission.projection($0)})
            return true
        }catch LocalBackendProgressionAdmission.Failure.priorCycleUnsettled{return false}
        catch LocalBackendProgressionAdmission.Failure.requiredDecisionsPending{return false}
        catch{throw error}
    }
    private func nextFixture(_ record:LocalCareerRecord)throws->(index:Int,managed:Bool)? {
        let world=record.world
        guard let human=world.state["human_club_key"]?.integer,let clubs=world.state["clubs"]?.array,human>=0,human<Int64(clubs.count),let name=clubs[Int(human)]["name"]?.string,let rows=try LocalCalendarViews.fixtures(world)["fixtures"]?.array else{throw LocalBackendFrontendFailure.projectionUnavailable}
        let candidates=rows.filter{$0["playable"] == .bool(true) && $0["home_goals"] == .null && ($0["home_club"] == .string(name) || $0["away_club"] == .string(name) || $0["watchable_final"] == .bool(true))}.sorted{a,b in
            let left=a["date"]?.string ?? "",right=b["date"]?.string ?? "";return left == right ? (a["fixture_index"]?.integer ?? 0)<(b["fixture_index"]?.integer ?? 0):left.utf8.lexicographicallyPrecedes(right.utf8)
        }
        guard let fixture=candidates.first,let n=fixture["fixture_index"]?.integer,let index=Int(exactly:n),index>=(-4)else{return nil}
        try LocalMatchCalendar.assertFixtureSequence(world:world,fixtureIndex:index,isFriendly:index<0)
        return(index,fixture["home_club"] == .string(name) || fixture["away_club"] == .string(name))
    }
    private func generalCapabilities(_ capture:SQLiteStoreCapture,_ state:Availability)throws->Set<String> {
        guard let record=capture.currentRecord,let proof=state.current else{throw LocalBackendFrontendFailure.projectionUnavailable}
        var result:Set<String>=[]
        let world=record.world,bridge=LocalLegacyContinuation.isBridgeFamily(proof.descriptor.request.family)
        if bridge{try LocalLegacyContinuation.validateLegacy(record)}
        if !bridge || record.continuation == .office{result.formUnion(["currentSave","namedSaveSlots"])}
        result.insert("deleteCareer")
        let status=world.state["living"]?["manager"]?["status"]?.string ?? "employed"
        if record.continuation == .office {
            if !bridge && status == "employed" {
                let economyView=try LocalPublicViews.economy(world:world),finance=economyView["finance"]
                result.formUnion(["listPlayer","withdrawListing","shortlistPlayer","removeShortlistPlayer","moveToReserves","moveToMainSquad"])
                if world.state["economy"]?["incoming_offers"]?.array?.contains(where:{$0["status"] == .string("pending")}) == true{result.formUnion(["acceptIncomingOffer","rejectIncomingOffer"])}
                if economyView["market"]?.array != nil{result.insert("bidPlayer")}
                if world.state["economy"]?["free_agents"]?.array != nil{result.insert("negotiateFreeAgent")}
                for row in world.state["economy"]?["pending_bids"]?.array ?? [] {
                    if row["status"] == .string("contract_pending"){result.formUnion(["offerTransferContract","cancelTransferContract"])}
                    if row["status"] == .string("contract_rejected"){result.formUnion(["reopenTransferContract","cancelTransferContract"])}
                }
                for row in world.state["economy"]?["free_agent_negotiations"]?.array ?? [] {
                    if row["status"] == .string("contract_pending"){result.formUnion(["offerFreeAgentContract","cancelFreeAgentContract"])}
                    if row["status"] == .string("contract_rejected"){result.formUnion(["reopenFreeAgentContract","cancelFreeAgentContract"])}
                }
                if let human=world.state["human_club_key"]?.integer,let players=world.state["players"]?.array,try players.contains(where:{player in guard player["club_key"] == .integer(human)else{return false};return try LocalContractClock.isExpired(world,player:player) == false}){result.formUnion(["renewPlayer","releasePlayer"])}
                if finance?["wage_budget_reallocation"]?["eligible"] == .bool(true),finance?["wage_budget_reallocation"]?["affordable"] == .bool(true),finance?["wage_budget_reallocation"]?["within_seasonal_limit"] == .bool(true){result.insert("reallocateWageBudget")}
                if (finance?["budget_allocation"]?["max_transfer_to_wage_weekly_minor_units"]?.integer ?? 0)>0 || (finance?["budget_allocation"]?["max_wage_to_transfer_weekly_minor_units"]?.integer ?? 0)>0{result.insert("allocateBudget")}
                let livingView=try LocalPublicViews.living(world:world,catalogue:catalogue)
                if (livingView["youth"]?["trialists"]?.array?.count ?? 10)<10{result.insert("addTrialist")}
                if livingView["development"]?["candidates"]?.array?.isEmpty == false{result.insert("setDevelopmentPlan")}
                if let stadium=livingView["stadium"]?.object,let capacity=stadium["capacity"]?.integer,capacity>=1,Int(exactly:capacity) != nil,capacity<=Int64(Int.max-20_000),(stadium["project"] == nil || stadium["project"] == .null),let cash=finance?["cash_minor_units"]?.integer,cash>=85_000{result.insert("requestStadium")}
            }
            if !bridge,let search=world.state["living"]?["job_search"]?.object {
                let offer=search["offer"]?.object,pendingApproach=(search["approaches"]?.array ?? []).contains(where:{$0["status"] == .string("pending")})
                if status == "unemployed",offer == nil,!pendingApproach{result.insert("advanceUnemployedWeek")}
                if status == "employed",search["appointment_announcement"]?.object != nil{result.insert("acknowledgeAppointment")}
                if status == "employed"{result.insert("setJobInterest")}
                if ["employed","unemployed"].contains(status),offer == nil{result.insert("applyJob")}
                if ["employed","unemployed"].contains(status),offer != nil{result.insert("respondJobOffer")}
                if ["employed","unemployed"].contains(status),pendingApproach{result.insert("respondApproach")}
            }
            if status == "employed"{result.insert("teamAdvice")}
            if status == "employed",try !LocalContinuationRules.requiresChoices(world),try progressionAllowed(capture,state) {
                let stage=world.state["calendar"]?["stage"]?.string ?? ""
                if status == "employed",["close-season","preseason-weeks"].contains(stage){result.insert("advancePreseasonWeek")}
                else {
                    do{if try nextFixture(record) != nil{result.insert("playMatch")}}
                    catch let e as LocalMatchCalendar.Failure {switch e{case .summerTrainingRequired,.preseasonFinished,.nextFriendlyRequired,.fourFriendliesRequired:break;default:throw e}}
                }
            }
        }
        if !bridge,status == "employed",record.continuation == .matchPresentation,record.weekly == nil,state.weekly == nil,["match","live"].contains(proof.descriptor.request.family),let match=state.match,match.outcome.value["season_advanced"] == .bool(false),record.report?["playback_mode"] == .string("full"),let raw=match.outcome.value["report_identity"]?["fixture_index"]?.integer,let fixture=Int(exactly:raw),let management=try? LocalLiveMatchManagementSupport.report(world,fixtureIndex:fixture)["live_management"]?.object {
            result.insert("setLiveFormation")
            if (management["substitutions_used"]?.integer ?? 3)<3,management["bench"]?.array?.isEmpty == false{result.insert("makeLiveSubstitution")}
        }
        if [.matchPresentation,.weeklyDue].contains(record.continuation),record.weekly == nil {
            if bridge{result.insert("processWeekly")}
            else if let match=state.match {
                if match.outcome.value["season_advanced"] == .bool(true){result.insert("acknowledgeWeekly")}
                else if state.weekly == nil{result.insert("processWeekly")}
            }
        }
        if record.continuation == .weeklyPresentation,record.weekly != nil,bridge || state.weekly != nil{result.insert("acknowledgeWeekly")}
        if [.office,.requiredChoices].contains(record.continuation) {
            if let human=world.state["human_club_key"]?.integer,let players=world.state["players"]?.array {
                for player in players where player["club_key"] == .integer(human) {
                    if try LocalContractClock.isExpired(world,player:player){result.formUnion(["renewExpiredPlayer","releaseExpiredPlayer"]);break}
                }
            }
            if let trials=world.state["living"]?["youth"]?["trialists"]?.array,trials.contains(where:{$0["review_pending"] == .bool(true)}){result.formUnion(["signTrialist","releaseTrialist"]);if trials.contains(where:{$0["review_pending"] == .bool(true) && ($0["trial_matches_remaining"]?.integer ?? 0)>0}){result.insert("retainTrialist")}}
            if try !LocalContinuationRules.offerKeys(world).isEmpty{result.insert("keepOffersOpen")}
        }
        return result
    }
    private func generalRequest(_ request:LocalBackendFrontendRequest,capture:SQLiteStoreCapture,state:Availability)throws->LocalBackendRequest {
        guard let record=capture.currentRecord,let proof=state.current else{throw LocalBackendFrontendFailure.unsupportedProgression}
        let bridge=LocalLegacyContinuation.isBridgeFamily(proof.descriptor.request.family),d=request.fields
        func n(_ key:String)throws->Int {Int(try LocalBackendFrontendRequest.integer(d[key],minimum:0))}
        func ordinaryPlayer()throws->Int {
            let key=try n("selectionKey")
            guard let human=record.world.state["human_club_key"]?.integer,let player=record.world.state["players"]?.array?.first(where:{$0["player_key"] == .integer(Int64(key)) && $0["club_key"] == .integer(human)}),try !LocalContractClock.isExpired(record.world,player:player)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return key
        }
        switch request.action {
        case "listLocalPlayer":return .economy(.listPlayer(playerKey:try n("selectionKey")))
        case "withdrawLocalPlayerListing":return .economy(.withdrawListing(playerKey:try n("selectionKey")))
        case "shortlistLocalPlayer":return .economy(.shortlistPlayer(key:try LocalBackendFrontendRequest.rawText(d["shortlistKey"],limit:4096)))
        case "removeLocalShortlistPlayer":return .economy(.removeShortlistPlayer(key:try LocalBackendFrontendRequest.rawText(d["shortlistKey"],limit:4096)))
        case "acceptLocalIncomingOffer":return .economy(.acceptOffer(key:try LocalBackendFrontendRequest.rawText(d["offerKey"],limit:50)))
        case "rejectLocalIncomingOffer":return .economy(.rejectOffer(key:try LocalBackendFrontendRequest.rawText(d["offerKey"],limit:50)))
        case "moveLocalPlayerToReserves":return .economy(.moveToReserves(playerKey:try n("selectionKey")))
        case "moveLocalPlayerToMainSquad":return .economy(.moveToMainSquad(playerKey:try n("selectionKey")))
        case "submitLocalTransferBid":return .economy(.bid(playerKey:try n("selectionKey"),amount:try n("amountMinorUnits")))
        case "offerLocalTransferContract":return .economy(.offerTransferContract(playerKey:try n("selectionKey"),weeklyWage:try n("weeklyWageMinorUnits"),years:try n("years"),signingFee:try n("signingFeeMinorUnits"),agentFee:try n("agentFeeMinorUnits"),promisedRole:try LocalBackendFrontendRequest.rawText(d["promisedRole"],limit:32)))
        case "reopenLocalTransferContract":return .economy(.reopenTransferContract(playerKey:try n("selectionKey")))
        case "cancelLocalTransferContract":return .economy(.cancelTransferContract(playerKey:try n("selectionKey")))
        case "negotiateLocalFreeAgent":return .economy(.negotiateFreeAgent(key:try LocalBackendFrontendRequest.rawText(d["freeAgentKey"],limit:4096)))
        case "offerLocalFreeAgentContract":return .economy(.offerFreeAgentContract(key:try LocalBackendFrontendRequest.rawText(d["freeAgentKey"],limit:4096),weeklyWage:try n("weeklyWageMinorUnits"),years:try n("years"),signingFee:try n("signingFeeMinorUnits"),agentFee:try n("agentFeeMinorUnits"),promisedRole:try LocalBackendFrontendRequest.rawText(d["promisedRole"],limit:32)))
        case "reopenLocalFreeAgentContract":return .economy(.reopenFreeAgentContract(key:try LocalBackendFrontendRequest.rawText(d["freeAgentKey"],limit:4096)))
        case "cancelLocalFreeAgentContract":return .economy(.cancelFreeAgentContract(key:try LocalBackendFrontendRequest.rawText(d["freeAgentKey"],limit:4096)))
        case "renewLocalPlayer":return .economy(.renew(playerKey:try ordinaryPlayer(),weeklyWage:try n("weeklyWageMinorUnits"),years:try n("years"),signingFee:try n("signingFeeMinorUnits")))
        case "releaseLocalPlayer":return .economy(.releasePlayer(playerKey:try ordinaryPlayer()))
        case "reallocateLocalWageBudget":return .economy(.reallocateWageBudget)
        case "allocateLocalBudget":
            guard let raw=d["allocationDirection"]?.string,let direction=LocalEconomyBudgetDirection(rawValue:raw)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .economy(.allocateBudget(direction:direction,weeklyAmount:try n("weeklyWageMinorUnits")))
        case "addLocalTrialist":return .living(.addTrialist(position:try LocalBackendFrontendRequest.rawText(d["position"],limit:64),trialMatches:try n("trialMatches")))
        case "setLocalDevelopmentPlan":return .living(.setDevelopmentPlan(playerKey:try n("selectionKey"),position:try LocalBackendFrontendRequest.rawText(d["position"],limit:64),minutesGoal:try n("minutesGoal")))
        case "advanceLocalUnemployedWeek":
            guard record.world.state["living"]?["manager"]?["status"] == .string("unemployed"),record.world.state["living"]?["job_search"]?["offer"] == .null,(record.world.state["living"]?["job_search"]?["approaches"]?.array ?? []).contains(where:{$0["status"] == .string("pending")}) == false else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .living(.advanceUnemployedWeek)
        case "acknowledgeLocalAppointment":
            let id=try LocalBackendFrontendRequest.rawText(d["appointmentID"],limit:128)
            guard record.world.state["living"]?["manager"]?["status"] == .string("employed"),record.world.state["living"]?["job_search"]?["appointment_announcement"]?["appointment_id"] == .string(id)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .living(.acknowledgeAppointment(id:id))
        case "setLocalJobInterest":
            guard record.world.state["living"]?["manager"]?["status"] == .string("employed")else{throw LocalBackendFrontendFailure.unsupportedProgression}
            let considering=try LocalBackendFrontendRequest.boolean(d["consideringMoves"])
            return .living(.setJobInterest(consideringMoves:considering))
        case "applyLocalJob":
            let name=try LocalBackendFrontendRequest.text(d["clubName"],limit:4096),world=record.world.state
            guard let status=world["living"]?["manager"]?["status"]?.string,["employed","unemployed"].contains(status),world["living"]?["job_search"]?["offer"] == .null,world["living"]?["manager"]?["club_name"] != .string(name),let club=world["clubs"]?.array?.first(where:{$0["name"] == .string(name)}),world["divisions"]?.array?.contains(where:{$0["name"] == club["division"]}) == true else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .living(.applyJob(clubName:name))
        case "respondLocalJobOffer":
            let id=try LocalBackendFrontendRequest.rawText(d["offerID"],limit:128)
            guard record.world.state["living"]?["job_search"]?["offer"]?["offer_id"] == .string(id)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            let accept=try LocalBackendFrontendRequest.boolean(d["accept"])
            return .living(.respondJobOffer(id:id,accept:accept))
        case "respondLocalApproach":
            let id=try LocalBackendFrontendRequest.rawText(d["approachID"],limit:128)
            guard (record.world.state["living"]?["job_search"]?["approaches"]?.array ?? []).contains(where:{$0["approach_id"] == .string(id) && $0["status"] == .string("pending")})else{throw LocalBackendFrontendFailure.unsupportedProgression}
            let accept=try LocalBackendFrontendRequest.boolean(d["accept"])
            return .living(.respondApproach(idOrClubName:id,accept:accept))
        case "requestLocalStadium":
            let livingView=try LocalPublicViews.living(world:record.world,catalogue:catalogue)
            guard let raw=d["capacity"]?.integer,let target=Int(exactly:raw),let currentRaw=livingView["stadium"]?["capacity"]?.integer,let current=Int(exactly:currentRaw),target>current,current<=Int.max-20_000,target<=current+20_000 else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .living(.requestStadium(capacity:target))
        case "setLocalLiveFormation","makeLocalLiveSubstitution":
            guard let match=state.match,match.outcome.value["season_advanced"] == .bool(false),state.weekly == nil,let fixtureRaw=d["fixtureIndex"]?.integer,match.outcome.value["report_identity"]?["fixture_index"] == .integer(fixtureRaw),let fixture=Int(exactly:fixtureRaw),let minuteRaw=d["minute"]?.integer,let minute=Int(exactly:minuteRaw),let formation=d["formation"]?.string,let rows=d["lineup"]?.array,let tacticsRaw=d["tactics"]?.object else{throw LocalBackendFrontendFailure.unsupportedProgression}
            let lineup=try rows.map{Int(try LocalBackendFrontendRequest.integer($0,minimum:0))},tactics=try tacticsRaw.mapValues{value in guard let s=value.string else{throw LocalBackendFrontendFailure.unsupportedProgression};return s}
            if request.action == "setLocalLiveFormation"{return .live(fixtureIndex:fixture,command:.setFormation(minute:minute,formation:formation,lineup:lineup,tactics:tactics))}
            guard let outgoingRaw=d["outgoingPlayerKey"]?.integer,let incomingRaw=d["incomingPlayerKey"]?.integer,let outgoing=Int(exactly:outgoingRaw),let incoming=Int(exactly:incomingRaw)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .live(fixtureIndex:fixture,command:.substitution(minute:minute,formation:formation,lineup:lineup,outgoing:outgoing,incoming:incoming,tactics:tactics))
        case "playLocalMatch":
            guard let target=try nextFixture(record),request.fields["fixtureIndex"] == .integer(Int64(target.index)),let raw=request.fields["selection"],let mode=request.fields["playbackMode"]?.string,let playback=LocalPlaybackMode(rawValue:mode)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            let selection=try LocalBackendFrontendRequest.selection(raw,requiresXI:target.managed)
            if target.managed {guard let human=record.world.state["human_club_key"]?.integer else{throw LocalBackendFrontendFailure.projectionUnavailable};try LocalLineupValidator.validate(world:record.world,clubKey:Int(human),starting:selection.starting,bench:selection.bench,formation:selection.formation)}
            return .match(fixtureIndex:target.index,selection:selection,mode:playback)
        case "advanceLocalPreseasonWeek":return .living(.advancePreseasonWeek)
        case "processLocalWeekly":
            if bridge{return .legacyContinuation(action:.settleWeekly)}
            guard let match=state.match,match.outcome.value["season_advanced"] == .bool(false),state.weekly == nil else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .weekly(sourceMatch:match.descriptor.operationID)
        case "acknowledgeLocalWeekly":
            if bridge{return .legacyContinuation(action:.acknowledgeWeekly)}
            guard let match=state.match else{throw LocalBackendFrontendFailure.unsupportedProgression}
            if let weekly=state.weekly{return .acknowledgePresentation(.weekly(sourceMatch:match.descriptor.operationID,sourceWeekly:weekly.descriptor.operationID))}
            guard match.outcome.value["season_advanced"] == .bool(true)else{throw LocalBackendFrontendFailure.unsupportedProgression}
            return .acknowledgePresentation(.seasonAdvancedMatch(sourceMatch:match.descriptor.operationID))
        case "keepLocalOffersOpen":
            let keys=try LocalContinuationRules.offerKeys(record.world);guard !keys.isEmpty else{throw LocalBackendFrontendFailure.unsupportedProgression}
            if bridge{return .legacyContinuation(action:.keepOffersOpen(keys))}
            if let match=state.match,let weekly=state.weekly {
                if ["weekly","decision"].contains(proof.descriptor.request.family){return .keepOffersOpen(keys:keys)}
                do{try LocalBackendComputation.requireFinancialAcknowledgement(LocalBackendComputation.presentationSource(proof),match:LocalBackendComputation.presentationSource(match),weekly:LocalBackendComputation.presentationSource(weekly));return .keepOffersOpen(keys:keys)}catch LocalBackendFailure.unavailable{}
            }
            return .economy(.reviewOffers(keys:keys))
        default:
            let decision:LocalPendingClubDecision
            switch request.action {
            case "renewLocalExpiredPlayer":decision=try .renew(playerKey:n("selectionKey"),weeklyWage:n("weeklyWageMinorUnits"),years:n("years"),signingFee:n("signingFeeMinorUnits"))
            case "releaseLocalExpiredPlayer":decision=try .releaseExpired(playerKey:n("selectionKey"))
            case "signLocalTrialist":decision=try .signTrialist(key:LocalBackendFrontendRequest.text(d["trialistKey"],limit:50))
            case "retainLocalTrialist":decision=try .retainTrialist(key:LocalBackendFrontendRequest.text(d["trialistKey"],limit:50))
            case "releaseLocalTrialist":decision=try .releaseTrialist(key:LocalBackendFrontendRequest.text(d["trialistKey"],limit:50))
            default:throw LocalBackendFrontendFailure.unsupportedProgression
            }
            _=try LocalClubDecisionComputation.pendingTarget(world:record.world,decision:decision)
            if bridge{return .legacyContinuation(action:.resolve(decision))}
            if let match=state.match,let weekly=state.weekly,match.outcome.value["season_advanced"] == .bool(false){return .decision(sourceMatch:match.descriptor.operationID,sourceWeekly:weekly.descriptor.operationID,decision:decision)}
            switch decision {
            case let .renew(key,wage,years,fee):return .economy(.renew(playerKey:key,weeklyWage:wage,years:years,signingFee:fee))
            case let .releaseExpired(key):return .economy(.releaseExpiredPlayer(playerKey:key))
            case let .signTrialist(key):return .living(.signTrialist(key:key))
            case let .retainTrialist(key):return .living(.retainTrialist(key:key))
            case let .releaseTrialist(key):return .living(.releaseTrialist(key:key))
            }
        }
    }
    private func classify(_ error:Error,mutation:Bool,recovery:Bool)->LocalBackendFrontendReply {
        if let error=error as? LocalStoreFailure {
            switch error {
            case .corrupt:return .failure("corruptStore",recovery ? "recoveryUnavailable":"readUnavailable")
            case .claimUnavailable:return .failure("claimUnavailable",recovery ? "recoveryUnavailable":"readUnavailable")
            case .inaccessible:return .failure("protectedDataUnavailable",recovery ? "recoveryUnavailable":"readUnavailable")
            case .uninitialized:return .failure("uninitializedStore","readUnavailable")
            case .busy:return .failure("busy",mutation ? "rejectedBeforeAcceptance":"readUnavailable")
            case .staleRevision:return .failure("staleRevision",mutation ? "rejectedBeforeAcceptance":"readUnavailable")
            case .noCurrentCareer:return .failure("noCurrentCareer",mutation ? "rejectedBeforeAcceptance":"readUnavailable")
            case .unknownCareer:return .failure("unknownCareer","rejectedBeforeAcceptance")
            case .insufficientCredits:return .failure("insufficientCredits","rejectedBeforeAcceptance")
            case .pendingCommand:return .failure("pendingAction","rejectedBeforeAcceptance")
            case .unsupportedSize,.revisionExhausted:return .failure("unsupportedSize","rejectedBeforeAcceptance")
            case .invalidInput:return .failure("invalidRequest","rejectedBeforeAcceptance")
            case .persistenceFailed:return .failure("recoveryFailed",recovery ? "recoveryUnavailable":"readUnavailable")
            }
        }
        if let error=error as? LocalBackendFrontendFailure {
            switch error {
            case .contextInvalid:return .failure("contextInvalid","contextInvalid")
            case .invalidRequest:return .failure("invalidRequest","rejectedBeforeAcceptance")
            case .unsupportedProgression:return .failure("unsupportedProgression","rejectedBeforeAcceptance")
            case .projectionUnavailable:return .failure("projectionUnavailable","readUnavailable")
            }
        }
        if let error=error as? LocalSQLiteActivationFailure,case .needsArchivePolicy=error{return .failure("retainedArchive","rejectedBeforeAcceptance")}
        if let error=error as? LocalCareerDeletion.Failure {switch error{case .conflict:return .failure("staleRevision","rejectedBeforeAcceptance");case .cleanupPending,.unresolvedAttempt:return .failure("pendingAction","rejectedBeforeAcceptance");case .invalidEvidence:return .failure("corruptStore","readUnavailable")}}
        if let e=error as? LocalLineupValidator.Failure {if case .malformedWorld=e{return .failure("corruptStore","readUnavailable")};return .failure("invalidSelection","rejectedBeforeAcceptance")}
        if let e=error as? LocalControllerFailure {switch e{case .staleContext:return .failure("contextInvalid","contextInvalid");case .malformedRecord:return .failure("corruptStore","readUnavailable");case .invalidInput:return .failure("invalidSelection","rejectedBeforeAcceptance");default:return .failure("unsupportedProgression","rejectedBeforeAcceptance")}}
        if let e=error as? LocalSeasonSelection.Failure {return .failure(e == .malformedWorld ? "corruptStore":"invalidSelection",e == .malformedWorld ? "readUnavailable":"rejectedBeforeAcceptance")}
        if let e=error as? LocalBackendProgressionAdmission.Failure {return .failure(e == .invalidEvidence ? "corruptStore":"unsupportedProgression",e == .invalidEvidence ? "readUnavailable":"rejectedBeforeAcceptance")}
        if let e=error as? LocalIntervalComputationFailure {switch e{case .notCurrent:return .failure("unsupportedProgression","rejectedBeforeAcceptance");case .invalidInput:return .failure("invalidTerms","rejectedBeforeAcceptance");default:return .failure("corruptStore","readUnavailable")}}
        if let e=error as? LocalEconomyCommands.Failure {switch e{case .business:return .failure("domainRejected","rejectedBeforeAcceptance");case .invalidArgument:return .failure("invalidTerms","rejectedBeforeAcceptance");default:return .failure("corruptStore","readUnavailable")}}
        if let e=error as? LocalLivingCommands.Failure {switch e{case .business:return .failure("domainRejected","rejectedBeforeAcceptance");case .invalidArgument:return .failure("invalidTerms","rejectedBeforeAcceptance");default:return .failure("corruptStore","readUnavailable")}}
        if let e=error as? LocalBackendFailure {switch e{case .invalidEvidence:return .failure("corruptStore",recovery ? "recoveryUnavailable":"readUnavailable");case .invalidRequest:return .failure("invalidRequest","rejectedBeforeAcceptance");case .conflict:return .failure("staleRevision","rejectedBeforeAcceptance");case .incompatibleContext:return .failure("incompatibleRecovery",recovery ? "recoveryUnavailable":"readUnavailable");default:return .failure(recovery ? "recoveryFailed":"unsupportedProgression",recovery ? "recoveryUnavailable":"rejectedBeforeAcceptance")}}
        if error is LocalLegacyContinuation.Failure {return .failure(recovery ? "recoveryFailed":"incompatibleRecovery",recovery ? "recoveryUnavailable":"readUnavailable")}
        return .failure("projectionUnavailable","readUnavailable")
    }
}
