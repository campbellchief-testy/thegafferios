import Foundation
import Security
import Darwin

/// Syntax values only; neither construction nor a pointer digest proves a verified import.
public enum LocalAccountOrigin:String {case file, switchingToSQLite = "switching-to-sqlite", sqlite, nativeSQLite = "native-sqlite"}
public struct LocalSQLiteOriginAnchor:Equatable {
    public let revision:Int64
    public let headHash:String
    public let pointerSHA256:String
    public init(revision:Int64,headHash:String,pointerSHA256:String)throws {
        guard revision>0,revision<=LocalStoreCodec.maximumRevision,LocalStoreCodec.isHash(headHash),LocalStoreCodec.isHash(pointerSHA256)else{throw LocalStoreFailure.claimUnavailable}
        self.revision=revision;self.headHash=headHash;self.pointerSHA256=pointerSHA256
    }
    func pointerBytes(accountKey:String,genesisID:String)throws->Data {
        try LocalStoreCodec.wrap(.object(["schema_version":.integer(1),"format":.string("sqlite-v1"),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"source_revision":.integer(revision),"source_head_hash":.string(headHash)]),maximumBytes:4096)
    }
}

public struct LocalAccountClaim: Equatable {
    public enum Phase: String { case initializing, ready }
    public let accountKey: String, genesisID: String
    public let phase: Phase
    public let revision: Int64
    public let headHash: String?
    public let origin:LocalAccountOrigin
    public let sqliteAnchor:LocalSQLiteOriginAnchor?
    public init(accountKey: String, genesisID: String, phase: Phase, revision: Int64, headHash: String?,origin:LocalAccountOrigin = .file,sqliteAnchor:LocalSQLiteOriginAnchor? = nil) throws {
        guard LocalStoreCodec.isHash(accountKey), LocalStoreCodec.isID(genesisID), revision >= 0, revision <= LocalStoreCodec.maximumRevision,
              (phase == .initializing && revision == 0 && headHash == nil) || (phase == .ready && revision > 0 && headHash.map(LocalStoreCodec.isHash) == true) else { throw LocalStoreFailure.claimUnavailable }
        if origin == .file || origin == .nativeSQLite {guard sqliteAnchor == nil else{throw LocalStoreFailure.claimUnavailable}}
        else {
            guard phase == .ready,let anchor=sqliteAnchor,revision>=anchor.revision,
                  (revision != anchor.revision || headHash == anchor.headHash),
                  origin != .switchingToSQLite || revision == anchor.revision else{throw LocalStoreFailure.claimUnavailable}
            guard GameDataBundle.hash(try anchor.pointerBytes(accountKey:accountKey,genesisID:genesisID)) == anchor.pointerSHA256 else{throw LocalStoreFailure.claimUnavailable}
        }
        self.origin=origin;self.sqliteAnchor=sqliteAnchor
        self.accountKey = accountKey; self.genesisID = genesisID; self.phase = phase; self.revision = revision; self.headHash = headHash
    }
    var json: LocalJSONValue {
        var d:[String:LocalJSONValue] = ["schema_version":.integer(1),"account_key":.string(accountKey),"genesis_id":.string(genesisID),"phase":.string(phase.rawValue),"revision":.integer(revision),"head_hash":headHash.map(LocalJSONValue.string) ?? .null]
        if origin == .nativeSQLite {d["schema_version"] = .integer(2);d["origin"] = .string(origin.rawValue)}
        if let anchor=sqliteAnchor {
            d["schema_version"] = .integer(2);d["origin"] = .string(origin.rawValue)
            d["import_revision"] = .integer(anchor.revision);d["import_head_hash"] = .string(anchor.headHash);d["pointer_sha256"] = .string(anchor.pointerSHA256)
        }
        return .object(d)
    }
    init(data: Data) throws {
        let value=try LocalJSONValue.decode(data,maximumBytes:4096)
        let oldKeys:Set<String>=["schema_version","account_key","genesis_id","phase","revision","head_hash"]
        let schema=value["schema_version"]
        guard schema == .integer(1) || schema == .integer(2)else{throw LocalStoreFailure.claimUnavailable}
        let native=value["origin"] == .string(LocalAccountOrigin.nativeSQLite.rawValue)
        let d=try LocalStoreCodec.object(value,keys:schema == .integer(1) ? oldKeys:(native ? oldKeys.union(["origin"]):oldKeys.union(["origin","import_revision","import_head_hash","pointer_sha256"])))
        guard let phase=Phase(rawValue:try LocalStoreCodec.string(d,"phase")),d["head_hash"] == .null || d["head_hash"]?.string != nil else{throw LocalStoreFailure.claimUnavailable}
        let origin:LocalAccountOrigin,anchor:LocalSQLiteOriginAnchor?
        if schema == .integer(1){origin = .file;anchor=nil}
        else {
            guard let parsed=LocalAccountOrigin(rawValue:try LocalStoreCodec.string(d,"origin")),parsed != .file else{throw LocalStoreFailure.claimUnavailable}
            origin=parsed
            if parsed == .nativeSQLite {anchor=nil}
            else{anchor=try LocalSQLiteOriginAnchor(revision:LocalStoreCodec.integer(d,"import_revision",minimum:1),headHash:LocalStoreCodec.string(d,"import_head_hash"),pointerSHA256:LocalStoreCodec.string(d,"pointer_sha256"))}
        }
        try self.init(accountKey:LocalStoreCodec.string(d,"account_key"),genesisID:LocalStoreCodec.string(d,"genesis_id"),phase:phase,revision:LocalStoreCodec.integer(d,"revision"),headHash:d["head_hash"]?.string,origin:origin,sqliteAnchor:anchor)
    }
    /// Ordinary head acknowledgement carries the original origin; it cannot unlatch/re-anchor it.
    func followingReadyHead(revision:Int64,headHash:String)throws->LocalAccountClaim {
        try LocalAccountClaim(accountKey:accountKey,genesisID:genesisID,phase:.ready,revision:revision,headHash:headHash,origin:origin,sqliteAnchor:sqliteAnchor)
    }

}
public protocol LocalAccountClaimStore {
    func load(accountKey: String) throws -> LocalAccountClaim?
    func addInitializing(_ claim: LocalAccountClaim) throws
    /// Called only while holding the account's native fixed-root file lock.
    func replace(expected: LocalAccountClaim, with next: LocalAccountClaim) throws
}

/// Borrowed descriptors must remain open/locked through the caller's entire switch protocol.
/// Methods reassert the SAME lock descriptions in legacy→target order, never open a substitute lock.
internal protocol LocalAccountOriginClaimStore:LocalAccountClaimStore {
    func addNativeSQLiteInitializing(claim:LocalAccountClaim,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws
    func beginSQLiteOrigin(expectedReadyFile:LocalAccountClaim,anchor:LocalSQLiteOriginAnchor,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws->LocalAccountClaim
    func completeSQLiteOrigin(expectedSwitching:LocalAccountClaim,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws->LocalAccountClaim
}

/// Dedicated local account anchor. Never clear-then-save, delete on signout, or sync to iCloud.
public final class LocalKeychainAccountClaims: LocalAccountClaimStore,LocalAccountOriginClaimStore {
    private let service = "uk.co.thegaffer.local-account.v1"
    public init() {}
    private func query(_ key: String) -> [String:Any] { [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:key,kSecAttrSynchronizable as String:false] }
    public func load(accountKey: String) throws -> LocalAccountClaim? {
        guard LocalStoreCodec.isHash(accountKey) else { throw LocalStoreFailure.claimUnavailable }
        var q = query(accountKey); q[kSecReturnData as String] = true; q[kSecReturnAttributes as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?; let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let rows = result as? [[String:Any]], rows.count == 1, rows[0][kSecAttrAccount as String] as? String == accountKey, let data = rows[0][kSecValueData as String] as? Data else { throw LocalStoreFailure.claimUnavailable }
        do { let claim = try LocalAccountClaim(data:data); guard claim.accountKey == accountKey else { throw LocalStoreFailure.claimUnavailable }; return claim } catch { throw LocalStoreFailure.claimUnavailable }
    }
    public func addInitializing(_ claim: LocalAccountClaim) throws {
        guard claim.phase == .initializing,claim.origin == .file else { throw LocalStoreFailure.claimUnavailable }
        var q = query(claim.accountKey); q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly; q[kSecValueData as String] = try claim.json.encoded(maximumBytes:4096)
        guard SecItemAdd(q as CFDictionary,nil) == errSecSuccess else { throw LocalStoreFailure.claimUnavailable }
    }
    public func replace(expected: LocalAccountClaim, with next: LocalAccountClaim) throws {
        guard expected.origin != .switchingToSQLite,expected.origin == next.origin,expected.sqliteAnchor == next.sqliteAnchor,expected.accountKey == next.accountKey, expected.genesisID == next.genesisID, next.phase == .ready, next.revision > expected.revision, try load(accountKey:expected.accountKey) == expected else { throw LocalStoreFailure.claimUnavailable }
        let attributes = [kSecValueData as String:try next.json.encoded(maximumBytes:4096)]
        guard SecItemUpdate(query(expected.accountKey) as CFDictionary,attributes as CFDictionary) == errSecSuccess,
              try load(accountKey:next.accountKey) == next else { throw LocalStoreFailure.claimUnavailable }
    }
    /// Explicit native birth only; ordinary addInitializing retains historical file semantics.
    func addNativeSQLiteInitializing(claim:LocalAccountClaim,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws {
        guard claim.origin == .nativeSQLite,claim.phase == .initializing,claim.revision==0,claim.headHash==nil else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:claim.accountKey,legacy:legacyLockFD,target:targetLockFD)
        guard try load(accountKey:claim.accountKey)==nil else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.requireCompleteDirectory(root)
        try LocalAccountOriginFiles.requireEmptyNativeNamespaces(root:root,accountKey:claim.accountKey)
        var q=query(claim.accountKey);q[kSecAttrAccessible as String]=kSecAttrAccessibleWhenUnlockedThisDeviceOnly;q[kSecValueData as String]=try claim.json.encoded(maximumBytes:4096)
        guard SecItemAdd(q as CFDictionary,nil)==errSecSuccess,try load(accountKey:claim.accountKey)==claim else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:claim.accountKey,legacy:legacyLockFD,target:targetLockFD)
    }
    func beginSQLiteOrigin(expectedReadyFile expected:LocalAccountClaim,anchor:LocalSQLiteOriginAnchor,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws->LocalAccountClaim {
        guard expected.origin == .file,expected.phase == .ready,expected.revision == anchor.revision,expected.headHash == anchor.headHash else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:expected.accountKey,legacy:legacyLockFD,target:targetLockFD)
        guard try load(accountKey:expected.accountKey) == expected else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.requireLegacyHead(root:root,claim:expected)
        let next=try LocalAccountClaim(accountKey:expected.accountKey,genesisID:expected.genesisID,phase:.ready,revision:expected.revision,headHash:expected.headHash,origin:.switchingToSQLite,sqliteAnchor:anchor)
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:expected.accountKey,legacy:legacyLockFD,target:targetLockFD)
        try updateOrigin(expected:expected,next:next)
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:expected.accountKey,legacy:legacyLockFD,target:targetLockFD)
        return next
    }
    func completeSQLiteOrigin(expectedSwitching expected:LocalAccountClaim,root:URL,legacyLockFD:Int32,targetLockFD:Int32)throws->LocalAccountClaim {
        guard expected.origin == .switchingToSQLite,let anchor=expected.sqliteAnchor else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:expected.accountKey,legacy:legacyLockFD,target:targetLockFD)
        guard try load(accountKey:expected.accountKey) == expected else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.requireLegacyHead(root:root,claim:expected)
        guard let pointer=try LocalAccountOriginFiles.pointer(root:root,accountKey:expected.accountKey),pointer == (try anchor.pointerBytes(accountKey:expected.accountKey,genesisID:expected.genesisID)),GameDataBundle.hash(pointer) == anchor.pointerSHA256 else{throw LocalStoreFailure.claimUnavailable}
        let next=try LocalAccountClaim(accountKey:expected.accountKey,genesisID:expected.genesisID,phase:.ready,revision:expected.revision,headHash:expected.headHash,origin:.sqlite,sqliteAnchor:anchor)
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:expected.accountKey,legacy:legacyLockFD,target:targetLockFD)
        try updateOrigin(expected:expected,next:next)
        try LocalAccountOriginFiles.validateLocks(root:root,accountKey:expected.accountKey,legacy:legacyLockFD,target:targetLockFD)
        return next
    }
    private func updateOrigin(expected:LocalAccountClaim,next:LocalAccountClaim)throws {
        // A failed update/readback may already have latched. Never delete or reset on failure.
        guard try load(accountKey:expected.accountKey) == expected else{throw LocalStoreFailure.claimUnavailable}
        let attributes=[kSecValueData as String:try next.json.encoded(maximumBytes:4096)]
        guard SecItemUpdate(query(expected.accountKey) as CFDictionary,attributes as CFDictionary) == errSecSuccess,try load(accountKey:next.accountKey) == next else{throw LocalStoreFailure.claimUnavailable}
    }

}

/// Fixed origin paths only. Never opens the SQLite main/journal inode or creates lock files.
internal enum LocalAccountOriginFiles {
    static func physical(_ path:String)throws->String {
        guard let p=realpath(path,nil)else{throw LocalStoreFailure.inaccessible};defer{free(p)};return String(cString:p)
    }
    static func directory(_ url:URL)throws {
        var s=stat()
        guard url.isFileURL,url.path == (try physical(url.path)),lstat(url.path,&s)==0,s.st_mode&S_IFMT==S_IFDIR,s.st_uid==getuid(),s.st_mode&0o077==0 else{throw LocalStoreFailure.inaccessible}
    }
    static func legacy(root:URL,accountKey:String)throws->URL {try directory(root);guard LocalStoreCodec.isHash(accountKey)else{throw LocalStoreFailure.invalidInput};let u=root.appendingPathComponent(accountKey,isDirectory:true);try directory(u);return u}
    static func target(root:URL,accountKey:String)throws->URL {try directory(root);guard LocalStoreCodec.isHash(accountKey)else{throw LocalStoreFailure.invalidInput};let u=root.appendingPathComponent("gaffer-sqlite-"+accountKey,isDirectory:true);try directory(u);return u}
    private static func lockIdentity(_ fd:Int32,_ path:URL)throws {
        var a=stat(),b=stat()
        guard fd>=0,fstat(fd,&a)==0,lstat(path.path,&b)==0,a.st_dev==b.st_dev,a.st_ino==b.st_ino,
              a.st_mode==b.st_mode,a.st_uid==b.st_uid,a.st_nlink==b.st_nlink,a.st_nlink==1,
              a.st_mode&S_IFMT==S_IFREG,a.st_uid==getuid(),a.st_mode&0o077==0,a.st_size>=0,a.st_size<=4096,
              fcntl(fd,F_GETFL)&O_ACCMODE==O_RDWR else{throw LocalStoreFailure.inaccessible}
    }
    static func validateLocks(root:URL,accountKey:String,legacy legacyFD:Int32,target targetFD:Int32)throws {
        guard legacyFD != targetFD else{throw LocalStoreFailure.invalidInput}
        let a=try legacy(root:root,accountKey:accountKey).appendingPathComponent("account.lock"),b=try target(root:root,accountKey:accountKey).appendingPathComponent("account.lock")
        try lockIdentity(legacyFD,a);try lockIdentity(targetFD,b)
        // Reassert actual flock on the caller's existing open descriptions; do NOT unlock them here.
        guard flock(legacyFD,LOCK_EX|LOCK_NB)==0 else{throw LocalStoreFailure.busy}
        guard flock(targetFD,LOCK_EX|LOCK_NB)==0 else{throw LocalStoreFailure.busy}
        try lockIdentity(legacyFD,a);try lockIdentity(targetFD,b)
        try directory(root);try directory(a.deletingLastPathComponent());try directory(b.deletingLastPathComponent())
    }
    /// Self-contained selected guard: nil claim is insufficient if either namespace contains data.
    static func requireEmptyNativeNamespaces(root:URL,accountKey:String)throws {
        for namespace in [try legacy(root:root,accountKey:accountKey),try target(root:root,accountKey:accountKey)] {
            try requireCompleteDirectory(namespace)
            try requireEmptyNativeDirectory(namespace)
        }
    }
    static func requireCompleteDirectory(_ namespace:URL)throws {
        try directory(namespace)
        #if os(iOS)
        let a=try FileManager.default.attributesOfItem(atPath:namespace.path)
        let protectionName=(a[.protectionKey] as? FileProtectionType)?.rawValue ?? a[.protectionKey] as? String
        guard protectionName == FileProtectionType.complete.rawValue,try namespace.resourceValues(forKeys:[.isExcludedFromBackupKey]).isExcludedFromBackup == true else{throw LocalStoreFailure.inaccessible}
        #else
        throw LocalStoreFailure.inaccessible
        #endif
    }
    static func requireEmptyNativeDirectory(_ namespace:URL)throws {
            try directory(namespace)
            let names=try FileManager.default.contentsOfDirectory(atPath:namespace.path)
            guard names.count<=100_000 else{throw LocalStoreFailure.unsupportedSize}
            for name in names {
                let probe=name.hasPrefix(".protection-") && name.hasSuffix(".tmp") && UUID(uuidString:String(name.dropFirst(12).dropLast(4))) != nil
                guard name=="account.lock" || probe else{throw LocalStoreFailure.corrupt}
                var a=stat();guard lstat(namespace.appendingPathComponent(name).path,&a)==0,a.st_mode&S_IFMT==S_IFREG,a.st_uid==getuid(),a.st_mode&0o077==0,a.st_nlink==1,a.st_size==0 else{throw LocalStoreFailure.corrupt}
            }
            try directory(namespace)
    }
    private static func same(_ a:stat,_ b:stat)->Bool {
        a.st_dev==b.st_dev && a.st_ino==b.st_ino && a.st_size==b.st_size && a.st_mode==b.st_mode && a.st_uid==b.st_uid && a.st_nlink==b.st_nlink && a.st_mtimespec.tv_sec==b.st_mtimespec.tv_sec && a.st_mtimespec.tv_nsec==b.st_mtimespec.tv_nsec && a.st_ctimespec.tv_sec==b.st_ctimespec.tv_sec && a.st_ctimespec.tv_nsec==b.st_ctimespec.tv_nsec
    }
    private static func read(_ url:URL,maximum:Int)throws->Data? {
        try directory(url.deletingLastPathComponent())
        let fd=Darwin.open(url.path,O_RDONLY|O_NOFOLLOW)
        if fd<0{if errno==ENOENT{return nil};throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
        func info()throws->stat {
            var a=stat(),b=stat()
            guard fstat(fd,&a)==0,lstat(url.path,&b)==0,same(a,b),a.st_mode&S_IFMT==S_IFREG,a.st_uid==getuid(),a.st_mode&0o077==0,a.st_nlink==1,a.st_size>0,a.st_size<=maximum else{throw LocalStoreFailure.corrupt};return a
        }
        let before=try info();var bytes=Data(count:Int(before.st_size)),offset=0
        try bytes.withUnsafeMutableBytes{buffer in
            while offset<buffer.count {let n=Darwin.read(fd,buffer.baseAddress!.advanced(by:offset),buffer.count-offset);if n<0 && errno==EINTR{continue};guard n>0 else{throw LocalStoreFailure.corrupt};offset+=n}
        }
        var extra:UInt8=0;guard Darwin.read(fd,&extra,1)==0,same(before,try info())else{throw LocalStoreFailure.corrupt}
        try directory(url.deletingLastPathComponent());return bytes
    }
    static func legacyAccount(root:URL,accountKey:String)throws->Data? {try read(legacy(root:root,accountKey:accountKey).appendingPathComponent("account.json"),maximum:1024*1024)}
    static func pointer(root:URL,accountKey:String)throws->Data? {try read(legacy(root:root,accountKey:accountKey).appendingPathComponent("store-format.json"),maximum:4096)}
    static func requireLegacyHead(root:URL,claim:LocalAccountClaim)throws {
        guard let bytes=try legacyAccount(root:root,accountKey:claim.accountKey),GameDataBundle.hash(bytes)==claim.headHash else{throw LocalStoreFailure.claimUnavailable}
        // Fixed anchor observation only; the selected Store's full head decoder stays PRIVATE.
        // Full source inventory/transition validation belongs to the staging caller, not this CAS.
        let head=try LocalStoreCodec.object(LocalStoreCodec.unwrap(bytes,maximumBytes:1024*1024),keys:["schema_version","account_key","genesis_id","revision","previous_revision","previous_hash","balance","ledger","careers","current","pending"])
        guard head["schema_version"] == .integer(1),head["account_key"] == .string(claim.accountKey),head["genesis_id"] == .string(claim.genesisID),head["revision"] == .integer(claim.revision),head["pending"] == .null else{throw LocalStoreFailure.claimUnavailable}
    }
    /// Live policy has no copied/test POSIX fallback. JSON pointer descriptors are not SQLite descriptors.
    static func requireCompletePointer(root:URL,accountKey:String)throws {
        #if os(iOS)
        let source=try legacy(root:root,accountKey:accountKey)
        let attributes=try FileManager.default.attributesOfItem(atPath:source.path)
        let protectionName=(attributes[.protectionKey] as? FileProtectionType)?.rawValue ?? attributes[.protectionKey] as? String
        guard protectionName == FileProtectionType.complete.rawValue else{throw LocalStoreFailure.inaccessible}
        let directoryFD=Darwin.open(source.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
        guard directoryFD>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(directoryFD)}
        let actual=fcntl(directoryFD,F_GETPROTECTIONCLASS);guard actual>0 else{throw LocalStoreFailure.inaccessible}
        let fd=openat(directoryFD,"store-format.json",O_RDONLY|O_NOFOLLOW)
        guard fd>=0 else{throw LocalStoreFailure.inaccessible};defer{Darwin.close(fd)}
        var a=stat(),b=stat(),directoryInfo=stat(),pathInfo=stat()
        guard fstat(directoryFD,&directoryInfo)==0,lstat(source.path,&pathInfo)==0,directoryInfo.st_dev==pathInfo.st_dev,directoryInfo.st_ino==pathInfo.st_ino,
              fstat(fd,&a)==0,fstatat(directoryFD,"store-format.json",&b,AT_SYMLINK_NOFOLLOW)==0,same(a,b),a.st_mode&S_IFMT==S_IFREG,a.st_uid==getuid(),a.st_mode&0o077==0,a.st_nlink==1,a.st_size>0,a.st_size<=4096,
              fcntl(fd,F_GETPROTECTIONCLASS)==actual else{throw LocalStoreFailure.inaccessible}
        try directory(source)
        #else
        throw LocalStoreFailure.inaccessible
        #endif
    }
}
