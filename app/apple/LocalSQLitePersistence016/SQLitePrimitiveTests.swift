import Foundation
import Darwin
import SQLite3

@main enum SQLitePrimitiveTests {
    private static var checks = 0
    private static let hashA = String(repeating: "a", count: 64), hashB = String(repeating: "b", count: 64)
    private static let genesis = "00000000-0000-4000-8000-000000000001"
    private enum ProbeError: Error { case deliberate }
    private static func check(_ value: @autoclosure () throws -> Bool, _ message: String) throws {
        checks += 1; guard try value() else { throw NSError(domain: "SQLiteS1", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
    }
    private static func rejects(_ expected: LocalSQLiteFailure? = nil, _ work: () throws -> Void) throws {
        do { try work() } catch let error as LocalSQLiteFailure { try check(expected == nil || expected == error, "Unexpected typed error: \(error)"); return }
        throw NSError(domain: "SQLiteS1", code: 2, userInfo: [NSLocalizedDescriptionKey: "Expected primitive rejection"])
    }
    private static func root() throws -> URL {
        guard let pointer = Darwin.realpath(NSTemporaryDirectory(), nil) else { throw LocalSQLiteFailure.cannotOpen }
        let physical = String(cString: pointer); free(pointer)
        let url = URL(fileURLWithPath: physical).appendingPathComponent("gaffer-sqlite-" + UUID().uuidString.lowercased(), isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]); return url
    }
    private static func open(_ root: URL, _ mode: SQLiteCreationPolicy = .openExisting) throws -> LocalSQLiteConnection {
        try LocalSQLiteConnection(atTrustedURL: root.appendingPathComponent("game.sqlite"), creationPolicy: mode, protection: .temporaryTestPOSIX)
    }

    private static func head(_ revision: Int64 = 1, _ role: SQLiteHeadRole = .current) -> SQLiteHead {
        SQLiteHead(role: role, revision: revision, hash: revision == 1 ? hashA : hashB, canonical: Data("head-\(revision)".utf8))
    }
    private static func seed(_ root: URL) throws -> LocalSQLiteConnection {
        let connection = try open(root, .createNew)
        try connection.withImmediateTransaction { try connection.insertMetadata(accountKey: hashA, genesisID: genesis); try connection.insertHead(head()) }
        return connection
    }
    // Test-only raw C connection corrupts/inspects disposable schema deliberately. It is not a product query API.
    private static func raw(_ root: URL, _ sql: String) throws {
        var db: OpaquePointer?
        guard sqlite3_open_v2(root.appendingPathComponent("game.sqlite").path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW, nil) == SQLITE_OK, let db else { throw ProbeError.deliberate }
        defer { sqlite3_close(db) }
        let status = sqlite3_exec(db, sql, nil, nil, nil)
        guard status == SQLITE_OK else { throw NSError(domain: "SQLiteRawTest", code: Int(status)) }
    }
    private static func primitives() throws {
        let directory = try root(); defer { try? FileManager.default.removeItem(at: directory) }
        let connection = try seed(directory)
        if directory.path.hasPrefix("/private/var/") {
            // Regression: Foundation may preserve macOS /var, which SQLite NOFOLLOW rejects.
            let alias = URL(fileURLWithPath: String(directory.path.dropFirst("/private".count))).appendingPathComponent("game.sqlite")
            try rejects(.invalidInput) { _ = try LocalSQLiteConnection(atTrustedURL: alias, creationPolicy: .openExisting, protection: .temporaryTestPOSIX) }
        }
        try check(connection.metadata() == SQLiteMetadata(accountKey: hashA, genesisID: genesis, importRevision: nil, importHash: nil, migrationComplete: false), "Typed SQL NULL metadata survives")
        try check(connection.policy.journalMode == "delete" && connection.policy.synchronous == 3 && connection.policy.fullfsync == 1 && connection.policy.foreignKeys == 1 && connection.policy.tempStore == 2 && connection.policy.busyTimeout == 100, "Effective durability policy")
        print("SQLite \(connection.policy.libraryVersion); DELETE/EXTRA/fullfsync/FK/MEMORY; temporary macOS POSIX only")
        let binary = Data([0, 255, 0, 65] + Array("£⚽東京".utf8))
        let blob = SQLiteBlob(key: "career-1", hash: hashA, canonical: binary)
        try connection.withImmediateTransaction { try connection.storeImmutable(blob); try connection.storeImmutable(blob) }
        try check(connection.career(blob.key) == blob, "Binary/NUL/UTF8 exact round trip")
        try rejects(.immutableCollision) { try connection.withImmediateTransaction { try connection.storeImmutable(SQLiteBlob(key: blob.key, hash: hashA, canonical: Data([9]))) } }
        try check(connection.career(blob.key) == blob, "Immutable bytes preserved")
        try rejects(.invalidInput) { try connection.withImmediateTransaction { try connection.storeImmutable(SQLiteBlob(key: "../escape", hash: hashA, canonical: binary)) } }
        try rejects(.invalidInput) { try connection.withImmediateTransaction { try connection.insertHead(SQLiteHead(role: .predecessor, revision: Int64.max, hash: hashA, canonical: binary)) } }
        try rejects(.invalidInput) { try connection.withImmediateTransaction { try connection.replaceCurrent(expectedRevision: Int64.max, expectedHash: hashA, with: head(2)) } }
        try rejects(.invalidInput) { try connection.withImmediateTransaction { try connection.insertHead(SQLiteHead(role: .predecessor, revision: 1, hash: hashA, canonical: Data(repeating: 0, count: LocalSQLiteSchema.headLimit + 1))) } }
        try rejects(.invalidInput) { try connection.withImmediateTransaction { try connection.storeImmutable(SQLiteBlob(key: "too-large", hash: hashA, canonical: Data(repeating: 1, count: LocalSQLiteSchema.blobLimit + 1))) } }
        try rejects(.transactionState) { try connection.insertHead(head(1, .predecessor)) }
        try rejects(.transactionState) { try connection.withReadTransaction { try connection.insertHead(head(1, .predecessor)) } }
        try rejects(.transactionState) { try connection.withImmediateTransaction { try connection.withReadTransaction {} } }
        try rejects(.constraint) { try connection.withImmediateTransaction { try connection.insertMetadata(accountKey: hashA, genesisID: genesis) } }
        do {
            try connection.withImmediateTransaction { try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)); throw ProbeError.deliberate }
            throw NSError(domain: "SQLiteS1", code: 3)
        } catch ProbeError.deliberate {}
        try check(connection.head(.current) == head(), "Throw rolls back complete transaction")
        try rejects(.staleRevision) { try connection.withImmediateTransaction { try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashB, with: head(2)) } }
        try connection.withImmediateTransaction { try connection.insertHead(head(1, .predecessor)); try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)) }
        try rejects(.staleRevision) { try connection.withImmediateTransaction { try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)) } }
        let maximum = SQLiteBlob(key: String(repeating: "x", count: 160), hash: hashB, canonical: Data(repeating: 173, count: LocalSQLiteSchema.blobLimit))
        try connection.withImmediateTransaction { try connection.storeImmutable(maximum) }
        try check(connection.career(maximum.key) == maximum, "Exact32MiB storage boundary")
        try connection.close(); try connection.close()
        try rejects(.closed) { _ = try connection.head(.current) }
        let reopened = try open(directory)
        try check(reopened.head(.current) == head(2) && reopened.head(.predecessor) == head(1, .predecessor), "Reopen exact current/predecessor")
        try check(reopened.career(blob.key) == blob && reopened.career(maximum.key) == maximum, "Reopen exact immutable records")
        try reopened.close()
        let before = try Data(contentsOf: directory.appendingPathComponent("game.sqlite"))
        let reader = try open(directory, .readOnlyExisting)
        try reader.withReadTransaction { try check(reader.head(.current) == head(2), "Read-only connection") }
        try rejects(.readOnly) { try reader.withImmediateTransaction {} }
        try reader.close()
        try check(Data(contentsOf: directory.appendingPathComponent("game.sqlite")) == before, "Reads/rejections do not change DB bytes")
        try rejects(.cannotOpen) { _ = try open(directory, .createNew) }
        try rejects(.protection) { _ = try LocalSQLiteConnection(atTrustedURL: directory.appendingPathComponent("game.sqlite"), creationPolicy: .readOnlyExisting, protection: .complete) }
    }
    private static func malformedDatabases() throws {
        for sql in ["PRAGMA user_version=2", "PRAGMA application_id=1", "CREATE TABLE extra(x)", "ALTER TABLE account_heads ADD COLUMN extra TEXT", "DROP TABLE career_blobs"] {
            let directory = try root(); defer { try? FileManager.default.removeItem(at: directory) }
            let connection = try seed(directory); try connection.close(); try raw(directory, sql)
            let before = try Data(contentsOf: directory.appendingPathComponent("game.sqlite"))
            try rejects(.incompatibleSchema) { _ = try open(directory) }
            try check(Data(contentsOf: directory.appendingPathComponent("game.sqlite")) == before, "Reject unknown schema without repair")
        }
        let missing = try root(); defer { try? FileManager.default.removeItem(at: missing) }
        try rejects(.cannotOpen) { _ = try open(missing, .readOnlyExisting) }
        try check(!FileManager.default.fileExists(atPath: missing.appendingPathComponent("game.sqlite").path), "Missing read does not create")
        let bad = missing.appendingPathComponent("game.sqlite")
        try Data("not sqlite".utf8).write(to: bad); guard chmod(bad.path, 0o600) == 0 else { throw ProbeError.deliberate }
        try rejects(.corrupt) { _ = try open(missing) }
        try FileManager.default.removeItem(at: bad)
        let target = missing.appendingPathComponent("target"); try Data([1]).write(to: target)
        try FileManager.default.createSymbolicLink(at: bad, withDestinationURL: target)
        try rejects(.invalidInput) { _ = try open(missing) }
        try FileManager.default.removeItem(at: bad)
        guard chmod(missing.path, 0o755) == 0 else { throw ProbeError.deliberate }
        try rejects(.cannotOpen) { _ = try open(missing, .createNew) }
        guard chmod(missing.path, 0o700) == 0 else { throw ProbeError.deliberate }
        // Real SQLite CHECK/STRICT/FK constraints, not merely Swift guards.
        let constraints = try seed(missing); try constraints.close()
        for sql in ["INSERT INTO account_heads(role,revision,hash,canonical) VALUES('unknown',1,'bad',X'00')", "INSERT INTO career_blobs(blob_key,hash,canonical) VALUES('invalid/path','\(hashA)',X'00')", "INSERT INTO career_blobs(blob_key,hash,canonical) VALUES('empty','\(hashA)',X'')", "INSERT INTO account_heads(role,revision,hash,canonical) VALUES('predecessor',1.5,'\(hashA)',X'00')"] {
            do { try raw(missing, sql); throw ProbeError.deliberate } catch let error as NSError { try check(error.domain == "SQLiteRawTest", "Actual SQLite constraint rejected") }
        }
    }
    private static func coherentReaders() throws {
        let directory = try root(); defer { try? FileManager.default.removeItem(at: directory) }
        let first = try seed(directory), second = try open(directory)
        try first.withReadTransaction {
            try check(first.head(.current) == head(), "Read snapshot established")
            try rejects(.busy) { try second.withImmediateTransaction { try second.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)) } }
            try check(first.head(.current) == head(), "Read snapshot coherent after blocked commit")
        }
        try second.withImmediateTransaction { try second.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)) }
        try check(first.head(.current) == head(2), "Later explicit write visible after reader ends")
        try first.close(); try second.close()
    }
    private static func capacityAndLimits() throws {
        let directory = try root(); defer { try? FileManager.default.removeItem(at: directory) }
        let connection = try seed(directory)
        let maximum = SQLiteHead(role: .predecessor, revision: 9_007_199_254_740_991, hash: hashA, canonical: Data(repeating: 0, count: LocalSQLiteSchema.headLimit))
        try connection.withImmediateTransaction { try connection.insertHead(maximum) }
        try check(connection.head(.predecessor) == maximum, "Exact1MiB head / maximum supported revision")
        try connection.close()
        let fullRoot = try root(); defer { try? FileManager.default.removeItem(at: fullRoot) }
        let limited = try seed(fullRoot)
        try limited.constrainTemporaryDatabaseForFullTest()
        try rejects(.full) {
            try limited.withImmediateTransaction {
                try limited.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2))
                try limited.storeImmutable(SQLiteBlob(key: "full", hash: hashA, canonical: Data(repeating: 3, count: 2 * 1024 * 1024)))
            }
        }
        // SQLITE_FULL may auto-rollback the transaction; reopen must retain the original record.
        try limited.close()
        let reopened = try open(fullRoot)
        try check(reopened.head(.current) == head() && reopened.career("full") == nil, "Actual SQLITE_FULL rollback and fresh reopen")
        try reopened.close(); print("PASS real SQLITE_FULL with fixed synthetic32-page capacity; not physical disk exhaustion")
    }
    private static func launch(_ action: String, _ directory: URL, _ marker: String) throws -> Process {
        let process = Process(); process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); process.arguments = ["--child", action, directory.path, marker]
        process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.standardError; try process.run(); return process
    }
    private static func waitFor(_ path: URL, process: Process) throws {
        let deadline = Date().addingTimeInterval(8)
        while !FileManager.default.fileExists(atPath: path.path), process.isRunning, Date() < deadline { usleep(10_000) }
        try check(FileManager.default.fileExists(atPath: path.path), "Child reached named armed boundary")
    }
    private static func waitGate(_ root: URL) throws {
        let deadline = Date().addingTimeInterval(10)
        while !FileManager.default.fileExists(atPath: root.appendingPathComponent("gate").path), Date() < deadline { usleep(10_000) }
        guard Date() < deadline else { throw ProbeError.deliberate }
    }
    private static func child(_ arguments: [String]) throws {
        guard arguments.count == 5 else { throw ProbeError.deliberate }
        let action = arguments[2], directory = URL(fileURLWithPath: arguments[3]), marker = directory.appendingPathComponent(arguments[4])
        let connection = try open(directory)
        func ready() throws { try Data([1]).write(to: marker, options: .withoutOverwriting) }
        if action == "race" {
            try ready(); try waitGate(directory)
            do { try connection.withImmediateTransaction { try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)) }; exit(0) }
            catch LocalSQLiteFailure.staleRevision { exit(21) } catch LocalSQLiteFailure.busy { exit(22) }
        } else if action == "after-commit" {
            try connection.withImmediateTransaction { try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)) }
            try ready(); try waitGate(directory)
        } else {
            try connection.withImmediateTransaction {
                if action == "armed-write" {
                    let large = SQLiteBlob(key: "armed", hash: hashB, canonical: Data(repeating: 17, count: 24 * 1024 * 1024))
                    try ready(); try connection.storeImmutable(large)
                } else { try connection.replaceCurrent(expectedRevision: 1, expectedHash: hashA, with: head(2)); try ready() }
                try waitGate(directory)
            }
        }
    }
    private static func processes() throws {
        for action in ["before-commit", "armed-write", "after-commit"] {
            let directory = try root(); defer { try? FileManager.default.removeItem(at: directory) }
            let original = try seed(directory); try original.close()
            let process = try launch(action, directory, "ready")
            do { try waitFor(directory.appendingPathComponent("ready"), process: process) }
            catch { if process.isRunning { kill(process.processIdentifier, SIGKILL) }; process.waitUntilExit(); throw error }
            try check(kill(process.processIdentifier, SIGKILL) == 0, "Controlled synthetic child SIGKILL")
            process.waitUntilExit(); try check(process.terminationReason == .uncaughtSignal && process.terminationStatus == SIGKILL, "Observed SIGKILL exit")
            let reopened = try open(directory)
            try check(reopened.head(.current) == head(action == "after-commit" ? 2 : 1), "Crash atomic old/new head visibility")
            try check(reopened.career("armed") == nil, "Uncommitted armed write absent after recovery")
            try reopened.close(); print("PASS actual SIGKILL boundary: \(action)")
        }
        let directory = try root(); defer { try? FileManager.default.removeItem(at: directory) }
        let connection = try seed(directory); try connection.close()
        let a = try launch("race", directory, "ready-a"), b = try launch("race", directory, "ready-b")
        defer { for process in [a,b] where process.isRunning { kill(process.processIdentifier, SIGKILL); process.waitUntilExit() } }
        try waitFor(directory.appendingPathComponent("ready-a"), process: a); try waitFor(directory.appendingPathComponent("ready-b"), process: b)
        try Data([1]).write(to: directory.appendingPathComponent("gate")); a.waitUntilExit(); b.waitUntilExit()
        let exits = [a.terminationStatus,b.terminationStatus].sorted()
        try check(exits[0] == 0 && [21,22].contains(exits[1]), "Two processes: exactly one conditional CAS winner")
        let reopened = try open(directory); try check(reopened.head(.current) == head(2), "CAS winner persists once"); try reopened.close()
    }
    private static func runTests() throws {
        if CommandLine.arguments.dropFirst().first == "--child" { try child(CommandLine.arguments); return }
        try primitives(); try malformedDatabases(); try coherentReaders(); try capacityAndLimits(); try processes()
        print("PASS SQLite S1: \(checks) checks; real temporary databases, three SIGKILL windows and two-process CAS. No game-store/migration/device protection acceptance.")
    }
    static func main() {
        do { try runTests() } catch { fputs("FAIL SQLite S1: \(error)\n", stderr); exit(1) }
    }
}
