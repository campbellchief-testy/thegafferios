import Foundation
import Darwin
import SQLite3

// Independent synthetic persisted-corruption controls; all state is disposable.
// No real Keychain provider is instantiated. This is not a production SQL API.
final class QAClaims: LocalAccountClaimStore {
    var value: LocalAccountClaim?
    var writes = 0
    func load(accountKey: String) throws -> LocalAccountClaim? { value }
    func addInitializing(_ claim: LocalAccountClaim) throws {
        guard value == nil, claim.phase == .initializing else { throw LocalStoreFailure.claimUnavailable }
        value = claim; writes += 1
    }
    func replace(expected: LocalAccountClaim, with next: LocalAccountClaim) throws {
        guard value == expected, next.genesisID == expected.genesisID, next.accountKey == expected.accountKey,
              next.phase == .ready, next.revision > expected.revision else { throw LocalStoreFailure.claimUnavailable }
        value = next; writes += 1
    }
}

@main struct PersistedCorruptionQA {
    enum QAError: Error { case failed(String), sql(Int32), injected }
    static let account = String(repeating: "a", count: 64)
    static let other = String(repeating: "b", count: 64)
    static let career = "20000000-0000-4000-8000-000000000001"
    static let foreignGenesis = "30000000-0000-4000-8000-000000000002"
    static var checks = 0, cases = 0
    static func check(_ value: @autoclosure () throws -> Bool, _ label: String) throws {
        guard try value() else { throw QAError.failed(label) }; checks += 1
    }
    struct State {
        let root: URL, db: URL, claims: QAClaims
        let command: LocalPendingCommand?
    }
    enum Setup { case genesis, finished, staged, unstaged, successor, initializing }
    static func store(_ s: State, fault: @escaping (SQLiteStoreFaultPoint) throws -> Void = { _ in }) throws -> LocalSQLiteGameStore {
        try LocalSQLiteGameStore(root: s.root, accountKey: account, claims: s.claims, protection: .temporaryTestPOSIX, fault: fault)
    }
    static func make(_ mode: Setup) throws -> State {
        guard let p = Darwin.realpath(NSTemporaryDirectory(), nil) else { throw QAError.failed("realpath") }
        let path = String(cString: p); free(p)
        let root = URL(fileURLWithPath: path).appendingPathComponent("gaffer-sqlite-s2-qa-" + UUID().uuidString.lowercased())
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let claims = QAClaims()
        var s = State(root: root, db: root.appendingPathComponent("gaffer-sqlite-" + account + "/game.sqlite"), claims: claims, command: nil)
        let initial = try store(s)
        if mode == .initializing {
            let interrupted = try store(s, fault: { if $0 == .afterGenesisCommit { throw QAError.injected } })
            do { _ = try interrupted.openAccount(); throw QAError.failed("genesis fault not reached") }
            catch QAError.injected { }
            try check(claims.value?.phase == .initializing, "actual initializing claim retained")
            return s
        }
        _ = try initial.openAccount()
        if mode == .genesis { return s }
        let record = try LocalCareerRecord(careerID: career, name: "QA storage-only record", world: LocalWorldState(state: .object([
            "human_club_key": .integer(0), "clubs": .array([.object(["name": .string("QA synthetic storage shape")])]),
            "calendar": .object(["season": .integer(1), "week": .integer(1)]), "storage_test_only": .bool(true)
        ])))
        let prepared = try initial.preflight(capture: initial.captureCurrent(), action: .createCareer, careerID: career, input: .object(["original": .string("qa")]), result: record)
        let command = try initial.reservePrepared(prepared, authorize: {})
        if mode != .unstaged { try initial.stagePrepared(prepared, authorize: {}) }
        s = State(root: root, db: s.db, claims: claims, command: command)
        if mode == .staged || mode == .unstaged { return s }
        _ = try initial.finish(command)
        if mode == .successor {
            let lost = try store(s, fault: { if $0 == .afterHeadCommit { throw QAError.injected } })
            do { _ = try lost.loadCareer(career, expectedRevision: initial.library().revision); throw QAError.failed("successor fault not reached") }
            catch QAError.injected { }
        }
        return s
    }
    // Every raw connection is closed before any Store call. No raw DB file descriptor or bytes are inspected.
    static func raw<T>(_ s: State, _ body: (OpaquePointer) throws -> T) throws -> T {
        var db: OpaquePointer?
        let result = sqlite3_open_v2(s.db.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW, nil)
        guard result == SQLITE_OK, let db else {
            if let db { _ = sqlite3_close(db) }
            throw QAError.sql(result)
        }
        let value: T
        do {
            guard sqlite3_exec(db, "PRAGMA foreign_keys=ON", nil, nil, nil) == SQLITE_OK else { throw QAError.failed("raw FK enable") }
            try statement(db, "PRAGMA foreign_keys") { st in
                guard sqlite3_step(st) == SQLITE_ROW, sqlite3_column_int(st, 0) == 1 else { throw QAError.failed("raw FK readback") }
            }
            value = try body(db)
        } catch {
            let closed = sqlite3_close(db); guard closed == SQLITE_OK else { throw QAError.sql(closed) }
            throw error
        }
        let closed = sqlite3_close(db); guard closed == SQLITE_OK else { throw QAError.sql(closed) }
        return value
    }
    static func statement<T>(_ db: OpaquePointer, _ sql: String, _ body: (OpaquePointer) throws -> T) throws -> T {
        var stmt: OpaquePointer?
        let result = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        guard result == SQLITE_OK, let stmt else { throw QAError.sql(result) }
        defer { sqlite3_finalize(stmt) }; return try body(stmt)
    }
    static func update(_ s: State, _ sql: String, allowOrphan: Bool = false) throws {
        try raw(s) { db in
            if allowOrphan {
                // Exactly one intended orphan/FK-corruption preparation; ordinary tampering keeps FK enabled.
                guard sql == "DELETE FROM store_meta", sqlite3_exec(db, "PRAGMA foreign_keys=OFF", nil, nil, nil) == SQLITE_OK else { throw QAError.failed("orphan setup guard") }
                try statement(db, "PRAGMA foreign_keys") { st in
                    guard sqlite3_step(st) == SQLITE_ROW, sqlite3_column_int(st, 0) == 0 else { throw QAError.failed("orphan FK readback") }
                }
            }
            try statement(db, sql) { st in
                let result = sqlite3_step(st); guard result == SQLITE_DONE else { throw QAError.sql(result) }
                guard sqlite3_changes(db) == 1 else { throw QAError.failed("tamper must affect exactly one row") }
            }
        }
    }
    static func data(_ s: State, _ sql: String) throws -> Data {
        try raw(s) { db in try statement(db, sql) { st in
            guard sqlite3_step(st) == SQLITE_ROW, let p = sqlite3_column_blob(st, 0) else { throw QAError.failed("missing raw canonical") }
            return Data(bytes: p, count: Int(sqlite3_column_bytes(st, 0)))
        } }
    }
    static func replaceData(_ s: State, _ table: String, _ whereSQL: String, _ bytes: Data) throws {
        let hash = GameDataBundle.hash(bytes)
        try raw(s) { db in try statement(db, "UPDATE \(table) SET canonical=?,hash=? WHERE \(whereSQL)") { st in
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            let bound = bytes.withUnsafeBytes { sqlite3_bind_blob(st, 1, $0.baseAddress, Int32($0.count), transient) }
            guard bound == SQLITE_OK, sqlite3_bind_text(st, 2, hash, -1, transient) == SQLITE_OK else { throw QAError.failed("bind tamper") }
            let result = sqlite3_step(st); guard result == SQLITE_DONE, sqlite3_changes(db) == 1 else { throw QAError.sql(result) }
        } }
    }
    static func snapshot(_ s: State) throws -> [String] {
        try raw(s) { db in
            var rows: [String] = []
            for (table, order) in [("store_meta", "singleton"), ("account_heads", "role"), ("career_blobs", "blob_key")] {
                try statement(db, "SELECT * FROM \(table) ORDER BY \(order)") { st in
                    while true {
                        let result = sqlite3_step(st); if result == SQLITE_DONE { break }
                        guard result == SQLITE_ROW else { throw QAError.sql(result) }
                        var row = [table]
                        for col in 0..<sqlite3_column_count(st) {
                            let kind = sqlite3_column_type(st, col)
                            if kind == SQLITE_NULL { row.append("null") }
                            else if kind == SQLITE_INTEGER { row.append("integer:" + String(sqlite3_column_int64(st, col))) }
                            else {
                                let n = Int(sqlite3_column_bytes(st, col))
                                guard let p = sqlite3_column_blob(st, col) else { throw QAError.failed("snapshot value") }
                                row.append("\(kind):" + Data(bytes: p, count: n).base64EncodedString())
                            }
                        }
                        rows.append(row.joined(separator: "|"))
                    }
                }
            }
            return rows
        }
    }
    static func bindClaimToCurrent(_ s: State) throws {
        let bytes = try data(s, "SELECT canonical FROM account_heads WHERE role='current'")
        let head = try LocalStoreCodec.unwrap(bytes, maximumBytes: LocalSQLiteSchema.headLimit).object!
        s.claims.value = try LocalAccountClaim(accountKey: account, genesisID: s.claims.value!.genesisID, phase: .ready, revision: head["revision"]!.integer!, headHash: GameDataBundle.hash(bytes))
    }
    static func mutateHead(_ s: State, _ mutation: (inout [String:LocalJSONValue]) throws -> Void) throws {
        let bytes = try data(s, "SELECT canonical FROM account_heads WHERE role='current'")
        var head = try LocalStoreCodec.unwrap(bytes, maximumBytes: LocalSQLiteSchema.headLimit).object!
        try mutation(&head)
        let wrapped = try LocalStoreCodec.wrap(.object(head), maximumBytes: LocalSQLiteSchema.headLimit)
        try replaceData(s, "account_heads", "role='current'", wrapped)
    }
    static func mutateCandidate(_ s: State, pending: Bool, _ mutation: (inout [String:LocalJSONValue]) throws -> Void) throws {
        let key: String
        if pending { key = s.command!.candidateKey }
        else {
            let head = try LocalStoreCodec.unwrap(data(s, "SELECT canonical FROM account_heads WHERE role='current'"), maximumBytes: LocalSQLiteSchema.headLimit).object!
            key = try LocalCareerReference(json: head["careers"]!.object![career]!).blobKey
        }
        let whereSQL = "blob_key='\(key)'"
        var candidate = try LocalStoreCodec.unwrap(data(s, "SELECT canonical FROM career_blobs WHERE \(whereSQL)"), maximumBytes: LocalSQLiteSchema.blobLimit).object!
        try mutation(&candidate)
        let bytes = try LocalStoreCodec.wrap(.object(candidate), maximumBytes: LocalSQLiteSchema.blobLimit)
        try replaceData(s, "career_blobs", whereSQL, bytes)
        if !pending {
            // Deliberately bind ref, head and witness to the mutated candidate so deeper retained invariants are reached.
            try mutateHead(s) { head in
                var refs = head["careers"]!.object!, ref = refs[career]!.object!
                ref["blob_hash"] = .string(GameDataBundle.hash(bytes)); refs[career] = .object(ref); head["careers"] = .object(refs)
            }
            try bindClaimToCurrent(s)
        }
    }
    static func negative(_ name: String, mode: Setup = .finished, expected: LocalStoreFailure = .corrupt, tamper: (State) throws -> Void, read: (State) throws -> Void = { _ = try store($0).library() }) throws {
        let s = try make(mode); defer { try? FileManager.default.removeItem(at: s.root) }
        try tamper(s)
        let rows = try snapshot(s), claim = s.claims.value, writes = s.claims.writes
        do { try read(s); throw QAError.failed("accepted " + name) }
        catch let error as LocalStoreFailure { try check(error == expected, name + " expected \(expected), got \(error)") }
        try check(snapshot(s) == rows, name + " tampered logical rows unchanged")
        try check(s.claims.value == claim && s.claims.writes == writes, name + " old claim/no grant/debit unchanged")
        cases += 1; print("PASS negative \(name): \(expected), logical rows+oldclaim unchanged"); fflush(stdout)
    }
    static func controls() throws {
        let healthy = try make(.finished); defer { try? FileManager.default.removeItem(at: healthy.root) }
        let rows = try snapshot(healthy), claim = healthy.claims.value, writes = healthy.claims.writes
        _ = try store(healthy).captureCurrent()
        try check(snapshot(healthy) == rows && healthy.claims.value == claim && healthy.claims.writes == writes, "healthy read zero application writes")
        cases += 1; print("PASS healthy exact witness: no row/claim writes")
        let successor = try make(.successor); defer { try? FileManager.default.removeItem(at: successor.root) }
        let before = try snapshot(successor), old = successor.claims.value!, count = successor.claims.writes
        let observed = try store(successor).captureCurrent()
        try check(observed.account.revision == old.revision + 1 && observed.account.balance == 499 && observed.account.ledger.count == 2, "actual direct successor recovered without new debit")
        try check(snapshot(successor) == before && successor.claims.writes == count + 1 && successor.claims.value?.headHash == GameDataBundle.hash(data(successor, "SELECT canonical FROM account_heads WHERE role='current'")), "recovery only advances witness to exact head")
        cases += 1; print("PASS genuine direct successor: actual barrier, witness-only advancement")
        let initializing = try make(.initializing); defer { try? FileManager.default.removeItem(at: initializing.root) }
        let genesisRows = try snapshot(initializing), oldGenesis = initializing.claims.value!, n = initializing.claims.writes
        let genesis = try store(initializing).library()
        try check(genesis.balance == 500 && genesis.ledger.count == 1 && genesis.revision == 1, "exact initializing genesis repaired")
        try check(snapshot(initializing) == genesisRows && initializing.claims.value?.genesisID == oldGenesis.genesisID && initializing.claims.writes == n + 1, "same genesis rows; only witness repaired")
        cases += 1; print("PASS initializing exact genesis: one grant, witness-only repair")
        let pending = try make(.unstaged); defer { try? FileManager.default.removeItem(at: pending.root) }
        let pendingRows = try snapshot(pending), pendingClaim = pending.claims.value, pendingWrites = pending.claims.writes
        let capture = try store(pending).captureCurrent(), staged = try store(pending).stagedResult(for: pending.command!)
        try check(capture.account.pending == pending.command && capture.stagedRecord == nil && staged == nil && capture.account.balance == 500, "unstaged pending valid nil, exact input retained")
        try check(snapshot(pending) == pendingRows && pending.claims.value == pendingClaim && pending.claims.writes == pendingWrites, "unstaged read zero row/claim changes")
        cases += 1; print("PASS missing UNSTAGED pending candidate: valid nil, pending/input/wallet retained")
    }
    static func run() throws {
        try controls()
        try negative("head row hash versus bytes", tamper: { try update($0, "UPDATE account_heads SET hash='\(other)' WHERE role='current'") })
        try negative("head inner envelope checksum", tamper: { s in
            var envelope = try LocalJSONValue.decode(data(s, "SELECT canonical FROM account_heads WHERE role='current'"), maximumBytes: LocalSQLiteSchema.headLimit).object!
            envelope["sha256"] = .string(other)
            try replaceData(s, "account_heads", "role='current'", LocalJSONValue.object(envelope).encoded())
        })
        try negative("SQL revision versus canonical", tamper: { try update($0, "UPDATE account_heads SET revision=revision+1 WHERE role='current'") })
        for field in ["balance", "ledger", "pending"] {
            try negative("matching-hash semantic " + field, tamper: { s in
                try mutateHead(s) { head in
                    if field == "balance" { head[field] = .integer(499) }
                    else if field == "ledger" { head[field] = .array([]) }
                    else { head[field] = .object([:]) }
                }
                try bindClaimToCurrent(s)
            })
        }
        for (name, sql) in [
            ("foreign metadata account", "UPDATE store_meta SET account_key='\(other)'"),
            ("foreign metadata genesis", "UPDATE store_meta SET genesis_id='\(foreignGenesis)'"),
            ("forbidden import pair", "UPDATE store_meta SET import_revision=1,import_hash='\(other)'"),
            ("forbidden migration flag", "UPDATE store_meta SET migration_complete=1"),
            ("missing metadata FK corruption", "DELETE FROM store_meta"),
            ("claimed ready missing head", "DELETE FROM account_heads WHERE role='current'")
        ] { try negative(name, tamper: { try update($0, sql, allowOrphan: name == "missing metadata FK corruption") }) }
        try negative("nonempty DB absent claim", expected: .claimUnavailable, tamper: { $0.claims.value = nil }, read: { _ = try store($0).openAccount() })
        for offset in [Int64(0), 1, -2] {
            try negative("ready witness mismatch offset\(offset)", tamper: { s in
                let old = s.claims.value!
                s.claims.value = try LocalAccountClaim(accountKey: account, genesisID: old.genesisID, phase: .ready, revision: old.revision + offset, headHash: offset == 0 ? other : old.headHash)
            })
        }
        try negative("lagging successor missing predecessor", mode: .successor, tamper: { try update($0, "DELETE FROM account_heads WHERE role='predecessor'") })
        try negative("lagging successor malformed predecessor", mode: .successor, tamper: { try update($0, "UPDATE account_heads SET canonical=X'00' WHERE role='predecessor'") })
        try negative("lagging successor invalid transition", mode: .successor, tamper: { s in
            try mutateHead(s) { h in h["balance"] = .integer(500); var ledger = h["ledger"]!.array!; ledger.removeLast(); h["ledger"] = .array(ledger) }
        })
        try negative("initializing cannot bless non-genesis", mode: .finished, tamper: { s in
            s.claims.value = try LocalAccountClaim(accountKey: account, genesisID: s.claims.value!.genesisID, phase: .initializing, revision: 0, headHash: nil)
        })
        try negative("FINISHED missing referenced blob", tamper: { try update($0, "DELETE FROM career_blobs") }, read: { _ = try store($0).resumeCurrent() })
        try negative("FINISHED blob row hash versus bytes", tamper: { try update($0, "UPDATE career_blobs SET hash='\(other)'") }, read: { _ = try store($0).captureCurrent() })
        for field in ["account_key", "genesis_id", "reserved_revision", "record"] {
            try negative("FINISHED matching-hash candidate " + field, tamper: { s in
                try mutateCandidate(s, pending: false) { d in
                    switch field {
                    case "account_key": d[field] = .string(other)
                    case "genesis_id": d[field] = .string(foreignGenesis)
                    case "reserved_revision": d[field] = .integer(999)
                    default: var record = d[field]!.object!; record["name"] = .string("ref-mismatch"); d[field] = .object(record)
                    }
                }
            }, read: { _ = try store($0).captureCurrent() })
        }
        for field in ["command_digest", "source_hash", "account_key", "genesis_id", "reserved_revision", "record"] {
            try negative("PENDING present matching-hash candidate " + field, mode: .staged, tamper: { s in
                try mutateCandidate(s, pending: true) { d in
                    switch field {
                    case "command_digest", "source_hash", "account_key": d[field] = .string(other)
                    case "genesis_id": d[field] = .string(foreignGenesis)
                    case "reserved_revision": d[field] = .integer(999)
                    default: d[field] = .object([:])
                    }
                }
            }, read: { _ = try store($0).stagedResult(for: $0.command!) })
        }
        print("PASS independent persisted-corruption QA: \(cases) cases / \(checks) assertions; injected claims, disposable SQLite rows only; no app/Keychain/device claims")
    }
    static func main() {
        do { try run() } catch { fputs("FAIL independent persisted-corruption QA: \(error)\n", stderr); exit(1) }
    }
}
