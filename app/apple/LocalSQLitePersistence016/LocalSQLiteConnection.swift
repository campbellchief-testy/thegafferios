import Foundation
import Darwin
import SQLite3

enum LocalSQLiteFailure: Error, Equatable {
    case invalidInput, busy, locked, io, full, corrupt, cannotOpen, protection, incompatibleSchema
    case readOnly, constraint, staleRevision, immutableCollision, closed, transactionState
    case sqlite(Int32)
}
enum SQLiteCreationPolicy: Equatable { case createNew, openExisting, readOnlyExisting }
enum SQLiteProtectionPolicy: Equatable { case complete, temporaryTestPOSIX }
enum SQLiteHeadRole: String { case current, predecessor }
struct SQLiteHead: Equatable { let role: SQLiteHeadRole; let revision: Int64; let hash: String; let canonical: Data }
struct SQLiteBlob: Equatable { let key: String; let hash: String; let canonical: Data }
struct SQLiteMetadata: Equatable {
    let accountKey, genesisID: String
    let importRevision: Int64?
    let importHash: String?
    let migrationComplete: Bool
}
struct SQLitePolicy: Equatable {
    let journalMode: String
    let synchronous, fullfsync, foreignKeys, tempStore, busyTimeout: Int64
    let libraryVersion: String
}

// Native internal primitive, deliberately unselected. No game/identity/account initializer.
final class LocalSQLiteConnection {
    private var db: OpaquePointer?
    private let lock = NSRecursiveLock()
    private var transactionIsWrite: Bool?
    private var poisoned = false
    private let readOnly: Bool
    private let protection: SQLiteProtectionPolicy
    let url: URL
    private(set) var policy: SQLitePolicy!
    private enum Value: Equatable { case integer(Int64), text(String), blob(Data), null }

    init(atTrustedURL url: URL, creationPolicy: SQLiteCreationPolicy, protection: SQLiteProtectionPolicy) throws {
        guard url.isFileURL, url.lastPathComponent == "game.sqlite",
              url.standardizedFileURL.path == url.resolvingSymlinksInPath().standardizedFileURL.path else { throw LocalSQLiteFailure.invalidInput }
        self.url = url
        self.protection = protection
        readOnly = creationPolicy == .readOnlyExisting
        let parent = url.deletingLastPathComponent()
        guard parent.path == (try Self.physicalPath(parent.path)) else { throw LocalSQLiteFailure.invalidInput }
        try Self.validatePath(parent, directory: true)
        let exists = FileManager.default.fileExists(atPath: url.path)
        if creationPolicy == .createNew { guard !exists else { throw LocalSQLiteFailure.cannotOpen } }
        else { guard exists else { throw LocalSQLiteFailure.cannotOpen }; try Self.validatePath(url, directory: false) }
        var flags = SQLITE_OPEN_FULLMUTEX | SQLITE_OPEN_PRIVATECACHE | SQLITE_OPEN_NOFOLLOW
        flags |= readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE
        if creationPolicy == .createNew { flags |= SQLITE_OPEN_CREATE }
        switch protection {
        case .complete:
            #if os(iOS)
            flags |= SQLITE_OPEN_FILEPROTECTION_COMPLETE
            _ = try Self.requireComplete(parent)
            guard try parent.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true else { throw LocalSQLiteFailure.protection }
            if exists { _ = try Self.requireComplete(url) }
            #else
            throw LocalSQLiteFailure.protection
            #endif
        case .temporaryTestPOSIX:
            #if os(iOS) && !(DEBUG && targetEnvironment(simulator))
            throw LocalSQLiteFailure.protection
            #endif
            // This policy is only for disposable test roots, never the installed profile.
            let temporary = try Self.physicalPath(NSTemporaryDirectory())
            guard parent.path.hasPrefix(temporary + "/"), parent.lastPathComponent.hasPrefix("gaffer-sqlite-") else { throw LocalSQLiteFailure.invalidInput }
        }
        let status = sqlite3_open_v2(url.path, &db, flags, nil)
        guard status == SQLITE_OK else { if let db { sqlite3_close_v2(db) }; db = nil; throw Self.failure(status) }
        do {
            // Private directory prevents access while mode/protection is verified, before schema bytes.
            if creationPolicy == .createNew { guard chmod(url.path, 0o600) == 0 else { throw LocalSQLiteFailure.cannotOpen } }
            try Self.validatePath(url, directory: false)
            #if os(iOS)
            if protection == .complete { guard try Self.requireComplete(url) == Self.requireComplete(parent) else { throw LocalSQLiteFailure.protection } }
            #endif
            guard sqlite3_extended_result_codes(db, 1) == SQLITE_OK,
                  sqlite3_busy_timeout(db, 100) == SQLITE_OK else { throw LocalSQLiteFailure.cannotOpen }
            policy = try configureAndReadBackPolicy()
            if creationPolicy == .createNew {
                try withImmediateTransaction {
                    for name in LocalSQLiteSchema.definitions.keys.sorted() { _ = try run(LocalSQLiteSchema.definitions[name]!) }
                    _ = try run("PRAGMA application_id=\(LocalSQLiteSchema.applicationID)")
                    _ = try run("PRAGMA user_version=1")
                }
            }
            try validateSchema()
        } catch { if let db { sqlite3_close_v2(db) }; db = nil; throw error }
    }

    deinit { if let db { sqlite3_close_v2(db) } }
    private func locked<T>(_ work: () throws -> T) rethrows -> T { lock.lock(); defer { lock.unlock() }; return try work() }
    private func usable() throws -> OpaquePointer {
        guard let db, !poisoned else { throw LocalSQLiteFailure.closed }; return db
    }
    func close() throws {
        try locked {
            guard transactionIsWrite == nil else { throw LocalSQLiteFailure.transactionState }
            guard let db else { return }
            let result = sqlite3_close(db); guard result == SQLITE_OK else { throw Self.failure(result) }; self.db = nil
        }
    }
    func configureAndReadBackPolicy() throws -> SQLitePolicy {
        try locked {
            guard transactionIsWrite == nil else { throw LocalSQLiteFailure.transactionState }
            // Never silently convert a foreign WAL database into our rollback format.
            guard try scalar("PRAGMA journal_mode") == .text("delete") else { throw LocalSQLiteFailure.incompatibleSchema }
            for sql in ["PRAGMA synchronous=EXTRA", "PRAGMA fullfsync=ON", "PRAGMA foreign_keys=ON", "PRAGMA temp_store=MEMORY"] { _ = try run(sql) }
            let value = SQLitePolicy(journalMode: "delete", synchronous: try integer("PRAGMA synchronous"), fullfsync: try integer("PRAGMA fullfsync"), foreignKeys: try integer("PRAGMA foreign_keys"), tempStore: try integer("PRAGMA temp_store"), busyTimeout: try integer("PRAGMA busy_timeout"), libraryVersion: String(cString: sqlite3_libversion()))
            guard value.synchronous == 3, value.fullfsync == 1, value.foreignKeys == 1, value.tempStore == 2, value.busyTimeout == 100 else { throw LocalSQLiteFailure.incompatibleSchema }
            return value
        }
    }
    private func validateSchema() throws {
        guard try integer("PRAGMA application_id") == LocalSQLiteSchema.applicationID,
              try integer("PRAGMA user_version") == LocalSQLiteSchema.version else { throw LocalSQLiteFailure.incompatibleSchema }
        let rows = try run("SELECT name,sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' ORDER BY name")
        guard rows.count == LocalSQLiteSchema.definitions.count else { throw LocalSQLiteFailure.incompatibleSchema }
        for row in rows {
            guard row.count == 2, case let .text(name) = row[0], case let .text(sql) = row[1], LocalSQLiteSchema.definitions[name] == sql else { throw LocalSQLiteFailure.incompatibleSchema }
        }
        guard try scalar("PRAGMA quick_check") == .text("ok") else { throw LocalSQLiteFailure.corrupt }
    }
    func withImmediateTransaction<T>(_ work: () throws -> T) throws -> T { try transaction(write: true, work) }
    func withReadTransaction<T>(_ work: () throws -> T) throws -> T { try transaction(write: false, work) }
    private func transaction<T>(write: Bool, _ work: () throws -> T) throws -> T {
        try locked {
            _ = try usable()
            guard transactionIsWrite == nil else { throw LocalSQLiteFailure.transactionState }
            if write && readOnly { throw LocalSQLiteFailure.readOnly }
            _ = try run(write ? "BEGIN IMMEDIATE" : "BEGIN")
            transactionIsWrite = write
            do {
                let result = try work(); _ = try run("COMMIT"); transactionIsWrite = nil; return result
            } catch {
                if (try? run("ROLLBACK")) == nil { poisoned = true }
                transactionIsWrite = nil; throw error
            }
        }
    }
    private func requireWrite() throws { guard transactionIsWrite == true else { throw LocalSQLiteFailure.transactionState } }
    func insertMetadata(accountKey: String, genesisID: String, importRevision: Int64? = nil, importHash: String? = nil, migrationComplete: Bool = false) throws {
        try locked {
            try requireWrite()
            guard Self.hash(accountKey), UUID(uuidString: genesisID)?.uuidString.lowercased() == genesisID,
                  (importRevision == nil) == (importHash == nil), importHash.map(Self.hash) ?? true else { throw LocalSQLiteFailure.invalidInput }
            _ = try run("INSERT INTO store_meta(singleton,account_key,genesis_id,import_revision,import_hash,migration_complete) VALUES(1,?,?,?,?,?)", [.text(accountKey), .text(genesisID), importRevision.map(Value.integer) ?? .null, importHash.map(Value.text) ?? .null, .integer(migrationComplete ? 1 : 0)])
        }
    }
    func metadata() throws -> SQLiteMetadata? {
        try locked {
            let rows = try run("SELECT account_key,genesis_id,import_revision,import_hash,migration_complete FROM store_meta WHERE singleton=1")
            guard let row = rows.first else { return nil }
            guard rows.count == 1, row.count == 5, case let .text(key) = row[0], case let .text(genesis) = row[1], case let .integer(complete) = row[4], [0,1].contains(complete) else { throw LocalSQLiteFailure.corrupt }
            let revision: Int64?, hash: String?
            switch row[2] { case .null: revision = nil; case let .integer(v): revision = v; default: throw LocalSQLiteFailure.corrupt }
            switch row[3] { case .null: hash = nil; case let .text(v): hash = v; default: throw LocalSQLiteFailure.corrupt }
            return SQLiteMetadata(accountKey: key, genesisID: genesis, importRevision: revision, importHash: hash, migrationComplete: complete == 1)
        }
    }
    #if GAFFER_SQLITE_S1_TESTING
    // Architect-approved fixed capacity seam, absent from normal/probe compilation.
    func constrainTemporaryDatabaseForFullTest() throws {
        try locked {
            guard protection == .temporaryTestPOSIX, !readOnly, transactionIsWrite == nil,
                  url.deletingLastPathComponent().lastPathComponent.hasPrefix("gaffer-sqlite-") else { throw LocalSQLiteFailure.invalidInput }
            guard try integer("PRAGMA max_page_count=32") == 32,
                  try integer("PRAGMA max_page_count") == 32 else { throw LocalSQLiteFailure.incompatibleSchema }
        }
    }
    #endif
    func insertHead(_ head: SQLiteHead) throws {
        try locked { try requireWrite(); try validate(head); _ = try run("INSERT INTO account_heads(role,revision,hash,canonical) VALUES(?,?,?,?)", [.text(head.role.rawValue), .integer(head.revision), .text(head.hash), .blob(head.canonical)]) }
    }
    func replaceCurrent(expectedRevision: Int64, expectedHash: String, with head: SQLiteHead) throws {
        try locked {
            try requireWrite(); try validate(head)
            guard head.role == .current, expectedRevision > 0, expectedRevision < 9_007_199_254_740_991, Self.hash(expectedHash), head.revision == expectedRevision + 1 else { throw LocalSQLiteFailure.invalidInput }
            _ = try run("UPDATE account_heads SET revision=?,hash=?,canonical=? WHERE role='current' AND revision=? AND hash=?", [.integer(head.revision), .text(head.hash), .blob(head.canonical), .integer(expectedRevision), .text(expectedHash)])
            guard sqlite3_changes(try usable()) == 1 else { throw LocalSQLiteFailure.staleRevision }
        }
    }
    func head(_ role: SQLiteHeadRole) throws -> SQLiteHead? {
        try locked {
            let rows = try run("SELECT revision,hash,canonical FROM account_heads WHERE role=?", [.text(role.rawValue)], blobLimit: LocalSQLiteSchema.headLimit)
            guard let row = rows.first else { return nil }
            guard rows.count == 1, row.count == 3, case let .integer(revision) = row[0], case let .text(hash) = row[1], case let .blob(data) = row[2] else { throw LocalSQLiteFailure.corrupt }
            let value = SQLiteHead(role: role, revision: revision, hash: hash, canonical: data); try validate(value); return value
        }
    }
    func storeImmutable(_ blob: SQLiteBlob) throws {
        try locked {
            try requireWrite(); try validate(blob)
            if let old = try career(blob.key) { guard old == blob else { throw LocalSQLiteFailure.immutableCollision }; return }
            _ = try run("INSERT INTO career_blobs(blob_key,hash,canonical) VALUES(?,?,?)", [.text(blob.key), .text(blob.hash), .blob(blob.canonical)])
        }
    }
    func career(_ key: String) throws -> SQLiteBlob? {
        try locked {
            guard Self.key(key) else { throw LocalSQLiteFailure.invalidInput }
            let rows = try run("SELECT hash,canonical FROM career_blobs WHERE blob_key=?", [.text(key)], blobLimit: LocalSQLiteSchema.blobLimit)
            guard let row = rows.first else { return nil }
            guard rows.count == 1, row.count == 2, case let .text(hash) = row[0], case let .blob(data) = row[1] else { throw LocalSQLiteFailure.corrupt }
            let value = SQLiteBlob(key: key, hash: hash, canonical: data); try validate(value); return value
        }
    }
    private func validate(_ head: SQLiteHead) throws {
        guard head.revision > 0, head.revision <= 9_007_199_254_740_991, Self.hash(head.hash), !head.canonical.isEmpty, head.canonical.count <= LocalSQLiteSchema.headLimit else { throw LocalSQLiteFailure.invalidInput }
    }
    private func validate(_ blob: SQLiteBlob) throws {
        guard Self.key(blob.key), Self.hash(blob.hash), !blob.canonical.isEmpty, blob.canonical.count <= LocalSQLiteSchema.blobLimit else { throw LocalSQLiteFailure.invalidInput }
    }
    private static func hash(_ value: String) -> Bool { value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) } }
    private static func key(_ value: String) -> Bool { !value.isEmpty && value.utf8.count <= 160 && value.utf8.allSatisfy { (48...57).contains($0) || (97...122).contains($0) || $0 == 45 } }
    private func scalar(_ sql: String) throws -> Value { let rows = try run(sql); guard rows.count == 1, rows[0].count == 1 else { throw LocalSQLiteFailure.corrupt }; return rows[0][0] }
    private func integer(_ sql: String) throws -> Int64 { guard case let .integer(value) = try scalar(sql) else { throw LocalSQLiteFailure.corrupt }; return value }
    // All SQL originates in fixed module statements/schema, never a public query API.
    private func run(_ sql: String, _ bindings: [Value] = [], blobLimit: Int = LocalSQLiteSchema.blobLimit) throws -> [[Value]] {
        let db = try usable(); var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        guard prepared == SQLITE_OK, let statement else { if let statement { sqlite3_finalize(statement) }; throw Self.failure(prepared) }
        defer { sqlite3_finalize(statement) }
        guard Int(sqlite3_bind_parameter_count(statement)) == bindings.count else { throw LocalSQLiteFailure.invalidInput }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (offset, value) in bindings.enumerated() {
            let index = Int32(offset + 1), status: Int32
            switch value {
            case let .integer(v): status = sqlite3_bind_int64(statement, index, v)
            case .null: status = sqlite3_bind_null(statement, index)
            case let .text(v):
                guard v.utf8.count <= 4096 else { throw LocalSQLiteFailure.invalidInput }
                status = v.withCString { sqlite3_bind_text(statement, index, $0, Int32(v.utf8.count), transient) }
            case let .blob(v):
                guard !v.isEmpty, v.count <= LocalSQLiteSchema.blobLimit else { throw LocalSQLiteFailure.invalidInput }
                status = v.withUnsafeBytes { sqlite3_bind_blob(statement, index, $0.baseAddress, Int32($0.count), transient) }
            }
            guard status == SQLITE_OK else { throw Self.failure(status) }
        }
        var rows: [[Value]] = []
        while true {
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE { return rows }
            guard result == SQLITE_ROW else { throw Self.failure(result) }
            guard rows.count < 16 else { throw LocalSQLiteFailure.corrupt }
            var row: [Value] = []
            for column in 0..<sqlite3_column_count(statement) {
                switch sqlite3_column_type(statement, column) {
                case SQLITE_NULL: row.append(.null)
                case SQLITE_INTEGER: row.append(.integer(sqlite3_column_int64(statement, column)))
                case SQLITE_BLOB:
                    let count = Int(sqlite3_column_bytes(statement, column))
                    guard count > 0, count <= blobLimit, let pointer = sqlite3_column_blob(statement, column) else { throw LocalSQLiteFailure.corrupt }
                    row.append(.blob(Data(bytes: pointer, count: count)))
                case SQLITE_TEXT:
                    let count = Int(sqlite3_column_bytes(statement, column))
                    guard count <= 4096, let pointer = sqlite3_column_text(statement, column), let text = String(bytes: UnsafeBufferPointer(start: pointer, count: count), encoding: .utf8) else { throw LocalSQLiteFailure.corrupt }
                    row.append(.text(text))
                default: throw LocalSQLiteFailure.corrupt // No implicit float/text/integer coercion.
                }
            }
            rows.append(row)
        }
    }
    private static func physicalPath(_ path: String) throws -> String {
        guard let pointer = Darwin.realpath(path, nil) else { throw LocalSQLiteFailure.cannotOpen }
        defer { free(pointer) }; return String(cString: pointer)
    }
    private static func validatePath(_ url: URL, directory: Bool) throws {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_uid == getuid(), info.st_mode & 0o077 == 0,
              info.st_mode & S_IFMT == (directory ? S_IFDIR : S_IFREG) else { throw LocalSQLiteFailure.cannotOpen }
    }
    #if os(iOS)
    private static func requireComplete(_ url: URL) throws -> Int32 {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let actual = (attributes[.protectionKey] as? FileProtectionType)?.rawValue ?? attributes[.protectionKey] as? String
        guard actual == FileProtectionType.complete.rawValue else { throw LocalSQLiteFailure.protection }
        let fd = Darwin.open(url.path, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else { throw LocalSQLiteFailure.protection }; defer { Darwin.close(fd) }
        let protection = fcntl(fd, F_GETPROTECTIONCLASS)
        guard protection >= 0 else { throw LocalSQLiteFailure.protection }; return protection
    }
    #endif
    private static func failure(_ code: Int32) -> LocalSQLiteFailure {
        switch code & 0xff {
        case SQLITE_BUSY: return .busy
        case SQLITE_LOCKED: return .locked
        case SQLITE_IOERR: return .io
        case SQLITE_FULL: return .full
        case SQLITE_CORRUPT, SQLITE_NOTADB: return .corrupt
        case SQLITE_CANTOPEN, SQLITE_PERM, SQLITE_AUTH: return .cannotOpen
        case SQLITE_READONLY: return .readOnly
        case SQLITE_CONSTRAINT: return .constraint
        default: return .sqlite(code)
        }
    }
}
