import Foundation
import CoreFoundation

struct NativeDecisionPendingState{
    let version:Int;let cash:Int;let expiredCount:Int
    let expiredSeniorPlayers:Set<Int>;let reviewedTrialists:[String:Int]
    var hasEligibleTarget:Bool{!expiredSeniorPlayers.isEmpty || !reviewedTrialists.isEmpty}
    func requireTarget(_ intent:DecisionIntent)throws{
        guard intent.expectedVersion==version else{throw CareerDecisionFailure.versionChanged}
        if intent.action.contractAction{
            guard let key=intent.playerKey,expiredSeniorPlayers.contains(key)else{throw CareerDecisionFailure.targetChanged}
        }else{
            guard let key=intent.trialistKey,let remaining=reviewedTrialists[key],intent.action != .retainTrialist || remaining>0 else{throw CareerDecisionFailure.targetChanged}
        }
    }
}
private final class DecisionDispatchPermit{
    private let lock=NSLock();private var used=false
    func consume()throws{lock.lock();defer{lock.unlock()};guard !used else{throw CareerDecisionFailure.contextChanged};used=true}
}
final class NativeDecisionPort{
    let broker:NativeSessionBroker;let admission:NativeCommandAdmission;private let reads:NativeFirstFriendlyPort
    init(broker:NativeSessionBroker,admission:NativeCommandAdmission){self.broker=broker;self.admission=admission;reads=NativeFirstFriendlyPort(broker:broker,admission:admission)}
    private func boolean(_ value:Any?)throws->Bool{
        guard let n=value as? NSNumber,CFGetTypeID(n)==CFBooleanGetTypeID()else{throw CareerDecisionFailure.unavailable};return n.boolValue
    }
    func context(access:NativeLoadAccess)async throws->LoadSessionContext{try await reads.context(access:access)}
    func require(_ expected:LoadSessionContext,access:NativeLoadAccess)async throws{try await reads.require(expected,access:access)}
    private func projection(_ path:String,context:LoadSessionContext,access:NativeLoadAccess)async throws->[String:Any]{
        try await require(context,access:access)
        let reply=try await broker.perform(.read(path:path,accountID:context.scope.accountID,epoch:context.epoch));try await require(context,access:access)
        guard reply.status==200,reply.epoch==context.epoch,let data=try MatchJSON.parse(reply.body)["data"] as? [String:Any]else{throw CareerDecisionFailure.unavailable};return data
    }
    func pending(careerID:Int,context:LoadSessionContext,access:NativeLoadAccess)async throws->NativeDecisionPendingState{
        let before=try await reads.careerVersion(careerID:careerID,context:context,access:access)
        let economy=try await projection("/careers/\(careerID)/economy",context:context,access:access)
        let living=try await projection("/careers/\(careerID)/living-career",context:context,access:access)
        guard let finance=economy["finance"] as? [String:Any],let players=economy["squad_contracts"] as? [[String:Any]],players.count<=4096,
              let youth=living["youth"] as? [String:Any],let trialists=youth["trialists"] as? [[String:Any]],trialists.count<=1000 else{throw CareerDecisionFailure.unavailable}
        var keys=Set<Int>();var seniors=Set<Int>();var expiredCount=0
        for p in players{
            let key=try MatchJSON.integer(p["selection_key"]);guard keys.insert(key).inserted,let renewal=p["renewal"] as? [String:Any]else{throw CareerDecisionFailure.unavailable}
            let owned=try boolean(p["is_owned"]);let expired=try boolean(renewal["expired"]);let age=try MatchJSON.integer(p["age"])
            if owned && expired{expiredCount+=1;if age>=18{seniors.insert(key)}}
        }
        var seen=Set<String>();var pending:[String:Int]=[:]
        for t in trialists{
            guard let key=t["trialist_key"] as? String,key.range(of:"^[A-Za-z0-9._-]{1,50}\\z",options:.regularExpression) != nil,seen.insert(key).inserted else{throw CareerDecisionFailure.unavailable}
            let remaining=try MatchJSON.integer(t["trial_matches_remaining"]);_=try MatchJSON.integer(t["trial_matches_completed"])
            if try boolean(t["review_pending"]){pending[key]=remaining}
        }
        guard try MatchJSON.integer(youth["pending_review_count"])==pending.count,
              try await reads.careerVersion(careerID:careerID,context:context,access:access)==before else{throw CareerDecisionFailure.versionChanged}
        return NativeDecisionPendingState(version:before,cash:try MatchJSON.integer(finance["cash_minor_units"],min:-MatchJSON.max),expiredCount:expiredCount,
            expiredSeniorPlayers:seniors,reviewedTrialists:pending)
    }
    private func target(_ intent:DecisionIntent,context:LoadSessionContext)throws->NativeDecisionTarget{
        guard intent.scope==context.scope else{throw CareerDecisionFailure.contextChanged}
        return try NativeDecisionTarget(careerID:intent.careerID,sourceMatchOperationID:intent.sourceMatchOperationID,weeklyOperationID:intent.weeklyOperationID,
            operationID:intent.operationID,accountID:context.scope.accountID,epoch:context.epoch)
    }
    private func decoded(_ reply:BrokerReply,intent:DecisionIntent,context:LoadSessionContext)throws->DecisionReceipt{
        guard reply.status==200,reply.epoch==context.epoch,reply.body.count<=128*1024,let data=try MatchJSON.parse(reply.body)["data"] as? [String:Any]else{throw CareerDecisionFailure.unavailable}
        return try DecisionReceipt(data:JSONSerialization.data(withJSONObject:data,options:[.sortedKeys]),matching:intent)
    }
    func dispatch(_ created:DecisionJournalSnapshot,context:LoadSessionContext,access:NativeLoadAccess)async throws->DecisionReceipt{
        guard !created.acknowledged else{throw CareerDecisionFailure.unresolved};try await require(context,access:access)
        let intent=created.intent;let permit=DecisionDispatchPermit()
        let reply=try await broker.performNativeDecision(target(intent,context:context),submission:intent.submissionJSON){[self]in
            try admission.authorizeDecisionDispatch(intent:intent,revision:created.revision){try Task.checkCancellation();try access.requireValid();try permit.consume()}
        }
        try await require(context,access:access);let receipt=try decoded(reply,intent:intent,context:context)
        guard receipt.completed else{throw CareerDecisionFailure.unresolved};return receipt
    }
    func receipt(_ intent:DecisionIntent,context:LoadSessionContext,access:NativeLoadAccess)async throws->DecisionReceipt{
        try await require(context,access:access);let reply=try await broker.readNativeDecisionReceipt(target(intent,context:context))
        try await require(context,access:access);return try decoded(reply,intent:intent,context:context)
    }
}
