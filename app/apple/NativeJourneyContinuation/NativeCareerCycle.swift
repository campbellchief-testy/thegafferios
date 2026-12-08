import Foundation

public struct NativeCareerCycleIdentity:Codable,Equatable {
    public let sourceOperationID:String
    public let intentDigest:String
    public let receiptIdentity:String
    public let reportIdentity:String
    public let resultVersion:Int
    public let acknowledgementRevision:Int
    init(_ source:NativeJourneySource)throws {
        guard source.phase != .staged,source.receipt.completed,let effect=source.receipt.effect,
              let ack=source.acknowledgementRevision,ack==source.expectedAcknowledgementRevision,
              source.intent.expectedVersion<MatchJSON.max else { throw JournalFailure.mismatchedIntent }
        sourceOperationID=source.intent.operationID;intentDigest=source.intent.digest
        let receipt=try MatchJSON.parse(source.receipt.rawJSON)
        receiptIdentity=journalSHA256(try JSONSerialization.data(withJSONObject:receipt,options:[.sortedKeys,.withoutEscapingSlashes]))
        reportIdentity=effect.reportIdentitySHA256;resultVersion=source.intent.expectedVersion+1;acknowledgementRevision=ack
    }
}
public struct NativeCareerCyclePointer:Codable,Equatable {
    public let scope:JournalScope
    public let careerID:Int
    public let revision:Int
    public let identity:NativeCareerCycleIdentity
}

// C1 storage only. Caller holds shared admission; no method dispatches or acknowledges a command.
// Pointer/plan locks may read retained files. Never call publication while retaining a source-file lock.
public final class NativeCareerCycle {
    private struct Envelope:Codable { let payload:Data;let checksum:String }
    private struct PointerRecord:Codable { let schema:Int;let pointer:NativeCareerCyclePointer }
    private struct Plan:Codable,Equatable {
        let schema:Int;let scope:JournalScope;let careerID:Int;let operationID:String;let intentDigest:String
        let predecessor:NativeCareerCyclePointer?
    }
    private let directory:URL
    public let scope:JournalScope
    public let careerID:Int
    private let pointer:AtomicJournalFile
    public init(directory:URL,scope:JournalScope,careerID:Int)throws {
        guard JournalScope.validID(careerID) else { throw JournalFailure.invalidIntent }
        self.directory=directory;self.scope=scope;self.careerID=careerID
        pointer=try AtomicJournalFile(root:directory,key:"career-cycle-v1-"+scope.storageKey+"-\(careerID)")
    }
    private func match(_ operation:String)throws->NativeJourneyContinuation {
        try NativeJourneyContinuation(directory:directory,scope:scope,careerID:careerID,retainedOperationID:operation)
    }
    private func weekly(_ operation:String)throws->NativeWeeklyContinuation {
        try NativeWeeklyContinuation(directory:directory,scope:scope,careerID:careerID,retainedSourceMatchOperationID:operation)
    }
    private func planFile(_ operation:String)throws->AtomicJournalFile {
        guard WeeklyIntent.validUUID(operation) else { throw JournalFailure.invalidIntent }
        return try AtomicJournalFile(root:directory,key:"cycle-plan-v1-"+scope.storageKey+"-\(careerID)-"+journalSHA256(Data(operation.utf8)))
    }
    private func unpack(_ bytes:Data)throws->Data {
        try MatchJSON.keys(MatchJSON.parse(bytes),["payload","checksum"],exact:true)
        let value=try JSONDecoder().decode(Envelope.self,from:bytes)
        guard value.checksum==journalSHA256(value.payload) else { throw JournalFailure.corrupt };return value.payload
    }
    private func encoded<T:Encodable>(_ value:T)throws->Data {
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys,.withoutEscapingSlashes]
        let payload=try encoder.encode(value);return try encoder.encode(Envelope(payload:payload,checksum:journalSHA256(payload)))
    }
    private func validate(_ value:NativeCareerCyclePointer)throws {
        guard value.scope==scope,value.careerID==careerID,value.revision>0,value.revision<MatchJSON.max,
              WeeklyIntent.validUUID(value.identity.sourceOperationID),value.identity.resultVersion>1,value.identity.resultVersion<=MatchJSON.max,
              value.identity.acknowledgementRevision>=2,value.identity.acknowledgementRevision<MatchJSON.max else { throw JournalFailure.corrupt }
        for digest in [value.identity.intentDigest,value.identity.receiptIdentity,value.identity.reportIdentity] { _=try MatchEffect.hash(digest) }
    }
    private func validateRawPointer(_ object:Any?,value:NativeCareerCyclePointer)throws {
        guard let p=object as? [String:Any],let s=p["scope"] as? [String:Any],let identity=p["identity"] as? [String:Any] else { throw JournalFailure.corrupt }
        try MatchJSON.keys(p,["scope","careerID","revision","identity"],exact:true)
        try MatchJSON.keys(s,["applicationBase","accountID"],exact:true)
        try MatchJSON.keys(identity,["sourceOperationID","intentDigest","receiptIdentity","reportIdentity","resultVersion","acknowledgementRevision"],exact:true)
        guard s["applicationBase"] as? String==scope.applicationBase,try MatchJSON.integer(s["accountID"],min:1)==scope.accountID,
              try MatchJSON.integer(p["careerID"],min:1)==careerID,
              try MatchJSON.integer(p["revision"],min:1,max:MatchJSON.max-1)==value.revision,
              try MatchJSON.integer(identity["resultVersion"],min:2)==value.identity.resultVersion,
              try MatchJSON.integer(identity["acknowledgementRevision"],min:2,max:MatchJSON.max-1)==value.identity.acknowledgementRevision else { throw JournalFailure.corrupt }
        try validate(value)
    }
    private func currentLocked()throws->NativeCareerCyclePointer? {
        guard let bytes=try pointer.read() else { return nil }
        let payload=try unpack(bytes);let object=try MatchJSON.parse(payload)
        try MatchJSON.keys(object,["schema","pointer"],exact:true)
        let record=try JSONDecoder().decode(PointerRecord.self,from:payload)
        guard try MatchJSON.integer(object["schema"])==1,let p=object["pointer"] as? [String:Any] else { throw JournalFailure.corrupt }
        try MatchJSON.keys(p,["scope","careerID","revision","identity"],exact:true)
        guard try MatchJSON.integer(p["careerID"],min:1)==careerID,
              try MatchJSON.integer(p["revision"],min:1,max:MatchJSON.max-1)==record.pointer.revision,
              let identity=p["identity"] as? [String:Any] else { throw JournalFailure.corrupt }
        try MatchJSON.keys(identity,["sourceOperationID","intentDigest","receiptIdentity","reportIdentity","resultVersion","acknowledgementRevision"],exact:true)
        _=try MatchJSON.integer(identity["resultVersion"],min:2)
        _=try MatchJSON.integer(identity["acknowledgementRevision"],min:2,max:MatchJSON.max-1)
        try validateRawPointer(object["pointer"],value:record.pointer)
        guard let source=try match(record.pointer.identity.sourceOperationID).snapshot(),
              try NativeCareerCycleIdentity(source)==record.pointer.identity else { throw JournalFailure.corrupt }
        return record.pointer
    }
    public func active()throws->NativeCareerCyclePointer? { try pointer.locked { try currentLocked() } }
    public func predecessor(of current:NativeCareerCyclePointer)throws->NativeCareerCyclePointer? {
        try pointer.locked {
            guard try currentLocked()==current else { throw JournalFailure.staleReceipt }
            return try predecessorLocked(current)
        }
    }
    public func predecessors(of current:NativeCareerCyclePointer,count:Int)throws->[NativeCareerCyclePointer] {
        try pointer.locked {
            guard count==1 || count==2 || count==3,try currentLocked()==current else { throw JournalFailure.staleReceipt }
            var result:[NativeCareerCyclePointer]=[],cursor=current
            for _ in 0..<count {
                guard let previous=try predecessorLocked(cursor) else { throw JournalFailure.corrupt }
                result.append(previous);cursor=previous
            }
            return result
        }
    }
    private func predecessorLocked(_ current:NativeCareerCyclePointer)throws->NativeCareerCyclePointer? {
            let file=try planFile(current.identity.sourceOperationID)
            guard let plan=try file.locked({try readPlan(file)}),plan.operationID==current.identity.sourceOperationID,
                  plan.intentDigest==current.identity.intentDigest else { throw JournalFailure.corrupt }
            guard let previous=plan.predecessor else {
                guard current.revision==1 else { throw JournalFailure.corrupt };return nil
            }
            guard previous.revision+1==current.revision,previous.identity.resultVersion<current.identity.resultVersion,
                  let source=try match(previous.identity.sourceOperationID).snapshot(),
                  try NativeCareerCycleIdentity(source)==previous.identity else { throw JournalFailure.corrupt }
            return previous
    }
    public func retainedMatch(operationID:String)throws->NativeJourneySource? { try match(operationID).snapshot() }
    public func retainedWeekly(sourceMatchOperationID:String)throws->NativeWeeklySource? { try weekly(sourceMatchOperationID).snapshot() }
    private func readPlan(_ file:AtomicJournalFile)throws->Plan? {
        guard let bytes=try file.read() else { return nil }
        let payload=try unpack(bytes);let object=try MatchJSON.parse(payload)
        try MatchJSON.keys(object,["schema","scope","careerID","operationID","intentDigest","predecessor"])
        let plan=try JSONDecoder().decode(Plan.self,from:payload)
        guard let rawScope=object["scope"] as? [String:Any] else { throw JournalFailure.corrupt }
        try MatchJSON.keys(rawScope,["applicationBase","accountID"],exact:true)
        guard try MatchJSON.integer(object["schema"])==1,plan.scope==scope,
              rawScope["applicationBase"] as? String==scope.applicationBase,
              try MatchJSON.integer(rawScope["accountID"],min:1)==scope.accountID,
              try MatchJSON.integer(object["careerID"],min:1)==careerID,WeeklyIntent.validUUID(plan.operationID) else { throw JournalFailure.corrupt }
        _=try MatchEffect.hash(plan.intentDigest)
        if let predecessor=plan.predecessor { try validateRawPointer(object["predecessor"],value:predecessor) }
        return plan
    }
    private func savePlan(intent:MatchIntent,expected:NativeCareerCyclePointer?)throws {
        guard intent.scope==scope,intent.careerID==careerID else { throw JournalFailure.mismatchedIntent }
        if let expected { try validate(expected) }
        let file=try planFile(intent.operationID)
        try file.locked {
            let plan=Plan(schema:1,scope:scope,careerID:careerID,operationID:intent.operationID,intentDigest:intent.digest,predecessor:expected)
            if let old=try readPlan(file) { guard old==plan else { throw JournalFailure.staleReceipt };return }
            try file.replace(encoded(plan))
        }
    }
    public func prepare(intent:MatchIntent,expectedPredecessor:NativeCareerCyclePointer?)throws {
        try pointer.locked {
            guard try currentLocked()==expectedPredecessor else { throw JournalFailure.staleReceipt }
            try savePlan(intent:intent,expected:expectedPredecessor)
        }
    }
    public func requirePredecessor(_ intent:MatchIntent)throws->NativeCareerCyclePointer? {
        try pointer.locked {
            let file=try planFile(intent.operationID)
            guard let plan=try file.locked({try readPlan(file)}),plan.operationID==intent.operationID,
                  plan.intentDigest==intent.digest,try currentLocked()==plan.predecessor else { throw JournalFailure.staleReceipt }
            return plan.predecessor
        }
    }
    public func stage(intent:MatchIntent,observation:MatchObservation,expectedPredecessor:NativeCareerCyclePointer?)throws {
        try pointer.locked {
            guard try currentLocked()==expectedPredecessor else { throw JournalFailure.staleReceipt }
            try savePlan(intent:intent,expected:expectedPredecessor)
        }
        // Pointer lock is released before taking the retained lock; this does not publish authority.
        try match(intent.operationID).stage(intent:intent,observation:observation)
    }
    public func witness(_ actualAcknowledgement:MatchJournalSnapshot)throws->NativeJourneySource {
        let file=try planFile(actualAcknowledgement.intent.operationID)
        guard let plan=try file.locked({try readPlan(file)}),plan.operationID==actualAcknowledgement.intent.operationID,
              plan.intentDigest==actualAcknowledgement.intent.digest else { throw JournalFailure.mismatchedIntent }
        let actual=try MatchJournal(root:directory,scope:scope).snapshot()
        let retained=try match(actualAcknowledgement.intent.operationID)
        if let old=try retained.snapshot(),old.phase != .staged,old.intent==actualAcknowledgement.intent,
           actualAcknowledgement.acknowledged,old.acknowledgementRevision==actualAcknowledgement.revision { return old }
        guard actual==actualAcknowledgement,actualAcknowledgement.acknowledged else { throw JournalFailure.mismatchedIntent }
        return try retained.witness(actualAcknowledgement)
    }
    public func publish(operationID:String)throws->NativeCareerCyclePointer {
        try pointer.locked {
            let file=try planFile(operationID)
            guard let plan=try file.locked({try readPlan(file)}),plan.operationID==operationID,
                  let source=try match(operationID).snapshot(),source.intent.digest==plan.intentDigest else { throw JournalFailure.mismatchedIntent }
            let identity=try NativeCareerCycleIdentity(source)
            let current=try currentLocked()
            let next=(plan.predecessor?.revision ?? 0)+1
            if let current,current.identity==identity {
                guard current.revision==next else { throw JournalFailure.staleReceipt };return current
            }
            guard current==plan.predecessor,next<MatchJSON.max else { throw JournalFailure.staleReceipt }
            if let current { guard identity.resultVersion>current.identity.resultVersion else { throw JournalFailure.staleReceipt } }
            let result=NativeCareerCyclePointer(scope:scope,careerID:careerID,revision:next,identity:identity)
            try pointer.replace(encoded(PointerRecord(schema:1,pointer:result)));return result
        }
    }
    // Legacy snapshots/copies and publication are sequential, never retained-lock -> pointer-lock.
    // Only the real existing account journal can complete an unwitnessed legacy record.
    public func importLegacy()throws->NativeCareerCyclePointer? {
        if let current=try active() { return current }
        let legacy=try NativeJourneyContinuation(directory:directory,scope:scope,careerID:careerID)
        guard let original=try legacy.snapshot() else { return nil }
        try pointer.locked { guard try currentLocked()==nil else { throw JournalFailure.staleReceipt };try savePlan(intent:original.intent,expected:nil) }
        let retained=try match(original.intent.operationID)
        guard var source=try retained.copyValidatedLegacy(from:legacy) else { throw JournalFailure.corrupt }
        if source.phase == .staged {
            guard let actual=try MatchJournal(root:directory,scope:scope).snapshot(),actual.acknowledged,actual.intent==source.intent else { return nil }
            source=try witness(actual)
        }
        let oldWeekly=try NativeWeeklyContinuation(directory:directory,scope:scope,careerID:careerID)
        let retainedWeekly=try weekly(source.intent.operationID)
        if var finance=try retainedWeekly.copyValidatedLegacy(from:oldWeekly) {
            if finance.phase == .staged,let actual=try WeeklyJournal(root:directory,scope:scope).snapshot(),actual.acknowledged,actual.intent==finance.intent {
                finance=try retainedWeekly.witness(actual)
            }
            if finance.phase == .acknowledged { source=try retained.settle(finance) }
            else { guard source.phase != .settled else { throw JournalFailure.corrupt } }
        } else { guard source.phase != .settled else { throw JournalFailure.corrupt } }
        return try publish(operationID:source.intent.operationID)
    }
}

public enum NativeCycleFamily:String { case load,match,weekly,decision,offerReview }
public struct NativeCyclePending:Equatable {
    public let scope:JournalScope;public let family:NativeCycleFamily;public let careerID:Int
    public init(scope:JournalScope,family:NativeCycleFamily,careerID:Int)throws {
        guard JournalScope.validID(careerID) else { throw JournalFailure.invalidIntent };self.scope=scope;self.family=family;self.careerID=careerID
    }
}
public enum NativeCycleStage:Equatable {
    case empty,unavailable,recover(NativeCycleFamily),blockedOtherCareer(NativeCycleFamily,Int)
    case match(Int),weekly(Int),decision(Int),review(Int)
}
public enum NativeCareerCycleResolver {
    // Typed snapshots from one shared-admission read. No file/network calls or mutable global caches.
    public static func resolve(scope:JournalScope,careerID:Int,active:NativeCareerCyclePointer?,match:NativeJourneySource?,
                               weekly:NativeWeeklySource?,decision:NativeDecisionSource?,pending:[NativeCyclePending],review:NativeOfferReviewSource? = nil)throws->NativeCycleStage {
        if pending.count>1 || pending.contains(where:{$0.scope != scope}) { return .unavailable }
        if let pending=pending.first { return pending.careerID==careerID ? .recover(pending.family):.blockedOtherCareer(pending.family,pending.careerID) }
        guard let active else { return .empty }
        guard active.scope==scope,active.careerID==careerID,let match,match.intent.scope==scope,match.intent.careerID==careerID,
              try NativeCareerCycleIdentity(match)==active.identity else { return .unavailable }
        let finance=weekly.flatMap { $0.intent.scope==scope && $0.intent.careerID==careerID && $0.intent.sourceMatchOperationID==active.identity.sourceOperationID ? $0:nil }
        if let finance {
            guard finance.phase == .acknowledged else { return .unavailable }
            let currentReview=review.flatMap { $0.acknowledged && $0.intent.scope==scope && $0.intent.careerID==careerID && $0.intent.sourceMatchOperationID==active.identity.sourceOperationID && $0.intent.weeklyOperationID==finance.intent.operationID ? $0:nil }
            if let decision,decision.acknowledged,decision.intent.scope==scope,decision.intent.careerID==careerID,
               decision.intent.sourceMatchOperationID==active.identity.sourceOperationID,decision.intent.weeklyOperationID==finance.intent.operationID {
                if let currentReview,currentReview.intent.expectedVersion>=decision.intent.expectedVersion+1 { return .review(currentReview.intent.expectedVersion+1) }
                return .decision(decision.intent.expectedVersion+1)
            }
            if let currentReview { return .review(currentReview.intent.expectedVersion+1) }
            return .weekly(finance.intent.expectedVersion+1)
        }
        return match.phase == .settled ? .unavailable:.match(active.identity.resultVersion)
    }
}
