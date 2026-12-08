import Foundation

public struct NativeDecisionSource: Equatable {
    public let intent: DecisionIntent
    public let receipt: DecisionReceipt
    public let revision: Int
    public let acknowledged: Bool
    public let expectedAcknowledgementRevision: Int
    public let acknowledgementRevision: Int?
}

// Exact per-operation outcomes, plus a per-career pointer published only after a durable acknowledgement.
final class NativeDecisionContinuation {
    private struct Record: Codable {
        let schema: Int; let scope: JournalScope; let careerID: Int; let sourceMatchOperationID: String
        let submission: Data; let digest: String; let receipt: Data; let revision: Int
        let acknowledged: Bool; let expectedAcknowledgementRevision: Int; let acknowledgementRevision: Int?
    }
    private struct Index: Codable {
        let schema: Int; let scope: JournalScope; let careerID: Int; let operationID: String
        let digest: String; let resultVersion: Int; let acknowledgementRevision: Int; let revision: Int
    }
    private struct Envelope: Codable { let payload: Data; let checksum: String }
    private let directory: URL
    private let scope: JournalScope
    private let careerID: Int
    private let index: AtomicJournalFile
    init(directory:URL,scope:JournalScope,careerID:Int) throws {
        guard JournalScope.validID(careerID) else {throw JournalFailure.invalidIntent}
        self.directory=directory;self.scope=scope;self.careerID=careerID
        index=try AtomicJournalFile(root:directory,key:"decision-latest-v1-"+scope.storageKey+"-career-\(careerID)")
    }
    private func file(_ operationID:String)throws->AtomicJournalFile{
        guard DecisionIntent.validUUID(operationID) else {throw JournalFailure.invalidIntent}
        let exact=journalSHA256(Data(operationID.utf8))
        return try AtomicJournalFile(root:directory,key:"decision-result-v1-"+scope.storageKey+"-\(careerID)-"+exact,maximumBytes:256*1024)
    }
    private func encoder()->JSONEncoder{let e=JSONEncoder();e.outputFormatting=[.sortedKeys,.withoutEscapingSlashes];return e}
    private func payload(_ data:Data)throws->Data{
        try MatchJSON.keys(MatchJSON.parse(data),["payload","checksum"],exact:true)
        let envelope=try JSONDecoder().decode(Envelope.self,from:data)
        guard envelope.checksum==journalSHA256(envelope.payload) else {throw JournalFailure.corrupt};return envelope.payload
    }
    private func encoded<T:Encodable>(_ value:T)throws->Data{
        let e=encoder();let p=try e.encode(value);return try e.encode(Envelope(payload:p,checksum:journalSHA256(p)))
    }
    private func read(_ f:AtomicJournalFile)throws->NativeDecisionSource?{
        guard let data=try f.read() else{return nil}
        do{
            let p=try payload(data);let o=try MatchJSON.parse(p)
            try MatchJSON.keys(o,["schema","scope","careerID","sourceMatchOperationID","submission","digest","receipt","revision","acknowledged","expectedAcknowledgementRevision","acknowledgementRevision"])
            let r=try JSONDecoder().decode(Record.self,from:p)
            guard try MatchJSON.integer(o["schema"])==1,r.scope==scope,try MatchJSON.integer(o["careerID"],min:1)==careerID,
                  try MatchJSON.integer(o["revision"],min:1,max:MatchJSON.max-1)==r.revision,
                  try MatchJSON.integer(o["expectedAcknowledgementRevision"],min:2,max:MatchJSON.max-1)==r.expectedAcknowledgementRevision else{throw JournalFailure.corrupt}
            let intent=try DecisionIntent(scope:scope,careerID:careerID,sourceMatchOperationID:r.sourceMatchOperationID,inputJSON:r.submission)
            guard intent.digest==r.digest,intent.submissionJSON==r.submission else{throw JournalFailure.corrupt}
            let receipt=try DecisionReceipt(data:r.receipt,matching:intent);guard receipt.completed else{throw JournalFailure.corrupt}
            if r.acknowledged{
                guard try MatchJSON.integer(o["acknowledgementRevision"],min:2)==r.expectedAcknowledgementRevision,r.acknowledgementRevision==r.expectedAcknowledgementRevision else{throw JournalFailure.corrupt}
            }else{guard r.acknowledgementRevision==nil else{throw JournalFailure.corrupt}}
            return NativeDecisionSource(intent:intent,receipt:receipt,revision:r.revision,acknowledged:r.acknowledged,
                expectedAcknowledgementRevision:r.expectedAcknowledgementRevision,acknowledgementRevision:r.acknowledgementRevision)
        }catch{throw JournalFailure.corrupt}
    }
    private func write(_ f:AtomicJournalFile,intent:DecisionIntent,receipt:DecisionReceipt,revision:Int,expected:Int,witness:Int?)throws{
        guard revision<MatchJSON.max else{throw JournalFailure.corrupt}
        try f.replace(encoded(Record(schema:1,scope:scope,careerID:careerID,sourceMatchOperationID:intent.sourceMatchOperationID,
            submission:intent.submissionJSON,digest:intent.digest,receipt:receipt.rawJSON,revision:revision,acknowledged:witness != nil,
            expectedAcknowledgementRevision:expected,acknowledgementRevision:witness)))
    }
    private func readIndex()throws->Index?{
        guard let data=try index.read() else{return nil}
        let p=try payload(data);let o=try MatchJSON.parse(p)
        try MatchJSON.keys(o,["schema","scope","careerID","operationID","digest","resultVersion","acknowledgementRevision","revision"],exact:true)
        let i=try JSONDecoder().decode(Index.self,from:p)
        guard try MatchJSON.integer(o["schema"])==1,i.scope==scope,try MatchJSON.integer(o["careerID"],min:1)==careerID,
              DecisionIntent.validUUID(i.operationID),try MatchEffect.hash(i.digest)==i.digest,
              try MatchJSON.integer(o["resultVersion"],min:2)==i.resultVersion,
              try MatchJSON.integer(o["acknowledgementRevision"],min:2)==i.acknowledgementRevision,
              try MatchJSON.integer(o["revision"],min:1,max:MatchJSON.max-1)==i.revision else{throw JournalFailure.corrupt};return i
    }
    func operation(_ operationID:String)throws->NativeDecisionSource?{
        let f=try file(operationID);return try f.locked{
            let value=try read(f);guard value==nil || value?.intent.operationID==operationID else{throw JournalFailure.corrupt};return value
        }
    }
    func latest()throws->NativeDecisionSource?{
        try index.locked{
            guard let i=try readIndex() else{return nil}
            let f=try file(i.operationID)
            return try f.locked{
                guard let r=try read(f),r.acknowledged,r.intent.operationID==i.operationID,r.intent.digest==i.digest,
                      r.intent.expectedVersion+1==i.resultVersion,r.acknowledgementRevision==i.acknowledgementRevision else{throw JournalFailure.corrupt};return r
            }
        }
    }
    func stage(intent:DecisionIntent,observation:DecisionObservation)throws{
        let f=try file(intent.operationID)
        try f.locked{
            guard intent.scope==scope,intent.careerID==careerID,observation.receipt.completed,
                  observation.revision>=1,observation.revision<MatchJSON.max-1 else{throw JournalFailure.mismatchedIntent}
            let receipt=try DecisionReceipt(data:observation.receipt.rawJSON,matching:intent);let old=try read(f)
            if let old{
                guard old.intent==intent,old.receipt.effect==receipt.effect,old.receipt.completedAt==receipt.completedAt,!old.acknowledged,
                      observation.revision+1>=old.expectedAcknowledgementRevision else{throw JournalFailure.pendingOutcome}
            }
            try write(f,intent:intent,receipt:receipt,revision:(old?.revision ?? 0)+1,expected:observation.revision+1,witness:nil)
        }
    }
    func witness(_ snapshot:DecisionJournalSnapshot)throws->NativeDecisionSource{
        let f=try file(snapshot.intent.operationID)
        return try f.locked{
            guard snapshot.acknowledged,let old=try read(f),old.intent==snapshot.intent,old.expectedAcknowledgementRevision==snapshot.revision else{throw JournalFailure.mismatchedIntent}
            if old.acknowledged{return old}
            try write(f,intent:old.intent,receipt:old.receipt,revision:old.revision+1,expected:old.expectedAcknowledgementRevision,witness:snapshot.revision)
            guard let r=try read(f) else{throw JournalFailure.persistenceFailed};return r
        }
    }
    func publish(_ source:NativeDecisionSource)throws->NativeDecisionSource{
        try index.locked{
            guard source.acknowledged,let witness=source.acknowledgementRevision,source.intent.scope==scope,source.intent.careerID==careerID else{throw JournalFailure.mismatchedIntent}
            let f=try file(source.intent.operationID)
            guard try f.locked({try read(f)})==source else{throw JournalFailure.mismatchedIntent}
            let old=try readIndex()
            if let old{
                if old.operationID==source.intent.operationID{
                    guard old.digest==source.intent.digest,old.resultVersion==source.intent.expectedVersion+1,old.acknowledgementRevision==witness else{throw JournalFailure.mismatchedIntent};return source
                }
                let previous=try file(old.operationID)
                guard let retained=try previous.locked({try read(previous)}),retained.acknowledged,
                      retained.intent.operationID==old.operationID,retained.intent.digest==old.digest,
                      retained.intent.expectedVersion+1==old.resultVersion,retained.acknowledgementRevision==old.acknowledgementRevision else{throw JournalFailure.corrupt}
                guard source.intent.expectedVersion>=old.resultVersion else{throw JournalFailure.staleReceipt}
            }
            let revision=(old?.revision ?? 0)+1;guard revision<MatchJSON.max else{throw JournalFailure.corrupt}
            try index.replace(encoded(Index(schema:1,scope:scope,careerID:careerID,operationID:source.intent.operationID,digest:source.intent.digest,
                resultVersion:source.intent.expectedVersion+1,acknowledgementRevision:witness,revision:revision)))
            return source
        }
    }
}
