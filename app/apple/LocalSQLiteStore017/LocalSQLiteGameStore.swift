import Foundation
import Darwin

/// One locked capture. The binding is native-only, not a client revision substitute.
struct SQLiteStoreCapture {
    fileprivate init(account:LocalAccountSnapshot,currentReference:LocalCareerReference?,currentRecord:LocalCareerRecord?,stagedRecord:LocalCareerRecord?,draftScope:String,accountKey:String,genesisID:String,headHash:String,headSchemaVersion:Int64,manualSlots:[LocalNamedManualSlot],retiredCareers:[String:LocalCareerDeletion.Receipt],pendingCleanup:String?) { self.retiredCareers=retiredCareers;self.pendingCleanup=pendingCleanup; self.headSchemaVersion=headSchemaVersion;self.manualSlots=manualSlots;self.account=account;self.currentReference=currentReference;self.currentRecord=currentRecord;self.stagedRecord=stagedRecord;self.draftScope=draftScope;self.accountKey=accountKey;self.genesisID=genesisID;self.headHash=headHash }

    let account: LocalAccountSnapshot
    let currentReference: LocalCareerReference?
    let currentRecord: LocalCareerRecord?
    let stagedRecord: LocalCareerRecord?
    let draftScope: String
    let headSchemaVersion:Int64
    let manualSlots:[LocalNamedManualSlot]
    let retiredCareers:[String:LocalCareerDeletion.Receipt]
    let pendingCleanup:String?
    func sameRetirementState(as other:SQLiteStoreCapture)->Bool {retiredCareers == other.retiredCareers && pendingCleanup == other.pendingCleanup}
    func sameNamedState(as other:SQLiteStoreCapture)->Bool {headSchemaVersion == other.headSchemaVersion && manualSlots == other.manualSlots && sameRetirementState(as:other)}
    fileprivate let accountKey: String, genesisID: String, headHash: String
    func sameHead(as other:SQLiteStoreCapture) -> Bool { accountKey == other.accountKey && genesisID == other.genesisID && headHash == other.headHash && account.revision == other.account.revision }
    func sameNamespace(as other:SQLiteStoreCapture) -> Bool { accountKey == other.accountKey && genesisID == other.genesisID }
}
/// Recorded under the account lock before any opening claim/grant/witness write.
struct SQLiteOpeningWitness {
    fileprivate init(accountKey:String,genesisID:String,headHash:String,revision:Int64) {self.accountKey=accountKey;self.genesisID=genesisID;self.headHash=headHash;self.revision=revision}

    fileprivate let accountKey:String, genesisID:String, headHash:String
    fileprivate let revision:Int64
    func matches(_ capture:SQLiteStoreCapture) -> Bool {
        accountKey == capture.accountKey && genesisID == capture.genesisID && revision == capture.account.revision && headHash == capture.headHash
    }
}
/// Constructed only after the exact writer/reader encodings and both successor heads pass.
struct SQLitePreparedCommit {
    fileprivate init(command:LocalPendingCommand,result:LocalCareerRecord,capture:SQLiteStoreCapture,candidateBytes:Data,recovery:Bool) {self.command=command;self.result=result;self.capture=capture;self.candidateBytes=candidateBytes;self.recovery=recovery}

    let command: LocalPendingCommand
    let result: LocalCareerRecord
    fileprivate let capture: SQLiteStoreCapture
    fileprivate let candidateBytes: Data
    fileprivate let recovery: Bool
    var proofSource:SQLiteStoreCapture { capture }
    var candidateByteCount:Int {candidateBytes.count}
    func expectedReference() throws -> LocalCareerReference { try LocalCareerReference(record:result,revision:command.reservedRevision,blobHash:GameDataBundle.hash(candidateBytes)) }
}

/// Only this store can establish authenticated completed ancestry or bounded current interval ownership.
struct SQLiteOwnedBackendOperation {
    fileprivate init(record:LocalCareerRecord,descriptor:LocalBackendDescriptor,outcome:LocalBackendOutcome,command:LocalPendingCommand,reference:LocalCareerReference,capture:SQLiteStoreCapture){self.record=record;self.descriptor=descriptor;self.outcome=outcome;self.command=command;self.reference=reference;self.capture=capture}
    let record:LocalCareerRecord
    let descriptor:LocalBackendDescriptor
    let outcome:LocalBackendOutcome
    let command:LocalPendingCommand
    let reference:LocalCareerReference
    fileprivate let capture:SQLiteStoreCapture
    var accountKey:String{capture.accountKey}
    var genesisID:String{capture.genesisID}
    var publishedAccountRevision:Int64{command.reservedRevision+1}
    var observedAccountRevision:Int64{capture.account.revision}
}

/// Store-only proof of the exact two future heads, not a caller-supplied deleted/owned flag.
struct SQLitePreparedDeletion {
    fileprivate init(source:SQLiteStoreCapture,receipt:LocalCareerDeletion.Receipt,logicalHead:SQLiteAccountHead,logicalBytes:Data,completeHead:SQLiteAccountHead,completeBytes:Data){self.source=source;self.receipt=receipt;self.logicalHead=logicalHead;self.logicalBytes=logicalBytes;self.completeHead=completeHead;self.completeBytes=completeBytes}
    fileprivate let source:SQLiteStoreCapture
    let receipt:LocalCareerDeletion.Receipt
    fileprivate let logicalHead:SQLiteAccountHead,completeHead:SQLiteAccountHead
    fileprivate let logicalBytes:Data,completeBytes:Data
    fileprivate func matchesLogical(_ observed:SQLiteStoreCapture)->Bool {
        observed.sameNamespace(as:source) && observed.account.revision == receipt.removedRevision && observed.headHash == GameDataBundle.hash(logicalBytes)
    }
    fileprivate func provesCompletedReceipt(_ observed:SQLiteStoreCapture)->Bool {
        guard observed.sameNamespace(as:source),observed.account.revision>=receipt.cleanupRevision,let completed=try? receipt.completed(),observed.retiredCareers[receipt.careerID] == completed,
              observed.account.careers.allSatisfy({$0.careerID != receipt.careerID}),observed.account.currentCareerID != receipt.careerID,!observed.manualSlots.contains(where:{$0.reference.careerID == receipt.careerID}),observed.account.ledger.starts(with:source.account.ledger)else{return false}
        // A matching durable ORIGINAL receipt is causal evidence; merely a later head/read is not.
        for(id,old)in source.retiredCareers{guard observed.retiredCareers[id] == old else{return false}}
        return true
    }
}

struct SQLitePreparedLoad {
    fileprivate init(capture:SQLiteStoreCapture,careerID:String) {self.capture=capture;self.careerID=careerID}

    fileprivate let capture: SQLiteStoreCapture
    fileprivate let careerID: String
    var requestedCareerID:String {careerID}
}



/// Unselected S2 semantic backend. No importer, fallback, gameplay or selected controller wiring.
final class LocalSQLiteGameStore {
    static let headLimit = 1*1024*1024, blobLimit = 32*1024*1024
    private let accountKey:String,claims:LocalAccountClaimStore,namespace:URL,protection:SQLiteProtectionPolicy
    private let copiedOrigin:LocalCopiedSQLiteImportReceipt?
    private let liveOrigin:LocalSQLiteOriginReadReceipt?
    private let nativeOrigin:LocalNativeSQLiteOriginReceipt?
    private let fault:(SQLiteStoreFaultPoint)throws->Void
    private var connection:LocalSQLiteConnection?
    /// Pure syntax/value results only. Ownership, links, rows, heads and witnesses are never cached.
    private struct ParsedCandidate {
        let fields:[String:LocalJSONValue]
        // Schema1 schema-only peeks retain their original behavior; record validation stays at read/decode.
        let validatedRecord:LocalCareerRecord?
    }
    private struct CandidateParseEntry { let bytes:Data, parsed:ParsedCandidate }
    private var candidateParses:[CandidateParseEntry]=[]
    private var candidateParseBytes=0
    private func clearCandidateParses() { candidateParses.removeAll(keepingCapacity:true);candidateParseBytes=0 }
    /// Fixed FIFO: at most8 entries/32MiB actual RAW bytes, not a total parsed-value heap claim.
    private func rememberCandidate(_ parsed:ParsedCandidate,bytes:Data) {
        let limit=32*1024*1024
        guard bytes.count<=limit else{return}
        while !candidateParses.isEmpty && (candidateParses.count>=8 || candidateParseBytes>limit-bytes.count) {
            candidateParseBytes-=candidateParses.removeFirst().bytes.count
        }
        candidateParses.append(CandidateParseEntry(bytes:bytes,parsed:parsed));candidateParseBytes+=bytes.count
    }
    private func invalidatingCandidateParses<T>(_ body:()throws->T) rethrows -> T {
        clearCandidateParses();defer{clearCandidateParses()};return try body()
    }
    // Positive evidence only from THIS instance observing a successful normal EXTRA commit return.
    // A reopened/read-only successor is NOT evidence the rollback-journal/directory barrier completed.
    private var confirmedDurableHead:(genesis:String,revision:Int64,hash:String)?
    var databaseURL:URL { namespace.appendingPathComponent("game.sqlite") }
    #if GAFFER_SQLITE_S2_TESTING && GAFFER_SQLITE_S1_TESTING
    private var temporaryCapacityLimitForTesting=false
    // Fixed native-only disposable-root seam; absent from normal/device compilation.
    func constrainTemporaryCapacityForTesting() throws {
        guard protection == .temporaryTestPOSIX else{throw LocalStoreFailure.invalidInput}
        temporaryCapacityLimitForTesting=true
    }
    #endif
    init(root:URL,accountKey:String,claims:LocalAccountClaimStore,protection:SQLiteProtectionPolicy,fault:@escaping(SQLiteStoreFaultPoint)throws->Void = {_ in}) throws {
        guard root.isFileURL,LocalStoreCodec.isHash(accountKey),root.path == (try Self.physicalPath(root.path)) else{throw LocalStoreFailure.invalidInput}
        if let claim=try claims.load(accountKey:accountKey){guard claim.origin == .file else{throw LocalStoreFailure.claimUnavailable}}
        self.accountKey=accountKey;self.claims=claims;self.protection=protection;self.fault=fault;copiedOrigin=nil;liveOrigin=nil;nativeOrigin=nil
        namespace=root.appendingPathComponent("gaffer-sqlite-"+accountKey,isDirectory:true)
    }
    /// Only an actual verified copy receipt selects imported metadata and the fixed copied-data provider.
    init(copiedImport receipt:LocalCopiedSQLiteImportReceipt)throws {
        _=try LocalCopiedDirectory044.copyRoot(receipt.root)
        accountKey=receipt.format.accountKey;claims=receipt.claims;namespace=receipt.format.targetNamespace(root:receipt.root)
        protection = .temporaryTestPOSIX;fault={_ in};copiedOrigin=receipt;liveOrigin=nil;nativeOrigin=nil
    }
    /// Distinct privately inspected LIVE receipt; never a copied-data provider or import permission flag.
    init(liveOrigin receipt:LocalSQLiteOriginReadReceipt)throws {
        accountKey=receipt.format.accountKey;claims=receipt.claims;namespace=receipt.format.targetNamespace(root:receipt.root)
        protection = .complete;fault={_ in};copiedOrigin=nil;liveOrigin=receipt;nativeOrigin=nil
    }
    init(nativeOrigin receipt:LocalNativeSQLiteOriginReceipt)throws {
        accountKey=receipt.accountKey;claims=receipt.claims;namespace=try LocalAccountOriginFiles.target(root:receipt.root,accountKey:receipt.accountKey)
        protection = .complete;fault={_ in};copiedOrigin=nil;liveOrigin=nil;nativeOrigin=receipt
    }
    /// Called only for the initial native account step, never as a fallback from Load/resume.
    func openAccount(authorize: () throws -> Void = {}, recordOpening: ((SQLiteOpeningWitness) -> Void)? = nil) throws -> LocalAccountSnapshot {
        guard copiedOrigin==nil,liveOrigin==nil,nativeOrigin==nil || nativeOrigin?.permitsOriginalOpening==true else{throw LocalStoreFailure.claimUnavailable}
        return try locked(allowCreate:true) { try authorize(); return try ready(allowInitialize:true,recordOpening:recordOpening).head.snapshot }
    }
    func library() throws -> LocalAccountSnapshot { try locked { try coherent { $0.head.snapshot } } }
    func resumeCurrent() throws -> LocalCareerRecord {
        try locked { try coherent { state in guard let id = state.head.current, let ref = state.head.careers[id] else { throw LocalStoreFailure.noCurrentCareer }; return try read(ref,genesis:state.head.genesisID) } }
    }
    func reserve(action: LocalStoredAction, careerID: String, expectedRevision: Int64, input: LocalJSONValue, authorize: () throws -> Void = {}) throws -> LocalPendingCommand {
        try locked {
            let state = try ready(); try admit(state.head,expected:expectedRevision)
            guard copiedOrigin==nil,liveOrigin==nil,nativeOrigin==nil else{throw LocalBackendFailure.unavailable}
            guard !LocalBackendOperationCodec.isBackend(input) else{throw LocalBackendFailure.unavailable}
            let source: LocalCareerReference?
            if action == .createCareer { guard state.head.retiredCareers[careerID] == nil else{throw LocalCareerDeletion.Failure.conflict};guard state.head.careers[careerID] == nil else { throw LocalStoreFailure.invalidInput }; source = nil }
            else { guard state.head.current == careerID, let ref = state.head.careers[careerID] else { throw LocalStoreFailure.unknownCareer }; _ = try read(ref,genesis:state.head.genesisID); source = ref;try refuseLegacyTarget(ref) }
            guard state.head.revision <= LocalStoreCodec.maximumRevision-2 else { throw LocalStoreFailure.revisionExhausted }
            let p = try LocalPendingCommand(accountKey:accountKey,careerID:careerID,action:action,input:input,source:source,reservedRevision:state.head.revision+1)
            var next = state.head; next.pending = p; try authorize(); _ = try commit(next,after:state); return p
        }
    }
    func pendingWork() throws -> (command: LocalPendingCommand, source: LocalCareerRecord?)? {
        try locked { try coherent { state in guard let p = state.head.pending else { return nil };try refuseLegacy(p); return (p,try p.source.map{try read($0,genesis:state.head.genesisID)}) } }
    }
    func stage(_ record: LocalCareerRecord, for command: LocalPendingCommand, authorize: () throws -> Void = {}) throws {
        try locked {
            let state = try ready(); try require(command,state:state.head);try refuseLegacy(command); guard record.careerID == command.careerID else { throw LocalStoreFailure.invalidInput }
            // Reject every reference-reader constraint before an immutable result can trap this pending command.
            _ = try LocalCareerReference(record:record,revision:command.reservedRevision,blobHash:String(repeating:"0",count:64))
            let data = try LocalStoreCodec.wrap(candidate(record,command:command,genesis:state.head.genesisID),maximumBytes:Self.blobLimit)
            try authorize(); try stageBlob(command.candidateKey,data:data)
        }
    }
    func stagedResult(for command: LocalPendingCommand) throws -> LocalCareerRecord? {
        try locked { try coherent { state in try require(command,state:state.head);try refuseLegacy(command); guard let data = try blob(command.candidateKey) else { return nil }; return try decodeCandidate(data,command:command,genesis:state.head.genesisID) } }
    }
    func finish(_ command: LocalPendingCommand, authorize: () throws -> Void = {}) throws -> LocalAccountSnapshot {
        guard !LocalBackendOperationCodec.isBackend(command.input)else{throw LocalBackendFailure.unavailable}
        return try finishStored(command,authorize:authorize)
    }
    private func finishStored(_ command:LocalPendingCommand,authorize:()throws->Void)throws->LocalAccountSnapshot {
        try locked {
            let state = try ready(); try require(command,state:state.head)
            if !LocalBackendOperationCodec.isBackend(command.input){try refuseLegacy(command)}
            guard let data = try blob(command.candidateKey) else { throw LocalStoreFailure.pendingCommand }
            let record = try decodeCandidate(data,command:command,genesis:state.head.genesisID), ref = try LocalCareerReference(record:record,revision:command.reservedRevision,blobHash:GameDataBundle.hash(data))
            let next=try completionHead(state.head,command:command,reference:ref)
            try authorize(); return try commit(next,after:state).snapshot
        }
    }
    func loadCareer(_ id: String, expectedRevision: Int64, authorize: () throws -> Void = {}) throws -> LocalAccountSnapshot {
        try locked {
            let state = try ready(); try admit(state.head,expected:expectedRevision)
            let next = try loadHead(id,state:state)
            _ = try successor(next,after:state)
            try authorize(); return try commit(next,after:state).snapshot
        }
    }
    func captureCurrent(expectedAccountRevision: Int64? = nil) throws -> SQLiteStoreCapture {
        try locked { try coherent { state in
            if let expected = expectedAccountRevision { guard expected == state.head.revision else { throw LocalStoreFailure.staleRevision } }
            return try capture(state)
        } }
    }
    func readForAction(careerID: String, expectedAccountRevision: Int64) throws -> SQLiteStoreCapture {
        try locked { try coherent { state in
            try admit(state.head,expected:expectedAccountRevision)
            guard state.head.current == careerID else { throw LocalStoreFailure.unknownCareer }
            return try capture(state)
        } }
    }
    func requireCurrent(_ capture: SQLiteStoreCapture) throws {
        try locked { try match(capture,state:ready()) }
    }
    func preflight(capture: SQLiteStoreCapture, action: LocalStoredAction, careerID: String, input: LocalJSONValue, result: LocalCareerRecord) throws -> SQLitePreparedCommit {
        try locked {
            let state = try ready(); try match(capture,state:state); try admit(state.head,expected:capture.account.revision)
            guard copiedOrigin==nil,liveOrigin==nil,nativeOrigin==nil else{throw LocalBackendFailure.unavailable}
            guard !LocalBackendOperationCodec.isBackend(input)else{throw LocalBackendFailure.unavailable}
            guard result.careerID == careerID, state.head.revision <= LocalStoreCodec.maximumRevision-2 else { throw LocalStoreFailure.invalidInput }
            let source: LocalCareerReference?
            if action == .createCareer { guard state.head.retiredCareers[careerID] == nil else{throw LocalCareerDeletion.Failure.conflict};guard state.head.careers[careerID] == nil else { throw LocalStoreFailure.invalidInput }; source = nil }
            else { guard state.head.current == careerID, let ref = state.head.careers[careerID] else { throw LocalStoreFailure.unknownCareer };try refuseLegacyTarget(ref); source = ref }
            let command = try LocalPendingCommand(accountKey:accountKey,careerID:careerID,action:action,input:input,source:source,reservedRevision:state.head.revision+1)
            var reserved = state.head; reserved.pending = command
            let reservedBytes = try successor(reserved,after:state).bytes
            let reservedHead = try SQLiteAccountHead(json:LocalStoreCodec.unwrap(reservedBytes,maximumBytes:Self.headLimit))
            let prospective = State(head:reservedHead,hash:GameDataBundle.hash(reservedBytes),claim:state.claim,bytes:reservedBytes)
            let data = try preflightCompletion(result,command:command,state:prospective)
            return SQLitePreparedCommit(command:command,result:result,capture:capture,candidateBytes:data,recovery:false)
        }
    }
    /// No replacement inputs/reservation: validates the original pending completion with the same codecs.
    func preflightRecovery(capture: SQLiteStoreCapture, result: LocalCareerRecord) throws -> SQLitePreparedCommit {
        try locked {
            let state = try ready(); try match(capture,state:state)
            guard state.head.pendingCleanup == nil else{throw LocalCareerDeletion.Failure.cleanupPending}
            guard let command = state.head.pending else { throw LocalStoreFailure.pendingCommand };try refuseLegacy(command)
            let data = try preflightCompletion(result,command:command,state:state)
            if let existing = try blob(command.candidateKey) { guard existing == data else { throw LocalStoreFailure.corrupt } }
            return SQLitePreparedCommit(command:command,result:result,capture:capture,candidateBytes:data,recovery:true)
        }
    }
    func reservePrepared(_ prepared: SQLitePreparedCommit, authorize: () throws -> Void) throws -> LocalPendingCommand {
        try locked {
            let state = try ready(); try match(prepared.capture,state:state)
            guard !prepared.recovery else { throw LocalStoreFailure.invalidInput }
            try admit(state.head,expected:prepared.capture.account.revision)
            var next = state.head; next.pending = prepared.command
            // Recheck the shared writer before the authorization linearization point.
            _ = try successor(next,after:state)
            try authorize(); _ = try commit(next,after:state); return prepared.command
        }
    }
    func stagePrepared(_ prepared: SQLitePreparedCommit, authorize: () throws -> Void) throws {
        try locked {
            let state = try ready(); try require(prepared.command,state:state.head)
            guard state.head.genesisID == prepared.capture.genesisID else { throw LocalStoreFailure.staleRevision }
            // The exact immutable bytes passed both codecs/reference/completion-head validation before admission.
            try authorize()
            try stageBlob(prepared.command.candidateKey,data:prepared.candidateBytes)
        }
    }
    func preflightLoad(capture: SQLiteStoreCapture, careerID: String) throws -> SQLitePreparedLoad {
        try locked {
            let state = try ready(); try match(capture,state:state); try admit(state.head,expected:capture.account.revision)
            _ = try successor(loadHead(careerID,state:state),after:state)
            return SQLitePreparedLoad(capture:capture,careerID:careerID)
        }
    }
    func loadPrepared(_ prepared: SQLitePreparedLoad, authorize: () throws -> Void) throws -> LocalAccountSnapshot {
        try locked {
            let state = try ready(); try match(prepared.capture,state:state); try admit(state.head,expected:prepared.capture.account.revision)
            let next = try loadHead(prepared.careerID,state:state)
            _ = try successor(next,after:state)
            try authorize(); return try commit(next,after:state).snapshot
        }
    }
    private func loadHead(_ id: String, state: State) throws -> SQLiteAccountHead {
        guard let ref = state.head.careers[id] else { throw LocalStoreFailure.unknownCareer }
        _ = try read(ref,genesis:state.head.genesisID)
        guard state.head.balance > 0 else { throw LocalStoreFailure.insufficientCredits }
        var next = state.head; let revision = try following(state.head.revision)
        next.balance -= 1; next.current = id
        next.ledger.append(.object(["id":.string("load-\(revision)"),"revision":.integer(revision),"kind":.string("load"),"career_id":.string(id),"delta":.integer(-1),"balance":.integer(next.balance)]))
        return next
    }
    private func capture(_ state: State) throws -> SQLiteStoreCapture {
        let ref = state.head.current.flatMap{state.head.careers[$0]}
        let record = try ref.map{try read($0,genesis:state.head.genesisID)}
        let staged: LocalCareerRecord?
        if let p = state.head.pending, let data = try blob(p.candidateKey) { staged = try decodeCandidate(data,command:p,genesis:state.head.genesisID) } else { staged = nil }
        return SQLiteStoreCapture(account:state.head.snapshot,currentReference:ref,currentRecord:record,stagedRecord:staged,draftScope:GameDataBundle.hash(Data(("local-ui-drafts:v1|"+state.head.genesisID).utf8)),accountKey:accountKey,genesisID:state.head.genesisID,headHash:state.hash,headSchemaVersion:state.head.schemaVersion,manualSlots:state.head.manualSlots,retiredCareers:state.head.retiredCareers,pendingCleanup:state.head.pendingCleanup)
    }
    private func match(_ capture: SQLiteStoreCapture, state: State) throws {
        guard capture.accountKey == accountKey, capture.genesisID == state.head.genesisID, capture.headHash == state.hash, capture.account.revision == state.head.revision else { throw LocalStoreFailure.staleRevision }
    }
    private func preflightCompletion(_ result: LocalCareerRecord, command: LocalPendingCommand, state: State) throws -> Data {
        guard result.careerID == command.careerID else { throw LocalStoreFailure.invalidInput };try refuseLegacy(command)
        let data = try LocalStoreCodec.wrap(candidate(result,command:command,genesis:state.head.genesisID),maximumBytes:Self.blobLimit)
        _ = try decodeCandidate(data,command:command,genesis:state.head.genesisID)
        let ref = try LocalCareerReference(record:result,revision:command.reservedRevision,blobHash:GameDataBundle.hash(data))
        let completed=try completionHead(state.head,command:command,reference:ref)
        _ = try successor(completed,after:state,candidateData:data)
        return data
    }
    private struct State { let head: SQLiteAccountHead, hash: String, claim: LocalAccountClaim, bytes: Data }
    private struct DatabaseSnapshot {
        let empty:Bool,metadata:SQLiteMetadata?,current:SQLiteHead?,predecessor:SQLiteHead?
    }
    private func database(create:Bool = false) throws -> LocalSQLiteConnection {
        guard !create || (copiedOrigin==nil && liveOrigin==nil) else{throw LocalStoreFailure.claimUnavailable}
        if create,let native=nativeOrigin {guard native.permitsOriginalOpening,let claim=try claims.load(accountKey:accountKey),native.accepts(claim),claim.phase == .initializing else{throw LocalStoreFailure.claimUnavailable}}
        if let connection{return connection}
        let opened=try LocalSQLiteConnection(atTrustedURL:databaseURL,creationPolicy:create ? .createNew : .openExisting,protection:protection)
        #if GAFFER_SQLITE_S2_TESTING && GAFFER_SQLITE_S1_TESTING
        if temporaryCapacityLimitForTesting {try opened.constrainTemporaryDatabaseForFullTest()}
        #endif
        #if GAFFER_SQLITE_S2_TESTING
        opened.recoveryFaultForTesting={ point in
            switch point {
            case .beforeMainSync:try self.fault(.beforeRecoveryMainSync)
            case .afterMainSync:try self.fault(.afterRecoveryMainSync)
            case .afterDirectorySync:try self.fault(.afterRecoveryDirectorySync)
            }
        }
        #endif
        connection=opened;return opened
    }
    private func databaseSnapshot() throws -> DatabaseSnapshot? {
        var info=stat()
        if lstat(databaseURL.path,&info) != 0{guard errno==ENOENT else{throw LocalStoreFailure.inaccessible};return nil}
        let db=try database()
        return try db.withReadTransaction {
            let empty=try db.isLogicallyEmptyAndForeignKeysValid()
            return try DatabaseSnapshot(empty:empty,metadata:db.metadata(),current:db.head(.current),predecessor:db.head(.predecessor))
        }
    }
    private func validateMetadata(_ metadata:SQLiteMetadata?,genesis:String) throws {
        guard let m=metadata,LocalStoreCodec.isHash(m.accountKey),LocalStoreCodec.isID(m.genesisID),m.accountKey==accountKey,m.genesisID==genesis else{throw LocalStoreFailure.corrupt}
        if let origin=copiedOrigin {
            guard m.genesisID==origin.format.genesisID,m.importRevision==origin.format.sourceRevision,m.importHash==origin.format.sourceHeadHash,m.migrationComplete else{throw LocalStoreFailure.corrupt}
        }else if let origin=liveOrigin {
            guard m.genesisID==origin.format.genesisID,m.importRevision==origin.format.sourceRevision,m.importHash==origin.format.sourceHeadHash,m.migrationComplete else{throw LocalStoreFailure.corrupt}
        }else{guard m.importRevision==nil,m.importHash==nil,!m.migrationComplete else{throw LocalStoreFailure.corrupt}}
    }
    private func ready(allowInitialize:Bool = false,recordOpening:((SQLiteOpeningWitness)->Void)? = nil) throws -> State {
        if copiedOrigin != nil {
            guard !allowInitialize,let copied=try claims.load(accountKey:accountKey),copied.phase == .ready else{throw LocalStoreFailure.claimUnavailable}
        }
        var claim=try claims.load(accountKey:accountKey)
        if let origin=liveOrigin {guard let actual=claim,origin.accepts(actual),!allowInitialize else{throw LocalStoreFailure.claimUnavailable}}
        else if let native=nativeOrigin {guard let actual=claim,native.accepts(actual),(!allowInitialize ? actual.phase == .ready:native.permitsOriginalOpening) else{throw LocalStoreFailure.claimUnavailable}}
        else{guard claim == nil || claim?.origin == .file else{throw LocalStoreFailure.claimUnavailable}}
        var snapshot=try databaseSnapshot()
        if claim==nil {
            guard snapshot==nil || snapshot!.empty else{throw LocalStoreFailure.claimUnavailable}
            guard allowInitialize else{throw LocalStoreFailure.uninitialized}
            let added=try LocalAccountClaim(accountKey:accountKey,genesisID:UUID().uuidString.lowercased(),phase:.initializing,revision:0,headHash:nil)
            let row=try LocalSQLiteHeadCodec.row(SQLiteAccountHead.genesis(added))
            recordOpening?(SQLiteOpeningWitness(accountKey:accountKey,genesisID:added.genesisID,headHash:row.hash,revision:1))
            try claims.addInitializing(added);claim=added;try fault(.afterClaimAdd)
        }
        let old=claim!;guard old.accountKey==accountKey else{throw LocalStoreFailure.claimUnavailable}
        if old.phase == .initializing && snapshot?.current==nil {
            guard snapshot==nil || snapshot!.empty else{throw LocalStoreFailure.corrupt}
            let row=try LocalSQLiteHeadCodec.row(SQLiteAccountHead.genesis(old))
            recordOpening?(SQLiteOpeningWitness(accountKey:accountKey,genesisID:old.genesisID,headHash:row.hash,revision:1))
            let db=try database(create:snapshot==nil)
            try fault(.beforeGenesisCommit)
            try invalidatingCandidateParses {
                try db.withImmediateTransaction {
                    guard try db.isLogicallyEmptyAndForeignKeysValid() else{throw LocalStoreFailure.corrupt}
                    try db.insertMetadata(accountKey:accountKey,genesisID:old.genesisID)
                    try db.insertHead(row);try fault(.genesisWriteArmed)
                }
            }
            confirmedDurableHead=(old.genesisID,row.revision,row.hash)
            try fault(.afterGenesisCommit);snapshot=try databaseSnapshot()
        }
        guard let actual=snapshot,let row=actual.current else{throw LocalStoreFailure.corrupt}
        try validateMetadata(actual.metadata,genesis:old.genesisID)
        let head=try LocalSQLiteHeadCodec.decode(row),bytes=row.canonical,hash=row.hash
        guard head.accountKey==accountKey,head.genesisID==old.genesisID else{throw LocalStoreFailure.corrupt}
        try validateNamedSlots(head)
        if old.phase == .initializing {
            guard head.json==SQLiteAccountHead.genesis(old).json,actual.predecessor==nil else{throw LocalStoreFailure.corrupt}
        } else if head.revision==old.revision && hash==old.headHash {
            recordOpening?(SQLiteOpeningWitness(accountKey:accountKey,genesisID:head.genesisID,headHash:hash,revision:head.revision))
            return State(head:head,hash:hash,claim:old,bytes:bytes)
        } else {
            guard head.revision==old.revision+1,head.previousRevision==old.revision,head.previousHash==old.headHash,
                  let prior=actual.predecessor,prior.hash==old.headHash else{throw LocalStoreFailure.corrupt}
            let previous=try LocalSQLiteHeadCodec.decode(prior)
            guard previous.accountKey==accountKey,previous.genesisID==old.genesisID,previous.revision==old.revision else{throw LocalStoreFailure.corrupt}
            try validateTransition(previous,next:head,requirePurgedCleanup:true)
        }
        recordOpening?(SQLiteOpeningWitness(accountKey:accountKey,genesisID:head.genesisID,headHash:hash,revision:head.revision))
        let confirmed=confirmedDurableHead.map{$0.genesis==head.genesisID && $0.revision==head.revision && $0.hash==hash} ?? false
        if !confirmed {
            let db=try database()
            // Revalidate the whole proof in the SAME SQL read transaction retained through actual VFS+directory sync.
            try db.withReadTransaction {
                _ = try db.isLogicallyEmptyAndForeignKeysValid()
                try validateMetadata(db.metadata(),genesis:old.genesisID)
                guard let current=try db.head(.current),current==row else{throw LocalStoreFailure.staleRevision}
                if old.phase == .initializing {
                    guard head.json==SQLiteAccountHead.genesis(old).json,try db.head(.predecessor)==nil else{throw LocalStoreFailure.corrupt}
                } else {
                    guard let prior=try db.head(.predecessor),prior.hash==old.headHash else{throw LocalStoreFailure.corrupt}
                    let previous=try LocalSQLiteHeadCodec.decode(prior)
                    guard previous.accountKey==accountKey,previous.genesisID==old.genesisID,previous.revision==old.revision else{throw LocalStoreFailure.corrupt}
                    try validateTransition(previous,next:head,requirePurgedCleanup:true)
                }
                try db.synchronizeRecoveryHead(expected:current)
            }
        }
        let next=try old.followingReadyHead(revision:head.revision,headHash:hash)
        try fault(.beforeWitnessUpdate);try claims.replace(expected:old,with:next);try fault(.afterWitnessUpdate)
        return State(head:head,hash:hash,claim:next,bytes:bytes)
    }
    /// One read snapshot for head, metadata, current ref/blob and optional staged blob.
    private func coherent<T>(_ work:(State)throws->T) throws -> T {
        let state=try ready(),db=try database()
        return try db.withReadTransaction {
            _ = try db.isLogicallyEmptyAndForeignKeysValid()
            try validateMetadata(db.metadata(),genesis:state.head.genesisID)
            guard let current=try db.head(.current),current.canonical==state.bytes,current.hash==state.hash,current.revision==state.head.revision else{throw LocalStoreFailure.staleRevision}
            try validateNamedSlots(state.head)
            return try work(state)
        }
    }
    private func following(_ revision: Int64) throws -> Int64 { guard revision < LocalStoreCodec.maximumRevision else { throw LocalStoreFailure.revisionExhausted }; return revision+1 }
    private func commit(_ changed:SQLiteAccountHead,after state:State,purgeCareerID:String?=nil) throws -> SQLiteAccountHead {
        let encoded=try successor(changed,after:state),next=encoded.head,data=encoded.bytes,db=try database()
        // No private caller may publish cleanup-complete through the ordinary nonpurging commit path.
        if let id=state.head.pendingCleanup{guard purgeCareerID == id else{throw LocalStoreFailure.corrupt}}
        else{guard purgeCareerID == nil else{throw LocalStoreFailure.corrupt}}
        try fault(.beforeHeadTransaction)
        try invalidatingCandidateParses {
            try db.withImmediateTransaction {
                try validateMetadata(db.metadata(),genesis:state.head.genesisID)
                _ = try db.isLogicallyEmptyAndForeignKeysValid()
                try db.advanceHead(expectedRevision:state.head.revision,expectedHash:state.hash,expectedCanonical:state.bytes,next:SQLiteHead(role:.current,revision:next.revision,hash:GameDataBundle.hash(data),canonical:data))
                if let id=purgeCareerID {
                    guard state.head.pendingCleanup == id,let receipt=next.retiredCareers[id],!receipt.cleanupPending,next.pendingCleanup == nil else{throw LocalStoreFailure.corrupt}
                    guard let prior=try db.head(.predecessor),let current=try db.head(.current)else{throw LocalStoreFailure.corrupt}
                    try noDeletedReferences(LocalSQLiteHeadCodec.decode(prior),careerID:id);try noDeletedReferences(LocalSQLiteHeadCodec.decode(current),careerID:id)
                    _=try db.purgeCareerBlobs(careerID:id)
                }
                try fault(.headWriteArmed)
            }
        }
        confirmedDurableHead=(next.genesisID,next.revision,GameDataBundle.hash(data))
        try fault(.afterHeadCommit)
        let claim=try state.claim.followingReadyHead(revision:next.revision,headHash:GameDataBundle.hash(data))
        try fault(.beforeWitnessUpdate);try claims.replace(expected:state.claim,with:claim);try fault(.afterWitnessUpdate);return next
    }
    private func successor(_ changed: SQLiteAccountHead, after state: State, candidateData: Data? = nil) throws -> (head:SQLiteAccountHead,bytes:Data) {
        var next = changed; next.revision = try following(state.head.revision); next.previousRevision = state.head.revision; next.previousHash = state.hash
        _ = try SQLiteAccountHead(json:next.json); try validateTransition(state.head,next:next,candidateData:candidateData)
        return (next,try LocalStoreCodec.wrap(next.json))
    }
    private func validateTransition(_ old: SQLiteAccountHead, next: SQLiteAccountHead, candidateData: Data? = nil,requirePurgedCleanup:Bool=false) throws {
        guard old.accountKey == next.accountKey, old.genesisID == next.genesisID, next.revision == old.revision+1 else { throw LocalStoreFailure.corrupt }
        try validateNamedSlots(next,candidateData:candidateData)
        if try deletionTransition(old,next:next,requirePurged:requirePurgedCleanup){return}
        guard old.retiredCareers == next.retiredCareers,old.pendingCleanup == nil,next.pendingCleanup == nil else{throw LocalStoreFailure.corrupt}
        if old.pending == nil, let pending = next.pending {
            guard old.schemaVersion == next.schemaVersion,old.manualSlots == next.manualSlots else{throw LocalStoreFailure.corrupt}
            if LocalBackendOperationCodec.isBackend(pending.input){_=try LocalBackendOperationCodec.descriptor(pending.input)}else{try refuseLegacy(pending)}
            guard next.balance == old.balance, next.ledger == old.ledger, next.careers == old.careers, next.current == old.current,
                  pending.action == .createCareer ? (old.careers[pending.careerID] == nil && old.retiredCareers[pending.careerID] == nil) : (old.current == pending.careerID && pending.source == old.careers[pending.careerID]) else { throw LocalStoreFailure.corrupt }
        } else if let pending = old.pending, next.pending == nil {
            guard next.balance == old.balance, next.ledger == old.ledger, next.current == pending.careerID,
                  let ref = next.careers[pending.careerID], ref.revision == pending.reservedRevision else { throw LocalStoreFailure.corrupt }
            var others = next.careers; others.removeValue(forKey:pending.careerID)
            var previous = old.careers; previous.removeValue(forKey:pending.careerID)
            guard others == previous else { throw LocalStoreFailure.corrupt }
            guard let data = try candidateData ?? blob(ref.blobKey), GameDataBundle.hash(data) == ref.blobHash else { throw LocalStoreFailure.corrupt }
            let record = try decodeCandidate(data,command:pending,genesis:old.genesisID)
            let fields=try candidateFields(data)
            if fields["schema_version"] == .integer(2){try backendLinks(command:pending,outcome:LocalBackendOutcome(fields["outcome"]!),record:record,genesis:old.genesisID)}
            guard try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash) == ref else { throw LocalStoreFailure.corrupt }
            let expected=try completionHead(old,command:pending,reference:ref)
            guard next.schemaVersion == expected.schemaVersion,next.manualSlots == expected.manualSlots else{throw LocalStoreFailure.corrupt}
        } else if old.pending == nil && next.pending == nil {
            guard old.schemaVersion == next.schemaVersion,old.manualSlots == next.manualSlots else{throw LocalStoreFailure.corrupt}
            guard old.balance > 0, next.balance == old.balance-1, next.careers == old.careers, let current = next.current, old.careers[current] != nil,
                  next.ledger.count == old.ledger.count+1, Array(next.ledger.dropLast()) == old.ledger else { throw LocalStoreFailure.corrupt }
            let expected = LocalJSONValue.object(["id":.string("load-\(next.revision)"),"revision":.integer(next.revision),"kind":.string("load"),"career_id":.string(current),"delta":.integer(-1),"balance":.integer(next.balance)])
            guard next.ledger.last == expected else { throw LocalStoreFailure.corrupt }; _ = try read(old.careers[current]!,genesis:old.genesisID)
        } else { throw LocalStoreFailure.corrupt }
    }
    private func admit(_ head: SQLiteAccountHead, expected: Int64) throws { guard head.pendingCleanup == nil else{throw LocalCareerDeletion.Failure.cleanupPending};guard head.pending == nil else { throw LocalStoreFailure.pendingCommand }; guard head.revision == expected else { throw LocalStoreFailure.staleRevision } }
    private func require(_ p: LocalPendingCommand, state: SQLiteAccountHead) throws { guard state.pendingCleanup == nil else{throw LocalCareerDeletion.Failure.cleanupPending};guard state.pending == p, p.accountKey == accountKey, p.reservedRevision == state.revision else { throw LocalStoreFailure.staleRevision } }
    func preflightDeletion(capture:SQLiteStoreCapture,careerID:String)throws->SQLitePreparedDeletion {
        try locked {try coherent {state in
            try match(capture,state:state);try admit(state.head,expected:capture.account.revision)
            guard state.head.retiredCareers[careerID] == nil else{throw LocalCareerDeletion.Failure.conflict}
            return try deletionPreparation(state:state,careerID:careerID)
        }}
    }
    /// Reconstruct only the actual outstanding original deletion, never a replacement target or source.
    func preflightPendingDeletion(capture:SQLiteStoreCapture)throws->SQLitePreparedDeletion {
        try locked {try coherent {state in
            try match(capture,state:state)
            guard state.head.pending == nil,let id=state.head.pendingCleanup,let receipt=state.head.retiredCareers[id],receipt.cleanupPending,
                  let row=try database().head(.predecessor),row.revision == receipt.expectedRevision,row.hash == state.head.previousHash else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
            let previous=try LocalSQLiteHeadCodec.decode(row)
            try validateTransition(previous,next:state.head)
            let original=State(head:previous,hash:row.hash,claim:state.claim,bytes:row.canonical)
            let prepared=try deletionPreparation(state:original,careerID:id)
            guard prepared.logicalBytes == state.bytes else{throw LocalStoreFailure.corrupt};return prepared
        }}
    }
    func beginDeletion(_ prepared:SQLitePreparedDeletion,authorize:()throws->Void)throws {
        try locked {
            try requireDeletionOrigin(prepared.receipt.careerID)
            let state=try ready(),observed=try capture(state)
            if prepared.matchesLogical(observed) || prepared.provesCompletedReceipt(observed){try authorize();return}
            guard observed.sameHead(as:prepared.source)else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
            try admit(state.head,expected:prepared.receipt.expectedRevision)
            guard try successor(prepared.logicalHead,after:state).bytes == prepared.logicalBytes else{throw LocalStoreFailure.corrupt}
            try authorize();_=try commit(prepared.logicalHead,after:state)
            // Commit returned and its witness was updated; this is still only logical deletion.
            guard prepared.matchesLogical(try capture(ready()))else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
        }
    }
    func finishDeletion(_ prepared:SQLitePreparedDeletion,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        try locked {
            try requireDeletionOrigin(prepared.receipt.careerID)
            // ready() repairs/verifies the FIRST head witness before any row can be purged.
            let state=try ready(),observed=try capture(state)
            if prepared.provesCompletedReceipt(observed){return try completedDeletion(state:state,receipt:prepared.receipt.completed(),already:true,authorize:authorize)}
            guard prepared.matchesLogical(observed),state.head.pending == nil,state.head.pendingCleanup == prepared.receipt.careerID,
                  try successor(prepared.completeHead,after:state).bytes == prepared.completeBytes else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
            try authorize();_=try commit(prepared.completeHead,after:state,purgeCareerID:prepared.receipt.careerID)
            let completed=try ready()
            guard prepared.provesCompletedReceipt(try capture(completed))else{throw LocalCareerDeletion.Failure.unresolvedAttempt}
            return try completedDeletion(state:completed,receipt:prepared.receipt.completed(),already:false,authorize:authorize)
        }
    }
    func readCompletedDeletion(capture:SQLiteStoreCapture,careerID:String,expectedRevision:Int64,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        try locked {try coherent {state in
            try match(capture,state:state)
            guard let receipt=state.head.retiredCareers[careerID],receipt.expectedRevision == expectedRevision else{throw LocalCareerDeletion.Failure.conflict}
            return try completedDeletion(state:state,receipt:receipt,already:true,authorize:authorize)
        }}
    }
    private func completedDeletion(state:State,receipt:LocalCareerDeletion.Receipt,already:Bool,authorize:()throws->Void)throws->LocalCareerDeletion.Result {
        try requireDeletionOrigin(receipt.careerID)
        guard !receipt.cleanupPending,state.head.retiredCareers[receipt.careerID] == receipt,state.head.revision>=receipt.cleanupRevision else{throw LocalCareerDeletion.Failure.cleanupPending}
        try noDeletedReferences(state.head,careerID:receipt.careerID)
        guard try database().countCareerBlobs(careerID:receipt.careerID) == 0 else{throw LocalStoreFailure.corrupt}
        try authorize();return LocalCareerDeletion.Result(receipt:receipt,observedAccountRevision:state.head.revision,alreadyCompleted:already)
    }
    private func deletionPreparation(state:State,careerID:String)throws->SQLitePreparedDeletion {
        try requireDeletionOrigin(careerID)
        guard state.head.pending == nil,state.head.pendingCleanup == nil,state.head.retiredCareers[careerID] == nil,let ref=state.head.careers[careerID]else{throw LocalStoreFailure.unknownCareer}
        _=try read(ref,genesis:state.head.genesisID);try validateNamedSlots(state.head)
        let receipt=try LocalCareerDeletion.Receipt(careerID:careerID,expectedRevision:state.head.revision,cleanupPending:true)
        var removal=state.head;removal.schemaVersion=3;removal.careers.removeValue(forKey:careerID);removal.manualSlots.removeAll{$0.reference.careerID == careerID}
        if removal.current == careerID{removal.current=nil}
        removal.retiredCareers[careerID]=receipt;removal.pendingCleanup=careerID
        let logical=try successor(removal,after:state)
        let logicalState=State(head:logical.head,hash:GameDataBundle.hash(logical.bytes),claim:state.claim,bytes:logical.bytes)
        var cleanup=logical.head;cleanup.retiredCareers[careerID]=try receipt.completed();cleanup.pendingCleanup=nil
        let complete=try successor(cleanup,after:logicalState)
        return SQLitePreparedDeletion(source:try capture(state),receipt:receipt,logicalHead:logical.head,logicalBytes:logical.bytes,completeHead:complete.head,completeBytes:complete.bytes)
    }
    /// Head transitions are exact value effects; cleanup validation never needs already-purged target worlds.
    private func deletionTransition(_ old:SQLiteAccountHead,next:SQLiteAccountHead,requirePurged:Bool)throws->Bool {
        if let id=old.pendingCleanup {
            guard let receipt=old.retiredCareers[id],receipt.cleanupPending,old.pending == nil,next.pending == nil,next.revision == receipt.cleanupRevision else{throw LocalStoreFailure.corrupt}
            var expected=old;expected.retiredCareers[id]=try receipt.completed();expected.pendingCleanup=nil
            expected.revision=next.revision;expected.previousRevision=old.revision;expected.previousHash=next.previousHash
            guard expected.json == next.json else{throw LocalStoreFailure.corrupt}
            try noDeletedReferences(old,careerID:id);try noDeletedReferences(next,careerID:id)
            if requirePurged{guard try database().countCareerBlobs(careerID:id) == 0 else{throw LocalStoreFailure.corrupt}}
            return true
        }
        if let id=next.pendingCleanup {
            guard old.pending == nil,next.pending == nil,old.retiredCareers[id] == nil,let ref=old.careers[id],let receipt=next.retiredCareers[id],receipt.cleanupPending,receipt.expectedRevision == old.revision,receipt.removedRevision == next.revision else{throw LocalStoreFailure.corrupt}
            _=try read(ref,genesis:old.genesisID);try validateNamedSlots(old)
            var expected=old;expected.schemaVersion=3;expected.careers.removeValue(forKey:id);expected.manualSlots.removeAll{$0.reference.careerID == id}
            if expected.current == id{expected.current=nil}
            expected.retiredCareers[id]=receipt;expected.pendingCleanup=id
            expected.revision=next.revision;expected.previousRevision=old.revision;expected.previousHash=next.previousHash
            guard expected.json == next.json else{throw LocalStoreFailure.corrupt}
            try noDeletedReferences(next,careerID:id);return true
        }
        return false
    }
    private func noDeletedReferences(_ head:SQLiteAccountHead,careerID:String)throws {
        guard head.careers[careerID] == nil,head.current != careerID,!head.careers.values.contains(where:{$0.careerID == careerID}),!head.manualSlots.contains(where:{$0.reference.careerID == careerID}),head.pending?.careerID != careerID,head.pending?.source?.careerID != careerID else{throw LocalStoreFailure.corrupt}
    }

    // Backend-only admission; the legacy encoder remains schema1 and is never used here.
    func preflightBackend(capture:SQLiteStoreCapture,descriptor:LocalBackendDescriptor,result:LocalCareerRecord,outcome:LocalBackendOutcome)throws->SQLitePreparedCommit {
        try locked {
            let state=try ready();try match(capture,state:state);try admit(state.head,expected:capture.account.revision)
            guard state.head.revision<=LocalStoreCodec.maximumRevision-2,result.careerID == (try LocalBackendOperationCodec.operationParts(descriptor.operationID)).career else{throw LocalStoreFailure.invalidInput}
            let source:LocalCareerReference?,action:LocalStoredAction
            if descriptor.request.creationArguments != nil {guard state.head.careers[result.careerID] == nil else{throw LocalStoreFailure.invalidInput};source=nil;action = .createCareer}
            else{
                guard state.head.current == result.careerID,let ref=state.head.careers[result.careerID]else{throw LocalStoreFailure.unknownCareer}
                if case let .adoptLegacy(expected)=descriptor.request {guard expected == ref else{throw LocalBackendFailure.conflict};_=try legacyRecord(ref,genesis:state.head.genesisID)}
                else{_=try backendFields(ref,genesis:state.head.genesisID)}
                source=ref;action = .saveCareer
            }
            let command=try LocalPendingCommand(accountKey:accountKey,careerID:result.careerID,action:action,input:LocalBackendOperationCodec.descriptor(descriptor),source:source,reservedRevision:state.head.revision+1)
            guard command.candidateKey == descriptor.operationID,try blob(command.candidateKey) == nil else{throw LocalBackendFailure.conflict}
            var reserved=state.head;reserved.pending=command
            let encoded=try successor(reserved,after:state),prospective=State(head:encoded.head,hash:GameDataBundle.hash(encoded.bytes),claim:state.claim,bytes:encoded.bytes)
            let bytes=try preflightBackendCompletion(result,command:command,outcome:outcome,state:prospective)
            return SQLitePreparedCommit(command:command,result:result,capture:capture,candidateBytes:bytes,recovery:false)
        }
    }
    func preflightRecoveryBackend(capture:SQLiteStoreCapture,result:LocalCareerRecord,outcome:LocalBackendOutcome)throws->SQLitePreparedCommit {
        try locked {
            let state=try ready();try match(capture,state:state)
            guard state.head.pendingCleanup == nil else{throw LocalCareerDeletion.Failure.cleanupPending}
            guard let command=state.head.pending,LocalBackendOperationCodec.isBackend(command.input)else{throw LocalBackendFailure.unavailable}
            let bytes=try preflightBackendCompletion(result,command:command,outcome:outcome,state:state)
            if let existing=try blob(command.candidateKey){guard existing == bytes else{throw LocalStoreFailure.corrupt}}
            return SQLitePreparedCommit(command:command,result:result,capture:capture,candidateBytes:bytes,recovery:true)
        }
    }
    /// Exact existing staged bytes; no replacement command/outcome or gameplay recomputation.
    func stagedBackend(capture:SQLiteStoreCapture)throws->SQLitePreparedCommit? {
        try locked {try coherent { state in
            try match(capture,state:state)
            guard let command=state.head.pending,LocalBackendOperationCodec.isBackend(command.input)else{throw LocalBackendFailure.unavailable}
            guard let bytes=try blob(command.candidateKey)else{return nil}
            let d=try candidateFields(bytes),record=try decodeCandidate(bytes,command:command,genesis:state.head.genesisID)
            guard d["schema_version"] == .integer(2)else{throw LocalStoreFailure.corrupt}
            let outcome=try LocalBackendOutcome(d["outcome"]!)
            guard try preflightBackendCompletion(record,command:command,outcome:outcome,state:state) == bytes else{throw LocalStoreFailure.corrupt}
            return SQLitePreparedCommit(command:command,result:record,capture:capture,candidateBytes:bytes,recovery:true)
        }}
    }
    func finishBackend(_ command:LocalPendingCommand,authorize:()throws->Void)throws->LocalAccountSnapshot {
        guard LocalBackendOperationCodec.isBackend(command.input)else{throw LocalBackendFailure.unavailable}
        return try finishStored(command,authorize:authorize)
    }
    /// Fixed-key peek FIRST. Only an existing row pays historical ancestry cost.
    func ownedBackendOperation(careerID:String,operationID:String)throws->SQLiteOwnedBackendOperation? {
        try locked {try coherent { state in
            let parts=try LocalBackendOperationCodec.operationParts(operationID)
            guard parts.career == careerID else{throw LocalBackendFailure.invalidRequest}
            guard let data=try blob(operationID)else{return nil}
            let found=try parsedCandidate(data),foundFields=found.fields
            guard foundFields["schema_version"] == .integer(2)else{throw LocalBackendFailure.unavailable}
            if state.head.pending?.candidateKey == operationID{throw LocalStoreFailure.pendingCommand}
            let original=try LocalPendingCommand(json:foundFields["command"]!)
            if case let .manualSave(name,_)=try LocalBackendOperationCodec.descriptor(original.input).request {
                guard let slot=state.head.manualSlots.first(where:{LocalNamedManualSaves.sameName($0.name,name)}),slot.reference.blobKey == operationID else{throw LocalBackendFailure.conflict}
                try validateNamedSlot(slot,head:state.head)
                return try owned(slot.reference,fields:found,state:state)
            }
            guard var ref=state.head.careers[careerID]else{throw LocalBackendFailure.unavailable}
            var bytesRead=0,visited=0
            while true {
                visited += 1;guard visited<=4096 else{throw LocalStoreFailure.unsupportedSize}
                let parsed=try backendFields(ref,genesis:state.head.genesisID),fields=parsed.fields
                let record=parsed.validatedRecord!,command=try LocalPendingCommand(json:fields["command"]!)
                bytesRead += try LocalStoreCodec.bytes(record.json,maximumBytes:Self.blobLimit).count
                guard bytesRead<=128*1024*1024 else{throw LocalStoreFailure.unsupportedSize}
                if ref.blobKey == operationID {
                    guard ref.blobHash == GameDataBundle.hash(data)else{throw LocalStoreFailure.corrupt}
                    return try owned(ref,fields:parsed,state:state)
                }
                if case let .adoptLegacy(expected)=try LocalBackendOperationCodec.descriptor(command.input).request {
                    guard command.source == expected else{throw LocalStoreFailure.corrupt}
                    _=try legacyRecord(expected,genesis:state.head.genesisID)
                    throw LocalBackendFailure.unavailable // authenticated legacy terminal, not a V2 owned operation
                }
                guard ref.revision>parts.revision,let prior=command.source,prior.careerID == careerID,prior.revision<ref.revision else{throw LocalBackendFailure.unavailable}
                ref=prior
            }
        }}
    }
    func legacyAdoptionSource(capture:SQLiteStoreCapture,expected:LocalCareerReference)throws->LocalCareerRecord {
        try locked {try coherent {state in
            try match(capture,state:state)
            guard state.head.pending == nil else{throw LocalLegacyContinuation.Failure.originalRecoveryRequired}
            try admit(state.head,expected:capture.account.revision)
            guard state.head.current == expected.careerID,state.head.careers[expected.careerID] == expected else{throw LocalBackendFailure.conflict}
            return try legacyRecord(expected,genesis:state.head.genesisID)
        }}
    }
    /// Original descriptor only; never manufacture an owned V2 proof for its historical V1 source.
    func pendingLegacyAdoptionSource(capture:SQLiteStoreCapture)throws->LocalCareerRecord {
        try locked {try coherent {state in
            try match(capture,state:state)
            guard state.head.pendingCleanup == nil,let p=state.head.pending,LocalBackendOperationCodec.isBackend(p.input),
                  case let .adoptLegacy(expected)=try LocalBackendOperationCodec.descriptor(p.input).request,
                  p.source == expected,state.head.current == p.careerID,state.head.careers[p.careerID] == expected else{throw LocalLegacyContinuation.Failure.originalRecoveryRequired}
            return try legacyRecord(expected,genesis:state.head.genesisID)
        }}
    }
    private func legacyRecord(_ ref:LocalCareerReference,genesis:String)throws->LocalCareerRecord {
        let record=try read(ref,genesis:genesis)
        guard let data=try blob(ref.blobKey),GameDataBundle.hash(data) == ref.blobHash,try candidateFields(data)["schema_version"] == .integer(1)else{throw LocalLegacyContinuation.Failure.unsupportedRecord}
        try LocalLegacyContinuation.validateLegacy(record);return record
    }
    func currentBackend(capture:SQLiteStoreCapture)throws->SQLiteOwnedBackendOperation? {
        try locked {try coherent {state in
            try match(capture,state:state)
            guard let ref=capture.currentReference else{return nil}
            return try owned(ref,fields:backendFields(ref,genesis:state.head.genesisID),state:state)
        }}
    }
    /// A pending command's source is the exact currently owned predecessor; no caller reference input.
    func pendingBackendSource(capture:SQLiteStoreCapture)throws->SQLiteOwnedBackendOperation? {
        try locked {try coherent {state in
            try match(capture,state:state)
            guard let p=state.head.pending,LocalBackendOperationCodec.isBackend(p.input)else{throw LocalBackendFailure.unavailable}
            guard let ref=p.source else{return nil}
            guard state.head.careers[p.careerID] == ref else{throw LocalStoreFailure.corrupt}
            return try owned(ref,fields:backendFields(ref,genesis:state.head.genesisID),state:state)
        }}
    }
    func activeBackendSources(_ proof:SQLiteOwnedBackendOperation)throws->(match:SQLiteOwnedBackendOperation?,weekly:SQLiteOwnedBackendOperation?) {
        try locked {try coherent {state in
            try match(proof.capture,state:state)
            guard state.head.careers[proof.record.careerID] == proof.reference else{throw LocalStoreFailure.staleRevision}
            func resolve(_ key:String)throws->SQLiteOwnedBackendOperation? {
                let value=proof.outcome.value[key]!
                if value == .null{return nil}
                if value == .string("self"){return proof}
                let ref=try LocalCareerReference(json:value)
                guard ref.careerID == proof.reference.careerID,ref.revision<proof.reference.revision else{throw LocalStoreFailure.corrupt}
                return try owned(ref,fields:backendFields(ref,genesis:state.head.genesisID),state:state)
            }
            let m=try resolve("active_match"),w=try resolve("active_weekly")
            if let m{guard m.descriptor.request.family == "match"else{throw LocalStoreFailure.corrupt};_=try LocalOwnedMatchSummary.validateMatch(m)}
            if let w{guard w.descriptor.request.family == "weekly",let m,w.outcome.value["source_match"] == .string(m.descriptor.operationID)else{throw LocalStoreFailure.corrupt}}
            return(m,w)
        }}
    }
    func requireOwnedBackendCurrent(_ proof:SQLiteOwnedBackendOperation)throws {try requireCurrent(proof.capture)}
    private func owned(_ ref:LocalCareerReference,fields parsed:ParsedCandidate,state:State)throws->SQLiteOwnedBackendOperation {
        let fields=parsed.fields,record=parsed.validatedRecord!
        let command=try LocalPendingCommand(json:fields["command"]!),descriptor=try LocalBackendOperationCodec.descriptor(command.input),outcome=try LocalBackendOutcome(fields["outcome"]!)
        guard command.reservedRevision<state.head.revision,descriptor.operationID == ref.blobKey else{throw LocalStoreFailure.corrupt}
        return SQLiteOwnedBackendOperation(record:record,descriptor:descriptor,outcome:outcome,command:command,reference:ref,capture:try capture(state))
    }
    private func backendFields(_ ref:LocalCareerReference,genesis:String)throws->ParsedCandidate {
        let parsed=try readCandidate(ref,genesis:genesis)
        guard parsed.fields["schema_version"] == .integer(2)else{throw LocalBackendFailure.unavailable};return parsed
    }
    private func preflightBackendCompletion(_ record:LocalCareerRecord,command:LocalPendingCommand,outcome:LocalBackendOutcome,state:State)throws->Data {
        guard record.careerID == command.careerID else{throw LocalStoreFailure.invalidInput}
        try backendLinks(command:command,outcome:outcome,record:record,genesis:state.head.genesisID)
        let base=try candidate(record,command:command,genesis:state.head.genesisID)
        var fields=base.object!;fields["schema_version"] = .integer(2);fields["command"]=command.json;fields["outcome"]=outcome.value
        let bytes=try LocalStoreCodec.wrap(.object(fields),maximumBytes:Self.blobLimit)
        _=try decodeCandidate(bytes,command:command,genesis:state.head.genesisID)
        let ref=try LocalCareerReference(record:record,revision:command.reservedRevision,blobHash:GameDataBundle.hash(bytes))
        let completed=try completionHead(state.head,command:command,reference:ref)
        _=try successor(completed,after:state,candidateData:bytes)
        return bytes
    }
    private func backendLinks(command:LocalPendingCommand,outcome:LocalBackendOutcome,record:LocalCareerRecord,genesis:String)throws {
        let descriptor=try LocalBackendOperationCodec.descriptor(command.input)
        guard descriptor.operationID == command.candidateKey,outcome.value["family"] == .string(descriptor.request.family)else{throw LocalStoreFailure.corrupt}
        if case let .adoptLegacy(expected)=descriptor.request {
            guard command.action == .saveCareer,let ref=command.source,ref == expected,ref.careerID == command.careerID,ref.revision<command.reservedRevision else{throw LocalStoreFailure.corrupt}
            let sourceRecord=try legacyRecord(ref,genesis:genesis)
            guard try LocalBackendOperationCodec.descriptor(LocalBackendComputation.descriptor(operationID:descriptor.operationID,request:descriptor.request,context:descriptor.context,source:sourceRecord)) == command.input,
                  try LocalLegacyContinuation.recordHash(record) == LocalLegacyContinuation.recordHash(sourceRecord),
                  outcome.value["detail"] == (try LocalLegacyContinuation.adoptionDetail(record:sourceRecord,reference:ref,context:descriptor.context)),
                  outcome.value["active_match"] == .null,outcome.value["active_weekly"] == .null else{throw LocalStoreFailure.corrupt}
            return
        }
        let previous:[String:LocalJSONValue]?
        let previousRecord:LocalCareerRecord?,previousDescriptor:LocalBackendDescriptor?
        if let ref=command.source {
            guard command.action == .saveCareer,ref.careerID == command.careerID,ref.revision<command.reservedRevision else{throw LocalStoreFailure.corrupt}
            let parsed=try backendFields(ref,genesis:genesis),fields=parsed.fields,sourceRecord=parsed.validatedRecord!
            let previousCommand=try LocalPendingCommand(json:fields["command"]!)
            previousDescriptor=try LocalBackendOperationCodec.descriptor(previousCommand.input);previousRecord=sourceRecord
            guard previousDescriptor?.context == descriptor.context,record.name == sourceRecord.name,try LocalBackendOperationCodec.descriptor(LocalBackendComputation.descriptor(operationID:descriptor.operationID,request:descriptor.request,context:descriptor.context,source:sourceRecord)) == command.input else{throw LocalStoreFailure.corrupt}
            try LocalLegacyContinuation.requireOrdinaryAdmission(request:descriptor.request,record:sourceRecord,currentFamily:previousDescriptor?.request.family)
            previous=try LocalBackendOutcome(fields["outcome"]!).value.object
        }else{guard command.action == .createCareer,descriptor.request.creationArguments != nil,descriptor.sourceWorldHash == nil,try LocalBackendOperationCodec.descriptor(LocalBackendComputation.descriptor(operationID:descriptor.operationID,request:descriptor.request,context:descriptor.context,source:nil)) == command.input else{throw LocalStoreFailure.corrupt};previous=nil;previousRecord=nil;previousDescriptor=nil}
        if let creation=descriptor.request.creationArguments {
            guard record.name.utf8.elementsEqual(creation.careerName.utf8)else{throw LocalStoreFailure.corrupt}
        }
        if case let .legacyContinuation(action)=descriptor.request {
            guard let ref=command.source,let previousRecord,let previousDescriptor,LocalLegacyContinuation.isBridgeFamily(previousDescriptor.request.family)else{throw LocalStoreFailure.corrupt}
            let effect=try LocalLegacyContinuation.validateResult(before:previousRecord,after:record,action:action)
            guard outcome.value["detail"] == (try LocalLegacyContinuation.bridgeDetail(source:ref,action:action,effect:effect)),outcome.value["active_match"] == .null,outcome.value["active_weekly"] == .null else{throw LocalStoreFailure.corrupt}
            return
        }
        func prior(_ key:String)->LocalJSONValue {let v=previous?[key] ?? .null;return v == .string("self") ? command.source!.json:v}
        // Rehydrate authenticated fields privately under THIS lock; no public Store call or proof construction.
        func presentationSource(_ ref:LocalCareerReference)throws->LocalBackendComputation.PresentationSource {
            guard let source=command.source,ref.careerID == command.careerID,ref.revision<=source.revision else{throw LocalStoreFailure.corrupt}
            let parsed=try backendFields(ref,genesis:genesis),fields=parsed.fields,original=try LocalPendingCommand(json:fields["command"]!)
            let originalDescriptor=try LocalBackendOperationCodec.descriptor(original.input)
            guard originalDescriptor.context == descriptor.context else{throw LocalStoreFailure.corrupt}
            return try (parsed.validatedRecord!,ref,originalDescriptor,LocalBackendOutcome(fields["outcome"]!),original,accountKey,genesis)
        }
        if case let .acknowledgePresentation(action)=descriptor.request {
            guard let ref=command.source,prior("active_match").object != nil else{throw LocalStoreFailure.corrupt}
            let source=try presentationSource(ref),match=try presentationSource(LocalCareerReference(json:prior("active_match")))
            let weekly:LocalBackendComputation.PresentationSource?
            if prior("active_weekly") == .null{weekly=nil}else{weekly=try presentationSource(LocalCareerReference(json:prior("active_weekly")))}
            let expected=try LocalBackendComputation.acknowledgePresentation(source:source,action:action,match:match,weekly:weekly)
            guard try LocalStoreCodec.bytes(record.json,maximumBytes:Self.blobLimit) == LocalStoreCodec.bytes(expected.record.json,maximumBytes:Self.blobLimit),outcome.value == expected.outcome.value else{throw LocalStoreFailure.corrupt}
            return // Explicit exact bindings/result checked BEFORE generic carry-or-clear handling.
        }
        if LocalBackendProgressionAdmission.progresses(descriptor.request) {
            // Resolve ORIGINAL source bindings, not the new result's replaced/cleared active fields.
            func interval(_ value:LocalJSONValue)throws->LocalBackendProgressionAdmission.Interval? {
                if value == .null{return nil}
                let ref=try LocalCareerReference(json:value)
                guard let source=command.source,ref.careerID == command.careerID,ref.revision<=source.revision else{throw LocalStoreFailure.corrupt}
                if ref == source {
                    guard let previousRecord,let previousDescriptor,let previous else{throw LocalStoreFailure.corrupt}
                    return (previousRecord,try LocalBackendOutcome(.object(previous)),ref,previousDescriptor.request)
                }
                let parsed=try backendFields(ref,genesis:genesis),fields=parsed.fields,originalCommand=try LocalPendingCommand(json:fields["command"]!)
                return try (parsed.validatedRecord!,LocalBackendOutcome(fields["outcome"]!),ref,LocalBackendOperationCodec.descriptor(originalCommand.input).request)
            }
            try LocalBackendProgressionAdmission.require(request:descriptor.request,currentRecord:previousRecord,activeMatch:interval(prior("active_match")),activeWeekly:interval(prior("active_weekly")))
        }
        let m=outcome.value["active_match"]!,w=outcome.value["active_weekly"]!,family=descriptor.request.family
        switch family {
        case "create":guard m == .null,w == .null else{throw LocalStoreFailure.corrupt}
        case "match":guard m == .string("self"),w == .null else{throw LocalStoreFailure.corrupt}
        case "weekly":guard m != .null,m == prior("active_match"),w == .string("self"),prior("active_weekly") == .null,case let .weekly(source)=descriptor.request,try LocalCareerReference(json:m).blobKey == source,outcome.value["source_match"] == .string(source)else{throw LocalStoreFailure.corrupt}
        case "decision","offer-review":
            if case let .decision(matchID,weeklyID,_)=descriptor.request {
                guard outcome.value["source_match"] == .string(matchID),outcome.value["source_weekly"] == .string(weeklyID)else{throw LocalStoreFailure.corrupt}
            }
            guard m != .null,w != .null,m == prior("active_match"),w == prior("active_weekly"),outcome.value["source_match"] == .string(try LocalCareerReference(json:m).blobKey),outcome.value["source_weekly"] == .string(try LocalCareerReference(json:w).blobKey)else{throw LocalStoreFailure.corrupt}
        default:guard (m == prior("active_match") && w == prior("active_weekly")) || (m == .null && w == .null)else{throw LocalStoreFailure.corrupt}
        }
        if case let .manualSave(name,savedAt)=descriptor.request {
            guard let previousRecord,try LocalStoreCodec.bytes(record.json,maximumBytes:Self.blobLimit) == LocalStoreCodec.bytes(previousRecord.json,maximumBytes:Self.blobLimit),m == prior("active_match"),w == prior("active_weekly"),
                  let actualName=outcome.value["detail"]?["slot_name"]?.string,LocalNamedManualSaves.sameName(name,actualName),outcome.value["detail"]?["saved_at"] == .string(savedAt)else{throw LocalStoreFailure.corrupt}
        }
        if family == "weekly" || family == "decision" || family == "offer-review" {
            guard let previousRecord else{throw LocalStoreFailure.corrupt}
            let matchRef=try LocalCareerReference(json:m),matchParsed=try backendFields(matchRef,genesis:genesis),matchFields=matchParsed.fields,matchRecord=matchParsed.validatedRecord!,matchOutcome=try LocalBackendOutcome(matchFields["outcome"]!)
            guard matchOutcome.value["family"] == .string("match"),matchOutcome.value["season_advanced"] == .bool(false)else{throw LocalStoreFailure.corrupt}
            _=try LocalOwnedMatchSummary.validateMatch(record:matchRecord,outcome:matchOutcome)
            let identity=matchOutcome.value["report_identity"]!,index=try LocalOwnedMatchSummary.integer(identity["fixture_index"],-4)
            guard let slot=Int(exactly:index),try LocalOwnedMatchSummary.identity(report:LocalOwnedMatchSummary.retained(previousRecord,slot),home:identity["home_club_key"]!,away:identity["away_club_key"]!) == identity else{throw LocalStoreFailure.corrupt}
            if family == "weekly" {
                try LocalIntervalEffectSupport.assertIntervalWorld(previousRecord.world)
                guard LocalIntervalEffectSupport.sameInterval(previousRecord.world,matchRecord.world,includeMarket:true),["employed","unemployed"].contains(previousRecord.world.state["living"]?["manager"]?["status"]?.string),try LocalWeeklyIntervalComputation.projectLedger(world:record.world,originalMatchWorld:matchRecord.world,sourceMatchOperationID:matchRef.blobKey) == outcome.value["detail"]else{throw LocalStoreFailure.corrupt}
            }else{
                let weeklyRef=try LocalCareerReference(json:w),weeklyParsed=try backendFields(weeklyRef,genesis:genesis),weeklyFields=weeklyParsed.fields,weeklyRecord=weeklyParsed.validatedRecord!,weeklyOutcome=try LocalBackendOutcome(weeklyFields["outcome"]!)
                guard weeklyOutcome.value["family"] == .string("weekly"),weeklyOutcome.value["source_match"] == .string(matchRef.blobKey),try LocalWeeklyIntervalComputation.projectLedger(world:weeklyRecord.world,originalMatchWorld:matchRecord.world,sourceMatchOperationID:matchRef.blobKey) == weeklyOutcome.value["detail"]else{throw LocalStoreFailure.corrupt}
                try LocalIntervalEffectSupport.decisionContext(previousRecord.world,weeklyRecord.world)
                if case let .decision(_,_,decision)=descriptor.request {
                    try LocalIntervalEffectSupport.decisionContext(record.world,weeklyRecord.world)
                    guard var effect=try LocalClubDecisionComputation.project(before:previousRecord.world,after:record.world,decision:decision).object else{throw LocalStoreFailure.corrupt}
                    effect["source_match_operation_id"] = .string(matchRef.blobKey);effect["weekly_operation_id"] = .string(weeklyRef.blobKey)
                    guard outcome.value["detail"] == .object(effect)else{throw LocalStoreFailure.corrupt}
                }else if case let .keepOffersOpen(keys)=descriptor.request {
                    guard let previousDescriptor else{throw LocalStoreFailure.corrupt}
                    if !["weekly","decision"].contains(previousDescriptor.request.family) {
                        guard let source=command.source else{throw LocalStoreFailure.corrupt}
                        // Independently authenticate ACK's original command/source and the original interval.
                        try LocalBackendComputation.requireFinancialAcknowledgement(presentationSource(source),match:presentationSource(matchRef),weekly:presentationSource(weeklyRef))
                    }
                    guard try LocalBackendComputation.offerReviewEffect(before:previousRecord.world,after:record.world,keys:keys,matchID:matchRef.blobKey,weeklyID:weeklyRef.blobKey) == outcome.value["detail"]else{throw LocalStoreFailure.corrupt}
                }else{throw LocalStoreFailure.corrupt}
            }
        }

    }
    /// The sole named patch constructor, shared by prospective preflight and actual completion.
    private func completionHead(_ head:SQLiteAccountHead,command:LocalPendingCommand,reference:LocalCareerReference)throws->SQLiteAccountHead {
        var completed=head;completed.pending=nil;completed.current=command.careerID;completed.careers[command.careerID]=reference
        if LocalBackendOperationCodec.isBackend(command.input),case let .manualSave(name,savedAt)=try LocalBackendOperationCodec.descriptor(command.input).request {
            completed.manualSlots=try LocalNamedManualSaves.replacing(head.manualSlots,name:name,savedAt:savedAt,reference:reference)
            completed.schemaVersion=max(head.schemaVersion,2)
        }
        return completed
    }
    private func validateNamedSlots(_ head:SQLiteAccountHead,candidateData:Data? = nil)throws {
        for slot in head.manualSlots{try validateNamedSlot(slot,head:head,candidateData:candidateData)}
    }
    private func validateNamedSlot(_ slot:LocalNamedManualSlot,head:SQLiteAccountHead,candidateData:Data? = nil)throws {
        let ref=slot.reference
        guard let current=head.careers[ref.careerID],ref.revision<=current.revision,ref.revision<head.revision else{throw LocalStoreFailure.corrupt}
        let data:Data
        if let candidateData,GameDataBundle.hash(candidateData) == ref.blobHash {data=candidateData}
        else{guard let stored=try blob(ref.blobKey),GameDataBundle.hash(stored) == ref.blobHash else{throw LocalStoreFailure.corrupt};data=stored}
        let fields=try candidateFields(data)
        guard fields["schema_version"] == .integer(2)else{throw LocalStoreFailure.corrupt}
        let command=try LocalPendingCommand(json:fields["command"]!),descriptor=try LocalBackendOperationCodec.descriptor(command.input)
        guard command.candidateKey == ref.blobKey,command.reservedRevision == ref.revision,command.careerID == ref.careerID,
              case let .manualSave(name,savedAt)=descriptor.request,LocalNamedManualSaves.sameName(name,slot.name),savedAt == slot.savedAt else{throw LocalStoreFailure.corrupt}
        let record=try decodeCandidate(data,command:command,genesis:head.genesisID),outcome=try LocalBackendOutcome(fields["outcome"]!)
        guard try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash) == ref else{throw LocalStoreFailure.corrupt}
        try backendLinks(command:command,outcome:outcome,record:record,genesis:head.genesisID)
    }
    private func refuseLegacy(_ command:LocalPendingCommand)throws {
        guard copiedOrigin==nil,liveOrigin==nil,nativeOrigin==nil else{throw LocalBackendFailure.unavailable}
        guard !LocalBackendOperationCodec.isBackend(command.input)else{throw LocalBackendFailure.unavailable}
        if let ref=command.source{try refuseLegacyTarget(ref)}
    }
    private func refuseLegacyTarget(_ ref:LocalCareerReference)throws {
        guard let data=try blob(ref.blobKey),GameDataBundle.hash(data) == ref.blobHash else{throw LocalStoreFailure.corrupt}
        guard try candidateFields(data)["schema_version"] == .integer(1)else{throw LocalBackendFailure.unavailable}
    }

    private func candidate(_ record: LocalCareerRecord, command: LocalPendingCommand, genesis: String) throws -> LocalJSONValue { .object(["schema_version":.integer(1),"account_key":.string(accountKey),"genesis_id":.string(genesis),"command_digest":.string(try command.digest),"source_hash":command.source.map{.string($0.blobHash)} ?? .null,"reserved_revision":.integer(command.reservedRevision),"record":record.json]) }
    private func decodeCandidate(_ data: Data, command: LocalPendingCommand, genesis: String) throws -> LocalCareerRecord {
        let parsed=try parsedCandidate(data),d=parsed.fields
        if d["schema_version"] == .integer(2){guard try LocalPendingCommand(json:d["command"]!) == command else{throw LocalStoreFailure.corrupt}}
        else{guard !LocalBackendOperationCodec.isBackend(command.input)else{throw LocalStoreFailure.corrupt}}
        guard d["account_key"] == .string(accountKey), d["genesis_id"] == .string(genesis), d["command_digest"] == .string(try command.digest), d["source_hash"] == (command.source.map{.string($0.blobHash)} ?? .null), d["reserved_revision"] == .integer(command.reservedRevision) else { throw LocalStoreFailure.corrupt }
        let record = try parsed.validatedRecord ?? LocalCareerRecord(json:d["record"]!); guard record.careerID == command.careerID else { throw LocalStoreFailure.corrupt }; return record
    }
    private func candidateFields(_ data: Data) throws -> [String:LocalJSONValue] {try parsedCandidate(data).fields}
    private func parsedCandidate(_ data:Data)throws->ParsedCandidate {
        // The fetched row/digest and caller ref/context checks remain outside this pure exact-byte lookup.
        if let entry=candidateParses.first(where:{$0.bytes == data}){return entry.parsed}
        let raw=try LocalStoreCodec.unwrap(data,maximumBytes:Self.blobLimit)
        let keys:Set<String>=["schema_version","account_key","genesis_id","command_digest","source_hash","reserved_revision","record"]
        let backend=raw["schema_version"] == .integer(2)
        let d=try LocalStoreCodec.object(raw,keys:backend ? keys.union(["command","outcome"]):keys)
        guard d["schema_version"] == .integer(1) || backend,LocalStoreCodec.isHash(try LocalStoreCodec.string(d,"command_digest")),d["source_hash"] == .null || d["source_hash"]?.string.map(LocalStoreCodec.isHash) == true else{throw LocalStoreFailure.corrupt}
        var validatedRecord:LocalCareerRecord?
        if backend {
            let command=try LocalPendingCommand(json:d["command"]!),descriptor=try LocalBackendOperationCodec.descriptor(command.input),outcome=try LocalBackendOutcome(d["outcome"]!),record=try LocalCareerRecord(json:d["record"]!)
            guard d["account_key"] == .string(command.accountKey),d["command_digest"] == .string(try command.digest),d["source_hash"] == (command.source.map{.string($0.blobHash)} ?? .null),d["reserved_revision"] == .integer(command.reservedRevision),descriptor.operationID == command.candidateKey,record.careerID == command.careerID,outcome.value["family"] == .string(descriptor.request.family)else{throw LocalStoreFailure.corrupt}
            for key in ["active_match","active_weekly"] {
                let value=outcome.value[key]!
                if value != .null && value != .string("self") {
                    let reference=try LocalCareerReference(json:value)
                    guard reference.careerID == command.careerID,reference.revision<command.reservedRevision else{throw LocalStoreFailure.corrupt}
                }
            }
            if descriptor.request.family == "match" {
                guard case let .match(fixtureIndex,_,_)=descriptor.request,outcome.value["fixture_index"] == .integer(Int64(fixtureIndex))else{throw LocalStoreFailure.corrupt}
                _=try LocalOwnedMatchSummary.validateMatch(record:record,outcome:outcome)
            }
            if let source=command.source{guard command.action == .saveCareer,descriptor.request.creationArguments == nil,source.careerID == command.careerID,source.revision<command.reservedRevision,descriptor.sourceWorldHash != nil else{throw LocalStoreFailure.corrupt}}
            else{guard command.action == .createCareer,let creation=descriptor.request.creationArguments,descriptor.sourceWorldHash == nil,record.name.utf8.elementsEqual(creation.careerName.utf8)else{throw LocalStoreFailure.corrupt}}
            if case let .adoptLegacy(expected)=descriptor.request {guard command.source == expected else{throw LocalStoreFailure.corrupt}}
            if LocalLegacyContinuation.isBridgeFamily(descriptor.request.family) {
                guard let source=command.source,outcome.value["detail"]?["source_reference"] == source.json else{throw LocalStoreFailure.corrupt}
            }
            validatedRecord=record
        }
        let parsed=ParsedCandidate(fields:d,validatedRecord:validatedRecord)
        rememberCandidate(parsed,bytes:data);return parsed
    }
    private func read(_ ref: LocalCareerReference, genesis: String) throws -> LocalCareerRecord {
        try readCandidate(ref,genesis:genesis).validatedRecord!
    }
    private func readCandidate(_ ref:LocalCareerReference,genesis:String)throws->ParsedCandidate {
        guard let data = try blob(ref.blobKey), GameDataBundle.hash(data) == ref.blobHash else { throw LocalStoreFailure.corrupt }
        let parsed=try parsedCandidate(data),d=parsed.fields
        if nativeOrigin != nil {guard d["schema_version"] == .integer(2)else{throw LocalStoreFailure.corrupt}}
        guard d["account_key"] == .string(accountKey), d["genesis_id"] == .string(genesis), d["reserved_revision"] == .integer(ref.revision) else { throw LocalStoreFailure.corrupt }
        let record = try parsed.validatedRecord ?? LocalCareerRecord(json:d["record"]!), verified = try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash)
        guard verified == ref else { throw LocalStoreFailure.corrupt }; return ParsedCandidate(fields:d,validatedRecord:record)
    }
    private func blob(_ key:String) throws -> Data? {
        guard let row=try database().career(key) else{return nil}
        guard GameDataBundle.hash(row.canonical)==row.hash else{throw LocalStoreFailure.corrupt}
        return row.canonical
    }
    private func stageBlob(_ key:String,data:Data) throws {
        let db=try database();try fault(.beforeCandidateTransaction)
        try invalidatingCandidateParses {
            try db.withImmediateTransaction {
                try db.storeImmutable(SQLiteBlob(key:key,hash:GameDataBundle.hash(data),canonical:data))
                try fault(.candidateWriteArmed)
            }
        }
        try fault(.afterCandidateCommit)
    }
    /// Namespace flock spans each SQL commit AND monotonic claim acknowledgement; never domain computation/await.
    private func locked<T>(allowCreate:Bool = false,_ body:()throws->T) throws -> T {
        do {
            try requireClaimOrigin()
            try ensureNamespace(allowCreate:allowCreate)
            let lockURL=namespace.appendingPathComponent("account.lock")
            let fd=try openNamespaceLock(lockURL)
            defer{Darwin.close(fd)}
            guard flock(fd,LOCK_EX|LOCK_NB)==0 else{throw LocalStoreFailure.busy}
            defer{flock(fd,LOCK_UN)}
            if liveOrigin != nil || nativeOrigin != nil {
                var held=stat(),path=stat()
                guard fstat(fd,&held)==0,lstat(lockURL.path,&path)==0,held.st_dev==path.st_dev,held.st_ino==path.st_ino,held.st_mode==path.st_mode,held.st_uid==getuid(),held.st_nlink==1,path.st_nlink==1,held.st_mode&S_IFMT==S_IFREG,held.st_mode&0o077==0 else{throw LocalStoreFailure.inaccessible}
            }
            try copiedOrigin?.validatePointer()
            try liveOrigin?.validateUnderTargetLock()
            try nativeOrigin?.validateUnderTargetLock()
            try requireClaimOrigin()
            // Only this acquired namespace operation may use its own confirmed normal COMMIT return.
            confirmedDurableHead=nil
            defer{confirmedDurableHead=nil}
            defer{try? connection?.close();connection=nil}
            clearCandidateParses()
            defer{clearCandidateParses()}
            return try body()
        } catch let error as LocalSQLiteFailure {throw Self.classify(error)}
    }
    private func requireDeletionOrigin(_ careerID:String)throws {
        try liveOrigin?.requireNoLegacyArchive(careerID:careerID)
        if let native=nativeOrigin {try native.validateUnderTargetLock()}
    }
    private func requireClaimOrigin()throws {
        let claim=try claims.load(accountKey:accountKey)
        if let live=liveOrigin {guard let claim,live.accepts(claim)else{throw LocalStoreFailure.claimUnavailable}}
        else if let native=nativeOrigin {guard let claim,native.accepts(claim)else{throw LocalStoreFailure.claimUnavailable}}
        else{guard claim == nil || claim?.origin == .file else{throw LocalStoreFailure.claimUnavailable}}
    }
    private func ensureNamespace(allowCreate:Bool) throws {
        if let native=nativeOrigin {try LocalAccountOriginFiles.requireCompleteDirectory(native.root);_=try LocalAccountOriginFiles.target(root:native.root,accountKey:accountKey);guard !allowCreate || native.permitsOriginalOpening else{throw LocalStoreFailure.claimUnavailable}}
        if let origin=copiedOrigin {guard !allowCreate else{throw LocalStoreFailure.claimUnavailable};_=try LocalCopiedDirectory044.copyRoot(origin.root)}
        if let origin=liveOrigin {guard !allowCreate else{throw LocalStoreFailure.claimUnavailable};try LocalAccountOriginFiles.directory(origin.root);_=try LocalAccountOriginFiles.target(root:origin.root,accountKey:accountKey)}
        let parent=namespace.deletingLastPathComponent()
        var p=stat();guard lstat(parent.path,&p)==0,p.st_uid==getuid(),p.st_mode&S_IFMT==S_IFDIR,p.st_mode&0o077==0,parent.path == (try Self.physicalPath(parent.path)) else{throw LocalStoreFailure.inaccessible}
        if protection == .temporaryTestPOSIX {
            #if os(iOS) && !(DEBUG && targetEnvironment(simulator))
            throw LocalStoreFailure.inaccessible
            #endif
            let tmp=try Self.physicalPath(NSTemporaryDirectory())
            guard namespace.path.hasPrefix(tmp+"/"),namespace.lastPathComponent.hasPrefix("gaffer-sqlite-") else{throw LocalStoreFailure.invalidInput}
        }
        if !FileManager.default.fileExists(atPath:namespace.path) {
            guard allowCreate else{
                if try claims.load(accountKey:accountKey) != nil{throw LocalStoreFailure.corrupt};throw LocalStoreFailure.uninitialized
            }
            var attributes:[FileAttributeKey:Any]=[.posixPermissions:0o700]
            #if os(iOS)
            if protection == .complete{attributes[.protectionKey]=FileProtectionType.complete}
            #else
            if protection == .complete{throw LocalStoreFailure.inaccessible}
            #endif
            do{try FileManager.default.createDirectory(at:namespace,withIntermediateDirectories:false,attributes:attributes)}catch{throw LocalStoreFailure.inaccessible}
            if protection == .complete{var url=namespace,values=URLResourceValues();values.isExcludedFromBackup=true;try url.setResourceValues(values)}
        }
        var d=stat();guard lstat(namespace.path,&d)==0,d.st_uid==getuid(),d.st_mode&S_IFMT==S_IFDIR,d.st_mode&0o077==0,namespace.path == (try Self.physicalPath(namespace.path)) else{throw LocalStoreFailure.inaccessible}
    }
    private func openNamespaceLock(_ url:URL) throws -> Int32 {
        let fd:Int32
        if copiedOrigin != nil || liveOrigin != nil || nativeOrigin != nil {
            fd=Darwin.open(url.path,O_RDWR|O_NOFOLLOW)
            guard fd>=0 else{throw LocalStoreFailure.inaccessible}
            var a=stat(),b=stat()
            guard fstat(fd,&a)==0,lstat(url.path,&b)==0,a.st_dev==b.st_dev,a.st_ino==b.st_ino,a.st_nlink==1,a.st_uid==getuid(),a.st_mode&S_IFMT==S_IFREG,a.st_mode&0o077==0 else{Darwin.close(fd);throw LocalStoreFailure.inaccessible}
            if liveOrigin != nil {
                do {
                    #if os(iOS)
                    let attributes=try FileManager.default.attributesOfItem(atPath:namespace.path)
                    let protectionName=(attributes[.protectionKey] as? FileProtectionType)?.rawValue ?? attributes[.protectionKey] as? String
                    guard protectionName == FileProtectionType.complete.rawValue else{throw LocalStoreFailure.inaccessible}
                    let directory=Darwin.open(namespace.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
                    guard directory>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(directory)}
                    let actual=fcntl(directory,F_GETPROTECTIONCLASS)
                    guard actual>0,fcntl(fd,F_GETPROTECTIONCLASS)==actual else{throw LocalStoreFailure.inaccessible}
                    #else
                    throw LocalStoreFailure.inaccessible
                    #endif
                }catch{Darwin.close(fd);throw error}
            }
            return fd
        }
        #if os(iOS)
        if protection == .complete {
            let directory=Darwin.open(namespace.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
            guard directory>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(directory)}
            let actual=fcntl(directory,F_GETPROTECTIONCLASS);guard actual>=0 else{throw LocalStoreFailure.inaccessible}
            let candidate=gaffer_open_protected(url.path,O_RDWR|O_CREAT|O_EXCL|O_NOFOLLOW,actual,S_IRUSR|S_IWUSR)
            if candidate<0 && errno==EEXIST{fd=Darwin.open(url.path,O_RDWR|O_NOFOLLOW)}else{fd=candidate}
            guard fd>=0,fcntl(fd,F_GETPROTECTIONCLASS)==actual else{if fd>=0{Darwin.close(fd)};throw LocalStoreFailure.inaccessible}
        } else {fd=Darwin.open(url.path,O_RDWR|O_CREAT|O_NOFOLLOW,S_IRUSR|S_IWUSR)}
        #else
        guard protection == .temporaryTestPOSIX else{throw LocalStoreFailure.inaccessible}
        fd=Darwin.open(url.path,O_RDWR|O_CREAT|O_NOFOLLOW,S_IRUSR|S_IWUSR)
        #endif
        guard fd>=0 else{throw LocalStoreFailure.inaccessible}
        var info=stat();guard fstat(fd,&info)==0,info.st_uid==getuid(),info.st_mode&S_IFMT==S_IFREG,info.st_mode&0o077==0 else{Darwin.close(fd);throw LocalStoreFailure.inaccessible}
        return fd
    }
    private static func physicalPath(_ path:String) throws -> String {
        guard let pointer=Darwin.realpath(path,nil) else{throw LocalStoreFailure.inaccessible}
        defer{free(pointer)};return String(cString:pointer)
    }
    private static func classify(_ error:LocalSQLiteFailure) -> LocalStoreFailure {
        switch error {
        case .busy,.locked:return .busy
        case .cannotOpen,.protection,.readOnly,.closed:return .inaccessible
        case .corrupt,.incompatibleSchema,.constraint,.immutableCollision:return .corrupt
        case .staleRevision:return .staleRevision
        // Native public input validation already occurred; primitive invalid row/key/hash is storage corruption.
        case .invalidInput:return .corrupt
        case .transactionState:return .persistenceFailed
        case .full,.io,.sqlite:return .persistenceFailed
        }
    }

}
