import Foundation
import Security

public actor NativeDecisionController{
    private final class Session{
        let admission:NativeCommandAdmission;let port:NativeDecisionPort
        init(broker:NativeSessionBroker,directory:URL,scope:JournalScope)throws{
            admission=try NativeCommandAdmission(directory:directory,scope:scope);port=NativeDecisionPort(broker:broker,admission:admission)
        }
    }
    private struct Candidate{
        let observation:DecisionObservation;let context:LoadSessionContext;let viewID:String;let token:String;let fence:NativeLoadFence;let intent:DecisionIntent
    }
    private let broker:NativeSessionBroker;private let directory:URL;private let operationID:()throws->String
    private var sessions:[String:Session]=[:];private var busy=false;private var candidate:Candidate?;private var activeFence:NativeLoadFence?;private var generation=UUID()
    public init(broker:NativeSessionBroker,directory:URL,operationID:@escaping ()throws->String=NativeSecureRandom.operationID){self.broker=broker;self.directory=directory;self.operationID=operationID}
    public func invalidateConfirmation(){candidate?.fence.invalidate();candidate=nil;activeFence?.invalidate();generation=UUID()}
    private func session(_ request:CareerDecisionBridgeRequest,access:NativeLoadAccess)async throws->(Session,LoadSessionContext){
        try access.requireValid();guard request.accountID==access.accountID,request.epoch==access.epoch else{throw CareerDecisionFailure.contextChanged}
        let c=await broker.configuration;let scope=try JournalScope(applicationBase:c.applicationBase,accountID:request.accountID,allowDebugLoopbackHTTP:c.allowsInsecureLoopback)
        let selected:Session;if let old=sessions[scope.storageKey]{selected=old}else{selected=try Session(broker:broker,directory:directory,scope:scope);sessions[scope.storageKey]=selected}
        return(selected,try await selected.port.context(access:access))
    }
    public func perform(_ request:CareerDecisionBridgeRequest,access:NativeLoadAccess)async throws->CareerDecisionBridgeReply{
        let(selected,expected)=try await session(request,access:access);if request.action == .check{invalidateConfirmation()}
        guard !busy else{throw CareerDecisionFailure.busy};busy=true;defer{busy=false;activeFence?.invalidate();activeFence=nil}
        if let old=candidate,old.context != expected || old.viewID != access.viewID{invalidateConfirmation()}
        do{
            let reply:CareerDecisionBridgeReply
            switch request.action{
            case .status:reply=try await status(request,selected:selected,expected:expected,access:access)
            case .begin:
                invalidateConfirmation();let fence=NativeLoadFence();activeFence=fence;let ticket=generation
                let prior=try selected.admission.decisionSnapshot();guard prior?.acknowledged != false else{throw CareerDecisionFailure.unresolved}
                guard let weekly=try selected.admission.weeklySource(careerID:request.careerID),weekly.phase == .acknowledged else{throw CareerDecisionFailure.unresolved}
                try selected.admission.requireDecisionStageAvailable()
                let state=try await selected.port.pending(careerID:request.careerID,context:expected,access:access)
                let preview=try request.intent(scope:expected.scope,source:weekly,operationID:"00000000-0000-0000-0000-000000000000")
                try state.requireTarget(preview)
                let checkpoint=try selected.admission.decisionSource(careerID:request.careerID)?.intent.expectedVersion ?? weekly.intent.expectedVersion
                guard state.version>=checkpoint+1 else{throw CareerDecisionFailure.versionChanged}
                let intent=try request.intent(scope:expected.scope,source:weekly,operationID:operationID())
                guard intent.operationID != prior?.intent.operationID else{throw CareerDecisionFailure.unavailable}
                let created=try selected.admission.beginDecision(intent)
                do{
                    let original=try await selected.port.dispatch(created,context:expected,access:access)
                    try fence.requireValid();guard generation==ticket else{throw CareerDecisionFailure.staleConfirmation}
                    let latest=try await observe(selected,intent:intent,expected:expected,access:access)
                    guard original.effect==latest.receipt.effect,original.completedAt==latest.receipt.completedAt else{throw CareerDecisionFailure.unavailable}
                    try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch){
                        try selected.admission.acknowledgeDecision(latest){try Task.checkCancellation();try fence.requireValid();try access.requireValid()}
                    }
                }catch{try await selected.port.require(expected,access:access)}
                reply=try await status(request,selected:selected,expected:expected,access:access)
            case .check:
                let ticket=generation
                guard let snapshot=try selected.admission.decisionSnapshot(),!snapshot.acknowledged,snapshot.intent.careerID==request.careerID else{throw CareerDecisionFailure.unresolved}
                let observed=try await observe(selected,intent:snapshot.intent,expected:expected,access:access)
                guard generation==ticket else{throw CareerDecisionFailure.staleConfirmation};let token=try Self.confirmation()
                candidate=Candidate(observation:observed,context:expected,viewID:access.viewID,token:token,fence:NativeLoadFence(),intent:snapshot.intent)
                reply=CareerDecisionBridgeReply(request:request,phase:"unknown",reason:"decision_receipt_ready",confirmation:token)
            case .confirm:
                guard let stored=candidate,stored.context==expected,stored.viewID==access.viewID,stored.token==request.confirmationID,
                      stored.intent.careerID==request.careerID,try selected.admission.decisionSnapshot()?.intent==stored.intent else{throw CareerDecisionFailure.staleConfirmation}
                activeFence=stored.fence
                try await broker.acknowledgeNativeLoad(accountID:request.accountID,expectedEpoch:request.epoch){
                    try selected.admission.acknowledgeDecision(stored.observation){try Task.checkCancellation();try stored.fence.requireValid();try access.requireValid()}
                };candidate=nil;reply=try await status(request,selected:selected,expected:expected,access:access)
            case .resume:
                guard let source=try selected.admission.decisionSource(careerID:request.careerID),source.acknowledged,
                      try selected.admission.cycleStage(careerID:request.careerID) == .decision(source.intent.expectedVersion+1) else{throw CareerDecisionFailure.unresolved}
                try selected.admission.requireDecisionStageAvailable()
                let receipt=try await selected.port.receipt(source.intent,context:expected,access:access)
                let state=try await selected.port.pending(careerID:request.careerID,context:expected,access:access)
                guard receipt.completed,receipt.effect==source.receipt.effect,receipt.completedAt==source.receipt.completedAt,let effect=receipt.effect,
                      state.version==source.intent.expectedVersion+1,state.cash==effect.cashAfterMinorUnits,
                      state.expiredCount==effect.expiredContractCount,state.reviewedTrialists.count==effect.pendingAcademyReviewCount,
                      try selected.admission.decisionSnapshot()?.acknowledged != false,try selected.admission.decisionSource(careerID:request.careerID)==source,
                      let result=try MatchJSON.parse(receipt.rawJSON)["effect"] as? [String:Any]else{throw CareerDecisionFailure.versionChanged}
                try selected.admission.requireDecisionStageAvailable()
                reply=CareerDecisionBridgeReply(request:request,phase:"confirmed",result:["resultingVersion":state.version,"decision":result])
            }
            try await selected.port.require(expected,access:access);return reply
        }catch{
            if [.check,.confirm].contains(request.action){invalidateConfirmation()}
            if let safe=error as? CareerDecisionFailure{throw safe};throw CareerDecisionFailure.unavailable
        }
    }
    private func status(_ request:CareerDecisionBridgeRequest,selected:Session,expected:LoadSessionContext,access:NativeLoadAccess)async throws->CareerDecisionBridgeReply{
        switch try selected.admission.cycleStage(careerID:request.careerID) {
        case .recover(.decision):return CareerDecisionBridgeReply(request:request,phase:"unknown",reason:"decision_check_saved_outcome")
        case .recover,.match,.review:return CareerDecisionBridgeReply(request:request,phase:"empty")
        case .blockedOtherCareer,.unavailable:return CareerDecisionBridgeReply(request:request,phase:"unavailable",reason:"decision_other_command_pending")
        default:break
        }
        if let global=try selected.admission.decisionSnapshot(),!global.acknowledged{
            guard global.intent.careerID==request.careerID else{return CareerDecisionBridgeReply(request:request,phase:"unavailable",reason:"decision_other_career_pending")}
            return CareerDecisionBridgeReply(request:request,phase:"unknown",reason:"decision_check_saved_outcome")
        }
        // A historical decision must not hide an unresolved lower-family command's recovery.
        do{try selected.admission.requireDecisionStageAvailable()}catch JournalFailure.pendingOutcome{return CareerDecisionBridgeReply(request:request,phase:"empty")}
        if let retained=try selected.admission.decisionSource(careerID:request.careerID),retained.acknowledged{return CareerDecisionBridgeReply(request:request,phase:"confirmed")}
        guard let weekly=try selected.admission.weeklySource(careerID:request.careerID),weekly.phase == .acknowledged else{return CareerDecisionBridgeReply(request:request,phase:"empty")}
        let state=try await selected.port.pending(careerID:request.careerID,context:expected,access:access)
        guard state.version>=weekly.intent.expectedVersion+1 else{throw CareerDecisionFailure.versionChanged}
        return CareerDecisionBridgeReply(request:request,phase:state.hasEligibleTarget ? "due":"empty")
    }
    private func observe(_ selected:Session,intent:DecisionIntent,expected:LoadSessionContext,access:NativeLoadAccess)async throws->DecisionObservation{
        let lookup=try selected.admission.beginDecisionObservation()
        do{
            let receipt=try await selected.port.receipt(intent,context:expected,access:access);guard receipt.completed else{throw CareerDecisionFailure.unresolved}
            return try selected.admission.observeDecision(lookup,data:receipt.rawJSON)
        }catch{_=try? selected.admission.observeDecision(lookup,data:nil);throw error}
    }
    private static func confirmation()throws->String{
        var b=[UInt8](repeating:0,count:32);guard b.withUnsafeMutableBytes({SecRandomCopyBytes(kSecRandomDefault,$0.count,$0.baseAddress!)})==errSecSuccess else{throw CareerDecisionFailure.unavailable}
        return Data(b).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }
}
