import Foundation
import Darwin
import SQLite3

enum LocalSQLiteFailure: Error, Equatable {
    case invalidInput, busy, locked, io, full, corrupt, cannotOpen, protection, incompatibleSchema
    case readOnly, constraint, staleRevision, immutableCollision, closed, transactionState
    case sqlite(Int32)
}
#if GAFFER_SQLITE_S2_TESTING
enum SQLiteRecoverySyncPoint {case beforeMainSync,afterMainSync,afterDirectorySync}
#endif
enum SQLiteCreationPolicy: Equatable { case createNew, openExisting, readOnlyExisting }
enum SQLiteProtectionPolicy: Equatable { case complete, temporaryTestPOSIX }
enum SQLiteHeadRole: String { case current, predecessor }
struct SQLiteHead: Equatable { let role: SQLiteHeadRole; let revision: Int64; let hash: String; let canonical: Data }
struct SQLiteBlobInventory: Equatable { let key:String; let hash:String; let byteCount:Int64 }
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
    #if GAFFER_SQLITE_S2_TESTING
    // Native test-only phase injection; no alternate VFS/opcode/path/result and no normal build seam.
    var recoveryFaultForTesting:((SQLiteRecoverySyncPoint)throws->Void)?
    #endif
    private let readOnly: Bool
    private let protection: SQLiteProtectionPolicy
    let url: URL
    private(set) var policy: SQLitePolicy!
    private enum Value: Equatable { case integer(Int64), text(String), blob(Data), null }

    init(atTrustedURL url: URL, creationPolicy: SQLiteCreationPolicy, protection: SQLiteProtectionPolicy) throws {
        guard url.isFileURL, url.lastPathComponent == "game.sqlite" else { throw LocalSQLiteFailure.invalidInput }
        // Preserve the caller's actual physical path: Foundation standardization can abbreviate /private/var.
        // The POSIX-realpath parent + lstat final component + OPEN_NOFOLLOW below are authoritative.
        self.url = url
        self.protection = protection
        readOnly = creationPolicy == .readOnlyExisting
        let parent = url.deletingLastPathComponent()
        guard parent.path == (try Self.physicalPath(parent.path)) else { throw LocalSQLiteFailure.invalidInput }
        try Self.validatePath(parent, directory: true)
        var existingInfo=stat()
        let existingStatus=lstat(url.path,&existingInfo)
        guard existingStatus==0 || errno==ENOENT else{throw LocalSQLiteFailure.cannotOpen}
        let exists=existingStatus==0
        if exists && existingInfo.st_mode & S_IFMT == S_IFLNK { throw LocalSQLiteFailure.invalidInput }
        if creationPolicy == .createNew { guard !exists else { throw LocalSQLiteFailure.cannotOpen } }
        else { guard exists else { throw LocalSQLiteFailure.cannotOpen }; try Self.validatePath(url, directory: false) }
        var flags = SQLITE_OPEN_FULLMUTEX | SQLITE_OPEN_PRIVATECACHE | SQLITE_OPEN_NOFOLLOW
        flags |= readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE
        if creationPolicy == .createNew { flags |= SQLITE_OPEN_CREATE }
        switch protection {
        case .complete:
            #if os(iOS)
            flags |= SQLITE_OPEN_FILEPROTECTION_COMPLETE
            let expectedClass = try Self.requireCompleteDirectory(parent)
            guard try parent.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true else { throw LocalSQLiteFailure.protection }
            if exists { _ = try Self.pathProtectionMetadata(atTrustedFile:url,expectedDirectoryClass:expectedClass) }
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
            if protection == .complete {
                try requireUnmovedMain()
                _ = try Self.pathProtectionMetadata(atTrustedFile:url,expectedDirectoryClass:Self.requireCompleteDirectory(parent))
                try requireUnmovedMain()
            }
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
    /// Fixed public VFS identity query only; also used by the test probe around path metadata.
    func requireUnmovedMain() throws {
        try locked {
            var moved:Int32=0
            let code=sqlite3_file_control(try usable(),"main",SQLITE_FCNTL_HAS_MOVED,&moved)
            guard code==SQLITE_OK else{throw Self.failure(code)}
            guard moved==0 else{throw LocalSQLiteFailure.corrupt}
        }
    }
    /// Fixed interrupted-commit durability barrier. Caller holds namespace flock and actual SQL read snapshot.
    func synchronizeRecoveryHead(expected:SQLiteHead) throws {
        try locked {
            guard transactionIsWrite == false,!readOnly,policy.journalMode=="delete",policy.synchronous==3,policy.fullfsync==1 else{throw LocalSQLiteFailure.transactionState}
            guard expected.role == .current,try head(.current)==expected else{throw LocalSQLiteFailure.staleRevision}
            let parent=url.deletingLastPathComponent()
            guard parent.path == (try Self.physicalPath(parent.path)) else{throw LocalSQLiteFailure.protection}
            try Self.validatePath(parent,directory:true);try Self.validatePath(url,directory:false)
            #if os(iOS)
            if protection == .complete {
                // Direct public getattrlist path metadata; only directory descriptors may be opened.
                _ = try Self.pathProtectionMetadata(atTrustedFile:url,expectedDirectoryClass:Self.requireCompleteDirectory(parent))
                guard try parent.resourceValues(forKeys:[.isExcludedFromBackupKey]).isExcludedFromBackup==true else{throw LocalSQLiteFailure.protection}
            }
            #endif
            for suffix in ["-journal","-wal","-shm"] {
                var info=stat()
                if lstat((url.path+suffix),&info)==0{throw LocalSQLiteFailure.io}
                guard errno==ENOENT else{throw LocalSQLiteFailure.protection}
            }
            var pathInfo=stat();guard lstat(parent.path,&pathInfo)==0 else{throw LocalSQLiteFailure.protection}
            let directory=Darwin.open(parent.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC)
            guard directory>=0 else{throw LocalSQLiteFailure.io};defer{Darwin.close(directory)}
            var actual=stat();guard fstat(directory,&actual)==0,actual.st_dev==pathInfo.st_dev,actual.st_ino==pathInfo.st_ino,actual.st_uid==getuid(),actual.st_mode&S_IFMT==S_IFDIR,actual.st_mode&0o077==0 else{throw LocalSQLiteFailure.protection}
            let handle=try usable(),mutex=sqlite3_db_mutex(handle)
            sqlite3_mutex_enter(mutex);defer{sqlite3_mutex_leave(mutex)}
            try requireUnmovedMain()
            var mainFile:UnsafeMutablePointer<sqlite3_file>?
            let code=withUnsafeMutablePointer(to:&mainFile){sqlite3_file_control(handle,"main",SQLITE_FCNTL_FILE_POINTER,UnsafeMutableRawPointer($0))}
            guard code==SQLITE_OK else{throw Self.failure(code)}
            guard let file=mainFile,let methods=file.pointee.pMethods,let sync=methods.pointee.xSync else{throw LocalSQLiteFailure.io}
            #if GAFFER_SQLITE_S2_TESTING
            try recoveryFaultForTesting?(.beforeMainSync)
            #endif
            let synced=sync(file,SQLITE_SYNC_FULL)
            guard synced==SQLITE_OK else{throw Self.failure(synced)}
            #if GAFFER_SQLITE_S2_TESTING
            try recoveryFaultForTesting?(.afterMainSync)
            #endif
            guard fsync(directory)==0 else{throw LocalSQLiteFailure.io}
            #if GAFFER_SQLITE_S2_TESTING
            try recoveryFaultForTesting?(.afterDirectorySync)
            #endif
            var after=stat();guard lstat(parent.path,&after)==0,after.st_dev==actual.st_dev,after.st_ino==actual.st_ino else{throw LocalSQLiteFailure.protection}
            try requireUnmovedMain()
            #if os(iOS)
            if protection == .complete{_ = try Self.pathProtectionMetadata(atTrustedFile:url,expectedDirectoryClass:Self.requireCompleteDirectory(parent))}
            #endif
            guard try head(.current)==expected else{throw LocalSQLiteFailure.staleRevision}
        }
    }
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
    /// S2 fixed operation: actual predecessor rotation and exact current CAS are one transaction.
    func advanceHead(expectedRevision:Int64,expectedHash:String,expectedCanonical:Data,next:SQLiteHead) throws {
        try locked {
            try requireWrite();try validate(next)
            guard next.role == .current,expectedRevision>0,expectedRevision<9_007_199_254_740_991,next.revision==expectedRevision+1,Self.hash(expectedHash),!expectedCanonical.isEmpty,expectedCanonical.count<=LocalSQLiteSchema.headLimit else{throw LocalSQLiteFailure.invalidInput}
            guard let old=try head(.current),old.revision==expectedRevision,old.hash==expectedHash,old.canonical==expectedCanonical else{throw LocalSQLiteFailure.staleRevision}
            _ = try run("INSERT INTO account_heads(role,revision,hash,canonical) VALUES('predecessor',?,?,?) ON CONFLICT(role) DO UPDATE SET revision=excluded.revision,hash=excluded.hash,canonical=excluded.canonical",[.integer(old.revision),.text(old.hash),.blob(old.canonical)])
            _ = try run("UPDATE account_heads SET revision=?,hash=?,canonical=? WHERE role='current' AND revision=? AND hash=? AND canonical=?",[.integer(next.revision),.text(next.hash),.blob(next.canonical),.integer(expectedRevision),.text(expectedHash),.blob(expectedCanonical)])
            guard sqlite3_changes(try usable())==1 else{throw LocalSQLiteFailure.staleRevision}
        }
    }
    /// No generic query surface: validate FK consistency and count all three fixed semantic tables.
    func isLogicallyEmptyAndForeignKeysValid() throws -> Bool {
        try locked {
            guard transactionIsWrite != nil else{throw LocalSQLiteFailure.transactionState}
            guard try run("PRAGMA foreign_key_check").isEmpty else{throw LocalSQLiteFailure.corrupt}
            let rows=try run("SELECT (SELECT COUNT(*) FROM store_meta),(SELECT COUNT(*) FROM account_heads),(SELECT COUNT(*) FROM career_blobs)")
            guard rows.count==1,rows[0].count==3 else{throw LocalSQLiteFailure.corrupt}
            var empty=true
            for value in rows[0]{guard case let .integer(n)=value,n>=0 else{throw LocalSQLiteFailure.corrupt};if n != 0{empty=false}}
            return empty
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
    /// Fixed page of harmless inventory metadata. No caller SQL, offset, page size or blob payload.
    func inventory(afterKey:String? = nil)throws->[SQLiteBlobInventory] {
        try locked {
            if let afterKey {guard Self.key(afterKey)else{throw LocalSQLiteFailure.invalidInput}}
            let rows=try run("SELECT blob_key,hash,length(canonical) FROM career_blobs WHERE blob_key>? ORDER BY blob_key COLLATE BINARY LIMIT 16",[.text(afterKey ?? "")])
            return try rows.map { row in
                guard row.count==3,case let .text(key)=row[0],case let .text(hash)=row[1],case let .integer(bytes)=row[2],Self.key(key),Self.hash(hash),bytes>0,bytes<=Int64(LocalSQLiteSchema.blobLimit)else{throw LocalSQLiteFailure.corrupt}
                return SQLiteBlobInventory(key:key,hash:hash,byteCount:bytes)
            }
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
    /// Fixed exact native prefix only. No caller SQL, LIKE pattern or arbitrary key deletion surface.
    private static func deletionPrefix(_ careerID:String)throws->String {
        guard careerID.utf8.count == 36,UUID(uuidString:careerID)?.uuidString.lowercased() == careerID else{throw LocalSQLiteFailure.invalidInput}
        return "career-"+careerID+"-"
    }
    func countCareerBlobs(careerID:String)throws->Int64 {
        try locked {
            let prefix=try Self.deletionPrefix(careerID)
            let rows=try run("SELECT COUNT(*) FROM career_blobs WHERE substr(blob_key,1,44)=?",[.text(prefix)])
            guard rows.count == 1,rows[0].count == 1,case let .integer(count)=rows[0][0],count>=0 else{throw LocalSQLiteFailure.corrupt}
            return count
        }
    }
    /// Requires the caller's actual immediate transaction; head rotation and this purge commit or roll back together.
    @discardableResult func purgeCareerBlobs(careerID:String)throws->Int64 {
        try locked {
            try requireWrite();let prefix=try Self.deletionPrefix(careerID),before=try countCareerBlobs(careerID:careerID)
            _=try run("DELETE FROM career_blobs WHERE substr(blob_key,1,44)=?",[.text(prefix)])
            let removed=try integer("SELECT changes()")
            guard removed == before,try countCareerBlobs(careerID:careerID) == 0 else{throw LocalSQLiteFailure.corrupt}
            return removed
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
    struct PathProtectionMetadata:Equatable {let device:dev_t;let fileID:UInt64;let protectionClass:UInt32}
    static var protectionAttributeMask:UInt32 {UInt32(ATTR_CMN_RETURNED_ATTRS)|UInt32(ATTR_CMN_DEVID)|UInt32(ATTR_CMN_FILEID)|UInt32(ATTR_CMN_DATA_PROTECT_FLAGS)}
    static var protectionAttributeBufferSize:Int {MemoryLayout<UInt32>.size+MemoryLayout<attribute_set_t>.size+MemoryLayout<dev_t>.size+MemoryLayout<UInt64>.size+MemoryLayout<UInt32>.size}
    /// Fixed documented four-byte-packed public getattrlist result, not native Swift struct alignment.
    static func decodeProtectionMetadata(_ data:Data) throws -> PathProtectionMetadata {
        let size=protectionAttributeBufferSize
        guard size<=128,MemoryLayout<attribute_set_t>.size==5*MemoryLayout<attrgroup_t>.size,data.count==size else{throw LocalSQLiteFailure.protection}
        guard MemoryLayout<dev_t>.size==MemoryLayout<UInt32>.size else{throw LocalSQLiteFailure.protection}
        var offset=0
        func read32() throws -> UInt32 {
            let width=MemoryLayout<UInt32>.size;guard offset<=data.count-width else{throw LocalSQLiteFailure.protection}
            let value=data.withUnsafeBytes{$0.loadUnaligned(fromByteOffset:offset,as:UInt32.self)};offset += width;return value
        }
        func read64() throws -> UInt64 {
            let width=MemoryLayout<UInt64>.size;guard offset<=data.count-width else{throw LocalSQLiteFailure.protection}
            let value=data.withUnsafeBytes{$0.loadUnaligned(fromByteOffset:offset,as:UInt64.self)};offset += width;return value
        }
        guard try read32()==UInt32(size),try read32()==protectionAttributeMask else{throw LocalSQLiteFailure.protection}
        for _ in 0..<4 {guard try read32()==0 else{throw LocalSQLiteFailure.protection}}
        let device=dev_t(bitPattern:try read32()),fileID=try read64(),protectionClass=try read32()
        guard offset==size,protectionClass != 0 else{throw LocalSQLiteFailure.protection}
        return PathProtectionMetadata(device:device,fileID:fileID,protectionClass:protectionClass)
    }
    /// Only the two fixed SQLite files; never opens/closes a DB/journal descriptor, even at connection init.
    static func pathProtectionMetadata(atTrustedFile url:URL,expectedDirectoryClass:Int32) throws -> PathProtectionMetadata {
        guard url.isFileURL,["game.sqlite","game.sqlite-journal"].contains(url.lastPathComponent),expectedDirectoryClass>0 else{throw LocalSQLiteFailure.protection}
        let parent=url.deletingLastPathComponent()
        guard parent.path == (try physicalPath(parent.path)) else{throw LocalSQLiteFailure.protection}
        try validatePath(parent,directory:true)
        var before=stat();guard lstat(url.path,&before)==0,before.st_uid==getuid(),before.st_mode&S_IFMT==S_IFREG,before.st_mode&0o077==0 else{throw LocalSQLiteFailure.protection}
        var request=attrlist();request.bitmapcount=UInt16(ATTR_BIT_MAP_COUNT);request.commonattr=protectionAttributeMask
        var bytes=Data(count:protectionAttributeBufferSize)
        let result=bytes.withUnsafeMutableBytes{buffer in getattrlist(url.path,&request,buffer.baseAddress,buffer.count,UInt32(FSOPT_NOFOLLOW))}
        guard result==0 else{throw LocalSQLiteFailure.protection}
        let metadata=try decodeProtectionMetadata(bytes)
        var after=stat();guard lstat(url.path,&after)==0 else{throw LocalSQLiteFailure.protection}
        try requireProtectionIdentity(metadata,before:before,after:after,expectedDirectoryClass:expectedDirectoryClass)
        return metadata
    }
    /// Pure fixed validation used by the real syscall helper; returns no authority/capture/factory token.
    static func requireProtectionIdentity(_ metadata:PathProtectionMetadata,before:stat,after:stat,expectedDirectoryClass:Int32) throws {
        guard expectedDirectoryClass>0,before.st_uid==getuid(),before.st_mode&S_IFMT==S_IFREG,before.st_mode&0o077==0,
              after.st_uid==before.st_uid,after.st_mode==before.st_mode,after.st_dev==before.st_dev,after.st_ino==before.st_ino,
              metadata.device==before.st_dev,metadata.fileID==UInt64(before.st_ino),metadata.protectionClass==UInt32(expectedDirectoryClass) else{throw LocalSQLiteFailure.protection}
    }
    #if os(iOS)
    /// Named Complete policy is verified using ONLY a directory FD (a different inode from SQLite files).
    static func requireCompleteDirectory(_ url:URL) throws -> Int32 {
        try validatePath(url,directory:true)
        guard url.path == (try physicalPath(url.path)) else{throw LocalSQLiteFailure.protection}
        let attributes=try FileManager.default.attributesOfItem(atPath:url.path)
        let actual=(attributes[.protectionKey] as? FileProtectionType)?.rawValue ?? attributes[.protectionKey] as? String
        guard actual==FileProtectionType.complete.rawValue else{throw LocalSQLiteFailure.protection}
        var before=stat();guard lstat(url.path,&before)==0 else{throw LocalSQLiteFailure.protection}
        let fd=Darwin.open(url.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC)
        guard fd>=0 else{throw LocalSQLiteFailure.protection};defer{Darwin.close(fd)}
        var opened=stat();guard fstat(fd,&opened)==0,opened.st_mode&S_IFMT==S_IFDIR,opened.st_dev==before.st_dev,opened.st_ino==before.st_ino else{throw LocalSQLiteFailure.protection}
        let protection=fcntl(fd,F_GETPROTECTIONCLASS)
        guard protection>0 else{throw LocalSQLiteFailure.protection};return protection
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
