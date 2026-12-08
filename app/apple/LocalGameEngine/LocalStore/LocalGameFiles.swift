import Foundation
import Darwin

public enum LocalStoreFailure: Error, Equatable {
    case inaccessible, busy, corrupt, persistenceFailed, claimUnavailable, uninitialized, staleRevision, pendingCommand, noCurrentCareer, unknownCareer, insufficientCredits, invalidInput, unsupportedSize, revisionExhausted
}
public enum LocalStoreFaultPoint: String, CaseIterable {
    case afterClaimAdd, beforeHeadReplace, afterHeadReplace, beforeWitnessUpdate, afterWitnessUpdate, afterCandidateWrite
    case fileWrite, fileSync, fileRename, directorySync
}

// Local-only version of the small reviewed POSIX pattern. No operation journals or network types.
final class LocalGameFiles {
    let root: URL
    let fault: (LocalStoreFaultPoint) throws -> Void
    private let protectionClass:Int32?
    init(root: URL, accountKey: String, fault: @escaping (LocalStoreFaultPoint) throws -> Void) throws {
        guard root.isFileURL, LocalStoreCodec.isHash(accountKey) else { throw LocalStoreFailure.invalidInput }
        self.root = root.standardizedFileURL.appendingPathComponent(accountKey,isDirectory:true); self.fault = fault
        var attributes:[FileAttributeKey:Any] = [.posixPermissions:0o700]
        #if os(iOS)
        let allowPOSIX = Self.developmentPOSIXRoot(root)
        attributes[.protectionKey] = FileProtectionType.complete
        #endif
        do { try FileManager.default.createDirectory(at:self.root,withIntermediateDirectories:true,attributes:attributes) }
        catch {
            #if DEBUG && targetEnvironment(simulator)
            guard allowPOSIX else { throw LocalStoreFailure.inaccessible }
            do { try FileManager.default.createDirectory(at:self.root,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]) } catch { throw LocalStoreFailure.inaccessible }
            #else
            throw LocalStoreFailure.inaccessible
            #endif
        }
        var info = stat()
        guard lstat(self.root.path,&info) == 0, info.st_mode&S_IFMT == S_IFDIR, info.st_uid == getuid(), info.st_mode&0o077 == 0 else { throw LocalStoreFailure.inaccessible }
        #if os(iOS)
        protectionClass = try Self.verifiedProtection(root:self.root,allowPOSIX:allowPOSIX)
        #else
        protectionClass = nil // Existing standalone Mac unit policy, not an iOS protection claim.
        #endif
    }
    #if os(iOS)
    private static func developmentPOSIXRoot(_ root:URL) -> Bool {
        #if DEBUG && targetEnvironment(simulator)
        guard ProcessInfo.processInfo.environment["GAFFER_LOCAL_SIMULATOR_DEVELOPMENT"] == "1",
              let base = try? FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:false) else { return false }
        return root.standardizedFileURL == base.appendingPathComponent("TheGaffer/LocalGame/SimulatorDevelopment/v1",isDirectory:true).standardizedFileURL
        #else
        return false
        #endif
    }
    private static func verifiedProtection(root:URL,allowPOSIX:Bool) throws -> Int32? {
        let value = try FileManager.default.attributesOfItem(atPath:root.path)[.protectionKey]
        let name = (value as? FileProtectionType)?.rawValue ?? value as? String
        guard name == FileProtectionType.complete.rawValue else {
            if allowPOSIX { return nil };throw LocalStoreFailure.inaccessible
        }
        let directory = open(root.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
        guard directory >= 0 else { throw LocalStoreFailure.inaccessible };defer{close(directory)}
        let actual = fcntl(directory,F_GETPROTECTIONCLASS)
        if actual < 0 {
            if allowPOSIX && [ENOTSUP,ENOSYS,EINVAL].contains(errno) { return nil }
            throw LocalStoreFailure.inaccessible
        }
        // Zero-byte capability probe BEFORE this instance can create/write any sensitive file.
        let probe = root.appendingPathComponent(".protection-"+UUID().uuidString+".tmp")
        let fd = gaffer_open_protected(probe.path,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,actual,S_IRUSR|S_IWUSR)
        if fd < 0 {
            if allowPOSIX && [ENOTSUP,ENOSYS,EINVAL].contains(errno) { return nil }
            throw LocalStoreFailure.inaccessible
        }
        defer{close(fd);unlink(probe.path)}
        guard fcntl(fd,F_GETPROTECTIONCLASS) == actual else { throw LocalStoreFailure.inaccessible }
        return actual
    }
    #endif
    private func openFile(_ path:String,flags:Int32,mode:mode_t = S_IRUSR|S_IWUSR) -> Int32 {
        #if os(iOS)
        if let protection = protectionClass {
            let fd:Int32
            if flags&O_CREAT != 0 {
                let candidate = gaffer_open_protected(path,flags|O_EXCL,protection,mode)
                if candidate < 0 && errno == EEXIST && flags&O_EXCL == 0 { fd = open(path,flags & ~O_CREAT & ~O_EXCL) }
                else { fd = candidate }
            } else { fd = open(path,flags) }
            guard fd >= 0 else { return fd }
            guard fcntl(fd,F_GETPROTECTIONCLASS) == protection else { close(fd);errno = EPERM;return -1 }
            return fd
        }
        #endif
        return open(path,flags,mode)
    }
    private func url(_ key: String) throws -> URL {
        guard !key.isEmpty, key.utf8.count <= 160, key.range(of:"^[a-z0-9-]+$",options:.regularExpression) != nil else { throw LocalStoreFailure.invalidInput }
        return root.appendingPathComponent(key+".json")
    }
    func locked<T>(_ work: () throws -> T) throws -> T {
        let fd = openFile(root.appendingPathComponent("account.lock").path,flags:O_RDWR|O_CREAT|O_NOFOLLOW)
        guard fd >= 0 else { throw LocalStoreFailure.inaccessible }; defer { close(fd) }
        var info = stat(); guard fstat(fd,&info) == 0, info.st_mode&S_IFMT == S_IFREG, info.st_uid == getuid(), info.st_mode&0o077 == 0 else { throw LocalStoreFailure.inaccessible }
        guard flock(fd,LOCK_EX|LOCK_NB) == 0 else { throw LocalStoreFailure.busy }; defer { flock(fd,LOCK_UN) }
        return try work()
    }
    func read(_ key: String, maximumBytes: Int) throws -> Data? {
        let path = try url(key).path, fd = openFile(path,flags:O_RDONLY|O_NOFOLLOW)
        if fd < 0 { if errno == ENOENT { return nil }; throw LocalStoreFailure.inaccessible }; defer { close(fd) }
        var info = stat(); guard fstat(fd,&info) == 0, info.st_mode&S_IFMT == S_IFREG, info.st_uid == getuid(), info.st_mode&0o077 == 0, info.st_size > 0, info.st_size <= maximumBytes else { throw LocalStoreFailure.corrupt }
        var data = Data(count:Int(info.st_size)), offset = 0
        try data.withUnsafeMutableBytes { bytes in
            while offset < bytes.count { let n = Darwin.read(fd,bytes.baseAddress!.advanced(by:offset),bytes.count-offset); if n < 0 && errno == EINTR { continue }; guard n > 0 else { throw LocalStoreFailure.corrupt }; offset += n }
        }
        var extra: UInt8 = 0; guard Darwin.read(fd,&extra,1) == 0 else { throw LocalStoreFailure.corrupt }
        return data
    }
    func synchronize(_ key: String) throws {
        let fd = openFile(try url(key).path,flags:O_RDONLY|O_NOFOLLOW); guard fd >= 0 else { throw LocalStoreFailure.persistenceFailed }; defer { close(fd) }
        var info = stat(); guard fstat(fd,&info) == 0, info.st_mode&S_IFMT == S_IFREG, info.st_uid == getuid(), info.st_mode&0o077 == 0 else { throw LocalStoreFailure.persistenceFailed }
        try fault(.fileSync); guard fsync(fd) == 0 else { throw LocalStoreFailure.persistenceFailed }
        let directory = open(root.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW); guard directory >= 0 else { throw LocalStoreFailure.persistenceFailed }; defer { close(directory) }
        try fault(.directorySync); guard fsync(directory) == 0 else { throw LocalStoreFailure.persistenceFailed }
    }
    func write(_ key: String, data: Data, maximumBytes: Int, immutable: Bool = false) throws {
        guard !data.isEmpty, data.count <= maximumBytes else { throw LocalStoreFailure.unsupportedSize }
        if immutable, let existing = try read(key,maximumBytes:maximumBytes) { guard existing == data else { throw LocalStoreFailure.corrupt }; try synchronize(key); return }
        let destination = try url(key), temp = root.appendingPathComponent(".local-"+UUID().uuidString.lowercased()+".tmp")
        let fd = openFile(temp.path,flags:O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW)
        guard fd >= 0 else { throw LocalStoreFailure.persistenceFailed }; defer { close(fd); unlink(temp.path) }
        try fault(.fileWrite)
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count { let n = Darwin.write(fd,bytes.baseAddress!.advanced(by:offset),bytes.count-offset); if n < 0 && errno == EINTR { continue }; guard n > 0 else { throw LocalStoreFailure.persistenceFailed }; offset += n }
        }
        try fault(.fileSync); guard fsync(fd) == 0 else { throw LocalStoreFailure.persistenceFailed }
        try fault(.fileRename)
        if immutable { guard link(temp.path,destination.path) == 0 else { throw LocalStoreFailure.persistenceFailed } }
        else { guard rename(temp.path,destination.path) == 0 else { throw LocalStoreFailure.persistenceFailed } }
        let directory = open(root.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW); guard directory >= 0 else { throw LocalStoreFailure.persistenceFailed }; defer { close(directory) }
        try fault(.directorySync); guard fsync(directory) == 0 else { throw LocalStoreFailure.persistenceFailed }
    }
}
