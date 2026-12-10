import Foundation

public enum LocalStoredAction: String {
    case createCareer, playFirstFriendly, playNextFriendly, processWeekly, renewPlayer, releasePlayer, signTrialist, retainTrialist, releaseTrialist, saveCareer, reviewOffers, acknowledgeWeekly
}
public struct LocalCareerReference: Equatable {
    public let careerID: String, blobKey: String, blobHash: String, name: String, clubName: String
    public let revision: Int64, season: Int64, week: Int64
    var json: LocalJSONValue { .object(["career_id":.string(careerID),"blob_key":.string(blobKey),"blob_hash":.string(blobHash),"name":.string(name),"club_name":.string(clubName),"revision":.integer(revision),"season":.integer(season),"week":.integer(week)]) }
    init(record: LocalCareerRecord, revision: Int64, blobHash: String) throws {
        guard let c = record.world.state["human_club_key"]?.integer, let clubs = record.world.state["clubs"]?.array, c >= 0, c < clubs.count, let club = clubs[Int(c)]["name"]?.string, let calendar = record.world.state["calendar"]?.object else { throw LocalStoreFailure.invalidInput }
        careerID = record.careerID; name = record.name; clubName = club; self.revision = revision; self.blobHash = blobHash
        blobKey = "career-\(careerID)-\(revision)"; season = try LocalStoreCodec.integer(calendar,"season",minimum:1); week = try LocalStoreCodec.integer(calendar,"week",minimum:1)
        try validate()
    }
    init(json: LocalJSONValue) throws {
        let d = try LocalStoreCodec.object(json,keys:["career_id","blob_key","blob_hash","name","club_name","revision","season","week"])
        careerID = try LocalStoreCodec.string(d,"career_id"); blobKey = try LocalStoreCodec.string(d,"blob_key"); blobHash = try LocalStoreCodec.string(d,"blob_hash"); name = try LocalStoreCodec.string(d,"name"); clubName = try LocalStoreCodec.string(d,"club_name"); revision = try LocalStoreCodec.integer(d,"revision",minimum:1); season = try LocalStoreCodec.integer(d,"season",minimum:1); week = try LocalStoreCodec.integer(d,"week",minimum:1)
        try validate()
    }
    private func validate() throws {
        guard LocalStoreCodec.isID(careerID), LocalStoreCodec.isHash(blobHash), blobKey == "career-\(careerID)-\(revision)",
              revision > 0, revision <= LocalStoreCodec.maximumRevision, season > 0, season <= LocalStoreCodec.maximumRevision, week > 0, week <= LocalStoreCodec.maximumRevision,
              !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, name.utf8.count <= 128, !clubName.isEmpty, clubName.utf8.count <= 4096 else { throw LocalStoreFailure.corrupt }
    }
}
public struct LocalPendingCommand: Equatable {
    public let accountKey: String, careerID: String
    public let action: LocalStoredAction
    public let input: LocalJSONValue
    public let source: LocalCareerReference?
    public let reservedRevision: Int64
    public var candidateKey: String { "career-\(careerID)-\(reservedRevision)" }
    var json: LocalJSONValue { .object(["account_key":.string(accountKey),"career_id":.string(careerID),"action":.string(action.rawValue),"input":input,"source":source?.json ?? .null,"reserved_revision":.integer(reservedRevision)]) }
    public var digest: String { get throws { try GameDataBundle.hash(json.encoded()) } }
    init(accountKey: String, careerID: String, action: LocalStoredAction, input: LocalJSONValue, source: LocalCareerReference?, reservedRevision: Int64) throws {
        guard LocalStoreCodec.isHash(accountKey), LocalStoreCodec.isID(careerID), input.object != nil, try input.encoded().count <= LocalCareerRecord.detailLimit, reservedRevision >= 2, reservedRevision < LocalStoreCodec.maximumRevision, (action == .createCareer ? source == nil : source?.careerID == careerID) else { throw LocalStoreFailure.invalidInput }
        self.accountKey = accountKey; self.careerID = careerID; self.action = action; self.input = input; self.source = source; self.reservedRevision = reservedRevision
    }
    init(json: LocalJSONValue) throws {
        let d = try LocalStoreCodec.object(json,keys:["account_key","career_id","action","input","source","reserved_revision"])
        guard let action = LocalStoredAction(rawValue:try LocalStoreCodec.string(d,"action")) else { throw LocalStoreFailure.corrupt }
        try self.init(accountKey:LocalStoreCodec.string(d,"account_key"),careerID:LocalStoreCodec.string(d,"career_id"),action:action,input:d["input"]!,source:d["source"] == .null ? nil : LocalCareerReference(json:d["source"]!),reservedRevision:LocalStoreCodec.integer(d,"reserved_revision",minimum:2))
    }
}
public struct LocalAccountSnapshot {
    public let revision: Int64, balance: Int64
    public let careers: [LocalCareerReference]
    public let currentCareerID: String?
    public let pending: LocalPendingCommand?
    public let ledger: [LocalJSONValue]
}

/// One locked capture. The binding is native-only, not a client revision substitute.
public struct LocalStoreCapture {
    public let account: LocalAccountSnapshot
    public let currentReference: LocalCareerReference?
    public let currentRecord: LocalCareerRecord?
    public let stagedRecord: LocalCareerRecord?
    public let draftScope: String
    fileprivate let accountKey: String, genesisID: String, headHash: String
    func sameHead(as other:LocalStoreCapture) -> Bool { accountKey == other.accountKey && genesisID == other.genesisID && headHash == other.headHash && account.revision == other.account.revision }
    func sameNamespace(as other:LocalStoreCapture) -> Bool { accountKey == other.accountKey && genesisID == other.genesisID }
}
/// Recorded under the account lock before any opening claim/grant/witness write.
public struct LocalAccountOpeningWitness {
    fileprivate let accountKey:String, genesisID:String, headHash:String
    fileprivate let revision:Int64
    func matches(_ capture:LocalStoreCapture) -> Bool {
        accountKey == capture.accountKey && genesisID == capture.genesisID && revision == capture.account.revision && headHash == capture.headHash
    }
}
/// Constructed only after the exact writer/reader encodings and both successor heads pass.
public struct LocalPreparedCommit {
    public let command: LocalPendingCommand
    public let result: LocalCareerRecord
    fileprivate let capture: LocalStoreCapture
    fileprivate let candidateBytes: Data
    fileprivate let recovery: Bool
    var proofSource:LocalStoreCapture { capture }
    func expectedReference() throws -> LocalCareerReference { try LocalCareerReference(record:result,revision:command.reservedRevision,blobHash:GameDataBundle.hash(candidateBytes)) }
}

public struct LocalPreparedLoad {
    fileprivate let capture: LocalStoreCapture
    fileprivate let careerID: String
}

private struct LocalAccountHead {
    var accountKey: String, genesisID: String
    var revision: Int64
    var previousRevision: Int64?, previousHash: String?
    var balance: Int64
    var ledger: [LocalJSONValue]
    var careers: [String:LocalCareerReference]
    var current: String?
    var pending: LocalPendingCommand?
    var json: LocalJSONValue { .object(["schema_version":.integer(1),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"revision":.integer(revision),"previous_revision":previousRevision.map(LocalJSONValue.integer) ?? .null,"previous_hash":previousHash.map(LocalJSONValue.string) ?? .null,"balance":.integer(balance),"ledger":.array(ledger),"careers":.object(careers.mapValues(\.json)),"current":current.map(LocalJSONValue.string) ?? .null,"pending":pending?.json ?? .null]) }
    var snapshot: LocalAccountSnapshot { LocalAccountSnapshot(revision:revision,balance:balance,careers:careers.keys.sorted().map{careers[$0]!},currentCareerID:current,pending:pending,ledger:ledger) }
    static func genesis(_ claim: LocalAccountClaim) -> LocalAccountHead {
        let grant = LocalJSONValue.object(["id":.string("grant-"+claim.genesisID),"revision":.integer(1),"kind":.string("initial_grant"),"career_id":.null,"delta":.integer(500),"balance":.integer(500)])
        return LocalAccountHead(accountKey:claim.accountKey,genesisID:claim.genesisID,revision:1,balance:500,ledger:[grant],careers:[:])
    }
    init(accountKey: String, genesisID: String, revision: Int64, balance: Int64, ledger: [LocalJSONValue], careers: [String:LocalCareerReference]) { self.accountKey = accountKey; self.genesisID = genesisID; self.revision = revision; self.balance = balance; self.ledger = ledger; self.careers = careers }
    init(json: LocalJSONValue) throws {
        let d = try LocalStoreCodec.object(json,keys:["schema_version","account_key","genesis_id","revision","previous_revision","previous_hash","balance","ledger","careers","current","pending"])
        guard d["schema_version"] == .integer(1) else { throw LocalStoreFailure.corrupt }
        accountKey = try LocalStoreCodec.string(d,"account_key"); genesisID = try LocalStoreCodec.string(d,"genesis_id"); revision = try LocalStoreCodec.integer(d,"revision",minimum:1); balance = try LocalStoreCodec.integer(d,"balance")
        guard LocalStoreCodec.isHash(accountKey), LocalStoreCodec.isID(genesisID), let rows = d["ledger"]?.array, let refs = d["careers"]?.object, d["current"] == .null || d["current"]?.string != nil else { throw LocalStoreFailure.corrupt }
        ledger = rows; careers = try refs.mapValues{try LocalCareerReference(json:$0)}; current = d["current"]?.string; pending = d["pending"] == .null ? nil : try LocalPendingCommand(json:d["pending"]!)
        previousRevision = d["previous_revision"] == .null ? nil : try LocalStoreCodec.integer(d,"previous_revision",minimum:1); previousHash = d["previous_hash"]?.string
        guard (revision == 1 && d["previous_revision"] == .null && d["previous_hash"] == .null) || (revision > 1 && previousRevision == revision-1 && previousHash.map(LocalStoreCodec.isHash) == true), rows.count >= 1, rows.count <= 501, current == nil || careers[current!] != nil else { throw LocalStoreFailure.corrupt }
        for (id,ref) in careers { guard id == ref.careerID, ref.revision < revision else { throw LocalStoreFailure.corrupt } }
        if let p = pending { guard p.accountKey == accountKey, p.reservedRevision == revision, p.action == .createCareer ? careers[p.careerID] == nil : (current == p.careerID && careers[p.careerID] == p.source) else { throw LocalStoreFailure.corrupt } }
        var running: Int64 = 0, last: Int64 = 0
        for (i,row) in rows.enumerated() {
            let e = try LocalStoreCodec.object(row,keys:["id","revision","kind","career_id","delta","balance"]), r = try LocalStoreCodec.integer(e,"revision",minimum:1)
            guard r > last, r <= revision else { throw LocalStoreFailure.corrupt }; last = r
            if i == 0 { guard e["id"] == .string("grant-"+genesisID), r == 1, e["kind"] == .string("initial_grant"), e["career_id"] == .null, e["delta"] == .integer(500) else { throw LocalStoreFailure.corrupt }; running = 500 }
            else { guard e["id"] == .string("load-\(r)"), e["kind"] == .string("load"), e["delta"] == .integer(-1), let id = e["career_id"]?.string, careers[id] != nil, running > 0 else { throw LocalStoreFailure.corrupt }; running -= 1 }
            guard e["balance"] == .integer(running) else { throw LocalStoreFailure.corrupt }
        }
        guard balance == running else { throw LocalStoreFailure.corrupt }
    }
}

/// Native-only local account transaction boundary. No implicit gameplay or pending-action execution.
public final class LocalGameStore {
    public static let headLimit = 1*1024*1024, blobLimit = 32*1024*1024
    private let accountKey: String, claims: LocalAccountClaimStore, files: LocalGameFiles
    private let fault: (LocalStoreFaultPoint) throws -> Void
    public init(root: URL, accountKey: String, claims: LocalAccountClaimStore, fault: @escaping (LocalStoreFaultPoint) throws -> Void = {_ in}) throws {
        self.accountKey = accountKey; self.claims = claims; self.fault = fault; files = try LocalGameFiles(root:root,accountKey:accountKey,fault:fault)
    }
    /// Called only for the initial native account step, never as a fallback from Load/resume.
    public func openAccount(authorize: () throws -> Void = {}, recordOpening: ((LocalAccountOpeningWitness) -> Void)? = nil) throws -> LocalAccountSnapshot {
        try files.locked { try authorize(); return try ready(allowInitialize:true,recordOpening:recordOpening).head.snapshot }
    }
    public func library() throws -> LocalAccountSnapshot { try files.locked { try ready().head.snapshot } }
    public func resumeCurrent() throws -> LocalCareerRecord {
        try files.locked { let state = try ready(); guard let id = state.head.current, let ref = state.head.careers[id] else { throw LocalStoreFailure.noCurrentCareer }; return try read(ref,genesis:state.head.genesisID) }
    }
    public func reserve(action: LocalStoredAction, careerID: String, expectedRevision: Int64, input: LocalJSONValue, authorize: () throws -> Void = {}) throws -> LocalPendingCommand {
        try files.locked {
            let state = try ready(); try admit(state.head,expected:expectedRevision)
            let source: LocalCareerReference?
            if action == .createCareer { guard state.head.careers[careerID] == nil else { throw LocalStoreFailure.invalidInput }; source = nil }
            else { guard state.head.current == careerID, let ref = state.head.careers[careerID] else { throw LocalStoreFailure.unknownCareer }; _ = try read(ref,genesis:state.head.genesisID); source = ref }
            guard state.head.revision <= LocalStoreCodec.maximumRevision-2 else { throw LocalStoreFailure.revisionExhausted }
            let p = try LocalPendingCommand(accountKey:accountKey,careerID:careerID,action:action,input:input,source:source,reservedRevision:state.head.revision+1)
            var next = state.head; next.pending = p; try authorize(); _ = try commit(next,after:state); return p
        }
    }
    public func pendingWork() throws -> (command: LocalPendingCommand, source: LocalCareerRecord?)? {
        try files.locked { let state = try ready(); guard let p = state.head.pending else { return nil }; return (p,try p.source.map{try read($0,genesis:state.head.genesisID)}) }
    }
    public func stage(_ record: LocalCareerRecord, for command: LocalPendingCommand, authorize: () throws -> Void = {}) throws {
        try files.locked {
            let state = try ready(); try require(command,state:state.head); guard record.careerID == command.careerID else { throw LocalStoreFailure.invalidInput }
            // Reject every reference-reader constraint before an immutable result can trap this pending command.
            _ = try LocalCareerReference(record:record,revision:command.reservedRevision,blobHash:String(repeating:"0",count:64))
            let data = try LocalStoreCodec.wrap(candidate(record,command:command,genesis:state.head.genesisID),maximumBytes:Self.blobLimit)
            try authorize(); try files.write(command.candidateKey,data:data,maximumBytes:Self.blobLimit,immutable:true); try fault(.afterCandidateWrite)
        }
    }
    public func stagedResult(for command: LocalPendingCommand) throws -> LocalCareerRecord? {
        try files.locked { let state = try ready(); try require(command,state:state.head); guard let data = try files.read(command.candidateKey,maximumBytes:Self.blobLimit) else { return nil }; return try decodeCandidate(data,command:command,genesis:state.head.genesisID) }
    }
    public func finish(_ command: LocalPendingCommand, authorize: () throws -> Void = {}) throws -> LocalAccountSnapshot {
        try files.locked {
            let state = try ready(); try require(command,state:state.head)
            guard let data = try files.read(command.candidateKey,maximumBytes:Self.blobLimit) else { throw LocalStoreFailure.pendingCommand }
            let record = try decodeCandidate(data,command:command,genesis:state.head.genesisID), ref = try LocalCareerReference(record:record,revision:command.reservedRevision,blobHash:GameDataBundle.hash(data))
            var next = state.head; next.careers[record.careerID] = ref; next.current = record.careerID; next.pending = nil
            try authorize(); return try commit(next,after:state).snapshot
        }
    }
    public func loadCareer(_ id: String, expectedRevision: Int64, authorize: () throws -> Void = {}) throws -> LocalAccountSnapshot {
        try files.locked {
            let state = try ready(); try admit(state.head,expected:expectedRevision)
            let next = try loadHead(id,state:state)
            _ = try successor(next,after:state)
            try authorize(); return try commit(next,after:state).snapshot
        }
    }
    public func captureCurrent(expectedAccountRevision: Int64? = nil) throws -> LocalStoreCapture {
        try files.locked {
            let state = try ready()
            if let expected = expectedAccountRevision { guard expected == state.head.revision else { throw LocalStoreFailure.staleRevision } }
            return try capture(state)
        }
    }
    public func readForAction(careerID: String, expectedAccountRevision: Int64) throws -> LocalStoreCapture {
        try files.locked {
            let state = try ready(); try admit(state.head,expected:expectedAccountRevision)
            guard state.head.current == careerID else { throw LocalStoreFailure.unknownCareer }
            return try capture(state)
        }
    }
    public func requireCurrent(_ capture: LocalStoreCapture) throws {
        try files.locked { try match(capture,state:ready()) }
    }
    public func preflight(capture: LocalStoreCapture, action: LocalStoredAction, careerID: String, input: LocalJSONValue, result: LocalCareerRecord) throws -> LocalPreparedCommit {
        try files.locked {
            let state = try ready(); try match(capture,state:state); try admit(state.head,expected:capture.account.revision)
            guard result.careerID == careerID, state.head.revision <= LocalStoreCodec.maximumRevision-2 else { throw LocalStoreFailure.invalidInput }
            let source: LocalCareerReference?
            if action == .createCareer { guard state.head.careers[careerID] == nil else { throw LocalStoreFailure.invalidInput }; source = nil }
            else { guard state.head.current == careerID, let ref = state.head.careers[careerID] else { throw LocalStoreFailure.unknownCareer }; source = ref }
            let command = try LocalPendingCommand(accountKey:accountKey,careerID:careerID,action:action,input:input,source:source,reservedRevision:state.head.revision+1)
            var reserved = state.head; reserved.pending = command
            let reservedBytes = try successor(reserved,after:state).bytes
            let reservedHead = try LocalAccountHead(json:LocalStoreCodec.unwrap(reservedBytes,maximumBytes:Self.headLimit))
            let prospective = State(head:reservedHead,hash:GameDataBundle.hash(reservedBytes),claim:state.claim,bytes:reservedBytes)
            let data = try preflightCompletion(result,command:command,state:prospective)
            return LocalPreparedCommit(command:command,result:result,capture:capture,candidateBytes:data,recovery:false)
        }
    }
    /// No replacement inputs/reservation: validates the original pending completion with the same codecs.
    public func preflightRecovery(capture: LocalStoreCapture, result: LocalCareerRecord) throws -> LocalPreparedCommit {
        try files.locked {
            let state = try ready(); try match(capture,state:state)
            guard let command = state.head.pending else { throw LocalStoreFailure.pendingCommand }
            let data = try preflightCompletion(result,command:command,state:state)
            if let existing = try files.read(command.candidateKey,maximumBytes:Self.blobLimit) { guard existing == data else { throw LocalStoreFailure.corrupt } }
            return LocalPreparedCommit(command:command,result:result,capture:capture,candidateBytes:data,recovery:true)
        }
    }
    public func reservePrepared(_ prepared: LocalPreparedCommit, authorize: () throws -> Void) throws -> LocalPendingCommand {
        try files.locked {
            let state = try ready(); try match(prepared.capture,state:state)
            guard !prepared.recovery else { throw LocalStoreFailure.invalidInput }
            try admit(state.head,expected:prepared.capture.account.revision)
            var next = state.head; next.pending = prepared.command
            // Recheck the shared writer before the authorization linearization point.
            _ = try successor(next,after:state)
            try authorize(); _ = try commit(next,after:state); return prepared.command
        }
    }
    public func stagePrepared(_ prepared: LocalPreparedCommit, authorize: () throws -> Void) throws {
        try files.locked {
            let state = try ready(); try require(prepared.command,state:state.head)
            guard state.head.genesisID == prepared.capture.genesisID else { throw LocalStoreFailure.staleRevision }
            // The exact immutable bytes passed both codecs/reference/completion-head validation before admission.
            try authorize()
            try files.write(prepared.command.candidateKey,data:prepared.candidateBytes,maximumBytes:Self.blobLimit,immutable:true)
            try fault(.afterCandidateWrite)
        }
    }
    public func preflightLoad(capture: LocalStoreCapture, careerID: String) throws -> LocalPreparedLoad {
        try files.locked {
            let state = try ready(); try match(capture,state:state); try admit(state.head,expected:capture.account.revision)
            _ = try successor(loadHead(careerID,state:state),after:state)
            return LocalPreparedLoad(capture:capture,careerID:careerID)
        }
    }
    public func loadPrepared(_ prepared: LocalPreparedLoad, authorize: () throws -> Void) throws -> LocalAccountSnapshot {
        try files.locked {
            let state = try ready(); try match(prepared.capture,state:state); try admit(state.head,expected:prepared.capture.account.revision)
            let next = try loadHead(prepared.careerID,state:state)
            _ = try successor(next,after:state)
            try authorize(); return try commit(next,after:state).snapshot
        }
    }
    private func loadHead(_ id: String, state: State) throws -> LocalAccountHead {
        guard let ref = state.head.careers[id] else { throw LocalStoreFailure.unknownCareer }
        _ = try read(ref,genesis:state.head.genesisID)
        guard state.head.balance > 0 else { throw LocalStoreFailure.insufficientCredits }
        var next = state.head; let revision = try following(state.head.revision)
        next.balance -= 1; next.current = id
        next.ledger.append(.object(["id":.string("load-\(revision)"),"revision":.integer(revision),"kind":.string("load"),"career_id":.string(id),"delta":.integer(-1),"balance":.integer(next.balance)]))
        return next
    }
    private func capture(_ state: State) throws -> LocalStoreCapture {
        let ref = state.head.current.flatMap{state.head.careers[$0]}
        let record = try ref.map{try read($0,genesis:state.head.genesisID)}
        let staged: LocalCareerRecord?
        if let p = state.head.pending, let data = try files.read(p.candidateKey,maximumBytes:Self.blobLimit) { staged = try decodeCandidate(data,command:p,genesis:state.head.genesisID) } else { staged = nil }
        return LocalStoreCapture(account:state.head.snapshot,currentReference:ref,currentRecord:record,stagedRecord:staged,draftScope:GameDataBundle.hash(Data(("local-ui-drafts:v1|"+state.head.genesisID).utf8)),accountKey:accountKey,genesisID:state.head.genesisID,headHash:state.hash)
    }
    private func match(_ capture: LocalStoreCapture, state: State) throws {
        guard capture.accountKey == accountKey, capture.genesisID == state.head.genesisID, capture.headHash == state.hash, capture.account.revision == state.head.revision else { throw LocalStoreFailure.staleRevision }
    }
    private func preflightCompletion(_ result: LocalCareerRecord, command: LocalPendingCommand, state: State) throws -> Data {
        guard result.careerID == command.careerID else { throw LocalStoreFailure.invalidInput }
        let data = try LocalStoreCodec.wrap(candidate(result,command:command,genesis:state.head.genesisID),maximumBytes:Self.blobLimit)
        _ = try decodeCandidate(data,command:command,genesis:state.head.genesisID)
        let ref = try LocalCareerReference(record:result,revision:command.reservedRevision,blobHash:GameDataBundle.hash(data))
        var completed = state.head; completed.pending = nil; completed.current = result.careerID; completed.careers[result.careerID] = ref
        _ = try successor(completed,after:state,candidateData:data)
        return data
    }
    private struct State { let head: LocalAccountHead, hash: String, claim: LocalAccountClaim, bytes: Data }
    private func ready(allowInitialize: Bool = false, recordOpening: ((LocalAccountOpeningWitness) -> Void)? = nil) throws -> State {
        var claim = try claims.load(accountKey:accountKey)
        guard claim == nil || claim?.origin == .file else{throw LocalStoreFailure.claimUnavailable}
        var data = try files.read("account",maximumBytes:Self.headLimit)
        if claim == nil {
            guard data == nil else { throw LocalStoreFailure.claimUnavailable }; guard allowInitialize else { throw LocalStoreFailure.uninitialized }
            let added = try LocalAccountClaim(accountKey:accountKey,genesisID:UUID().uuidString.lowercased(),phase:.initializing,revision:0,headHash:nil)
            let genesisBytes = try LocalStoreCodec.wrap(LocalAccountHead.genesis(added).json)
            recordOpening?(LocalAccountOpeningWitness(accountKey:accountKey,genesisID:added.genesisID,headHash:GameDataBundle.hash(genesisBytes),revision:1))
            try claims.addInitializing(added); claim = added; try fault(.afterClaimAdd)
        }
        let old = claim!; guard old.accountKey == accountKey else { throw LocalStoreFailure.claimUnavailable }
        if old.phase == .initializing && data == nil {
            data = try LocalStoreCodec.wrap(LocalAccountHead.genesis(old).json)
            recordOpening?(LocalAccountOpeningWitness(accountKey:accountKey,genesisID:old.genesisID,headHash:GameDataBundle.hash(data!),revision:1))
            try fault(.beforeHeadReplace); try files.write("account",data:data!,maximumBytes:Self.headLimit); try fault(.afterHeadReplace)
        }
        guard let bytes = data else { throw LocalStoreFailure.corrupt }
        let head = try LocalAccountHead(json:LocalStoreCodec.unwrap(bytes,maximumBytes:Self.headLimit)), hash = GameDataBundle.hash(bytes)
        guard head.accountKey == accountKey, head.genesisID == old.genesisID else { throw LocalStoreFailure.corrupt }
        if old.phase == .initializing {
            guard head.json == LocalAccountHead.genesis(old).json else { throw LocalStoreFailure.corrupt }
        } else if head.revision == old.revision && hash == old.headHash {
            recordOpening?(LocalAccountOpeningWitness(accountKey:accountKey,genesisID:head.genesisID,headHash:hash,revision:head.revision))
            return State(head:head,hash:hash,claim:old,bytes:bytes)
        }
        else {
            guard head.revision == old.revision+1, head.previousRevision == old.revision, head.previousHash == old.headHash,
                  let prior = try files.read("predecessor",maximumBytes:Self.headLimit), GameDataBundle.hash(prior) == old.headHash else { throw LocalStoreFailure.corrupt }
            let previous = try LocalAccountHead(json:LocalStoreCodec.unwrap(prior,maximumBytes:Self.headLimit))
            guard previous.accountKey == accountKey, previous.genesisID == old.genesisID, previous.revision == old.revision else { throw LocalStoreFailure.corrupt }
            try validateTransition(previous,next:head)
        }
        recordOpening?(LocalAccountOpeningWitness(accountKey:accountKey,genesisID:head.genesisID,headHash:hash,revision:head.revision))
        let next = try old.followingReadyHead(revision:head.revision,headHash:hash)
        // A readable post-rename head is not yet proof of a successful durability barrier.
        try files.synchronize("account")
        if old.phase == .ready { try files.synchronize("predecessor") }
        try fault(.beforeWitnessUpdate); try claims.replace(expected:old,with:next); try fault(.afterWitnessUpdate)
        return State(head:head,hash:hash,claim:next,bytes:bytes)
    }
    private func following(_ revision: Int64) throws -> Int64 { guard revision < LocalStoreCodec.maximumRevision else { throw LocalStoreFailure.revisionExhausted }; return revision+1 }
    private func commit(_ changed: LocalAccountHead, after state: State) throws -> LocalAccountHead {
        let encoded = try successor(changed,after:state), next = encoded.head, data = encoded.bytes
        // The sole direct predecessor is repair evidence only, never a current-state pointer.
        try files.write("predecessor",data:state.bytes,maximumBytes:Self.headLimit)
        try fault(.beforeHeadReplace); try files.write("account",data:data,maximumBytes:Self.headLimit); try fault(.afterHeadReplace)
        let claim = try state.claim.followingReadyHead(revision:next.revision,headHash:GameDataBundle.hash(data))
        try fault(.beforeWitnessUpdate); try claims.replace(expected:state.claim,with:claim); try fault(.afterWitnessUpdate); return next
    }
    private func successor(_ changed: LocalAccountHead, after state: State, candidateData: Data? = nil) throws -> (head:LocalAccountHead,bytes:Data) {
        var next = changed; next.revision = try following(state.head.revision); next.previousRevision = state.head.revision; next.previousHash = state.hash
        _ = try LocalAccountHead(json:next.json); try validateTransition(state.head,next:next,candidateData:candidateData)
        return (next,try LocalStoreCodec.wrap(next.json))
    }
    private func validateTransition(_ old: LocalAccountHead, next: LocalAccountHead, candidateData: Data? = nil) throws {
        guard old.accountKey == next.accountKey, old.genesisID == next.genesisID, next.revision == old.revision+1 else { throw LocalStoreFailure.corrupt }
        if old.pending == nil, let pending = next.pending {
            guard next.balance == old.balance, next.ledger == old.ledger, next.careers == old.careers, next.current == old.current,
                  pending.action == .createCareer ? old.careers[pending.careerID] == nil : (old.current == pending.careerID && pending.source == old.careers[pending.careerID]) else { throw LocalStoreFailure.corrupt }
        } else if let pending = old.pending, next.pending == nil {
            guard next.balance == old.balance, next.ledger == old.ledger, next.current == pending.careerID,
                  let ref = next.careers[pending.careerID], ref.revision == pending.reservedRevision else { throw LocalStoreFailure.corrupt }
            var others = next.careers; others.removeValue(forKey:pending.careerID)
            var previous = old.careers; previous.removeValue(forKey:pending.careerID)
            guard others == previous else { throw LocalStoreFailure.corrupt }
            guard let data = try candidateData ?? files.read(ref.blobKey,maximumBytes:Self.blobLimit), GameDataBundle.hash(data) == ref.blobHash else { throw LocalStoreFailure.corrupt }
            let record = try decodeCandidate(data,command:pending,genesis:old.genesisID)
            guard try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash) == ref else { throw LocalStoreFailure.corrupt }
        } else if old.pending == nil && next.pending == nil {
            guard old.balance > 0, next.balance == old.balance-1, next.careers == old.careers, let current = next.current, old.careers[current] != nil,
                  next.ledger.count == old.ledger.count+1, Array(next.ledger.dropLast()) == old.ledger else { throw LocalStoreFailure.corrupt }
            let expected = LocalJSONValue.object(["id":.string("load-\(next.revision)"),"revision":.integer(next.revision),"kind":.string("load"),"career_id":.string(current),"delta":.integer(-1),"balance":.integer(next.balance)])
            guard next.ledger.last == expected else { throw LocalStoreFailure.corrupt }; _ = try read(old.careers[current]!,genesis:old.genesisID)
        } else { throw LocalStoreFailure.corrupt }
    }
    private func admit(_ head: LocalAccountHead, expected: Int64) throws { guard head.pending == nil else { throw LocalStoreFailure.pendingCommand }; guard head.revision == expected else { throw LocalStoreFailure.staleRevision } }
    private func require(_ p: LocalPendingCommand, state: LocalAccountHead) throws { guard state.pending == p, p.accountKey == accountKey, p.reservedRevision == state.revision else { throw LocalStoreFailure.staleRevision } }
    private func candidate(_ record: LocalCareerRecord, command: LocalPendingCommand, genesis: String) throws -> LocalJSONValue { .object(["schema_version":.integer(1),"account_key":.string(accountKey),"genesis_id":.string(genesis),"command_digest":.string(try command.digest),"source_hash":command.source.map{.string($0.blobHash)} ?? .null,"reserved_revision":.integer(command.reservedRevision),"record":record.json]) }
    private func decodeCandidate(_ data: Data, command: LocalPendingCommand, genesis: String) throws -> LocalCareerRecord {
        let d = try candidateFields(data)
        guard d["account_key"] == .string(accountKey), d["genesis_id"] == .string(genesis), d["command_digest"] == .string(try command.digest), d["source_hash"] == (command.source.map{.string($0.blobHash)} ?? .null), d["reserved_revision"] == .integer(command.reservedRevision) else { throw LocalStoreFailure.corrupt }
        let record = try LocalCareerRecord(json:d["record"]!); guard record.careerID == command.careerID else { throw LocalStoreFailure.corrupt }; return record
    }
    private func candidateFields(_ data: Data) throws -> [String:LocalJSONValue] {
        let d = try LocalStoreCodec.object(LocalStoreCodec.unwrap(data,maximumBytes:Self.blobLimit),keys:["schema_version","account_key","genesis_id","command_digest","source_hash","reserved_revision","record"])
        guard d["schema_version"] == .integer(1), LocalStoreCodec.isHash(try LocalStoreCodec.string(d,"command_digest")), d["source_hash"] == .null || d["source_hash"]?.string.map(LocalStoreCodec.isHash) == true else { throw LocalStoreFailure.corrupt }; return d
    }
    private func read(_ ref: LocalCareerReference, genesis: String) throws -> LocalCareerRecord {
        guard let data = try files.read(ref.blobKey,maximumBytes:Self.blobLimit), GameDataBundle.hash(data) == ref.blobHash else { throw LocalStoreFailure.corrupt }
        let d = try candidateFields(data)
        guard d["account_key"] == .string(accountKey), d["genesis_id"] == .string(genesis), d["reserved_revision"] == .integer(ref.revision) else { throw LocalStoreFailure.corrupt }
        let record = try LocalCareerRecord(json:d["record"]!), verified = try LocalCareerReference(record:record,revision:ref.revision,blobHash:ref.blobHash)
        guard verified == ref else { throw LocalStoreFailure.corrupt }; return record
    }
}
