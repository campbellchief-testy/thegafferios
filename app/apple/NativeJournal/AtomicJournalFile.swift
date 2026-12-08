import Foundation
import Darwin

// Small private files only. One advisory cross-process lock protects every read/replace transaction.
final class AtomicJournalFile {
    let root: URL
    let key: String
    private let maximumBytes: Int
    init(root: URL, key: String, maximumBytes: Int = 8192) throws {
        guard root.isFileURL, maximumBytes > 0, maximumBytes <= 32 * 1024 * 1024 else { throw JournalFailure.inaccessible }
        self.root = root.standardizedFileURL
        self.key = key
        self.maximumBytes = maximumBytes
        do { try FileManager.default.createDirectory(at: self.root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }
        catch { throw JournalFailure.inaccessible }
        var info = stat()
        guard lstat(self.root.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_uid == getuid(), info.st_mode & 0o077 == 0 else { throw JournalFailure.inaccessible }
    }
    var recordURL: URL { root.appendingPathComponent(key + ".json") }
    func locked<T>(_ action: () throws -> T) throws -> T {
        let lock = root.appendingPathComponent(key + ".lock").path
        let fd = open(lock, O_RDWR | O_CREAT | O_NOFOLLOW, S_IRUSR | S_IWUSR)
        guard fd >= 0 else { throw JournalFailure.inaccessible }
        defer { close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw JournalFailure.busy }
        defer { flock(fd, LOCK_UN) }
        return try action()
    }
    func read() throws -> Data? {
        let fd = open(recordURL.path, O_RDONLY | O_NOFOLLOW)
        if fd < 0 { if errno == ENOENT { return nil }; throw JournalFailure.inaccessible }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(),
              info.st_mode & 0o077 == 0, info.st_size > 0, info.st_size <= maximumBytes else { throw JournalFailure.corrupt }
        var data = Data(count: Int(info.st_size))
        let bytesRead = data.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress, $0.count) }
        guard bytesRead == data.count else { throw JournalFailure.corrupt }
        return data
    }
    func replace(_ data: Data) throws {
        guard data.count <= maximumBytes else { throw JournalFailure.persistenceFailed }
        let temporary = root.appendingPathComponent("." + key + "." + UUID().uuidString + ".tmp").path
        let fd = open(temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, S_IRUSR | S_IWUSR)
        guard fd >= 0 else { throw JournalFailure.persistenceFailed }
        defer { close(fd); unlink(temporary) }
        var offset = 0
        try data.withUnsafeBytes { bytes in
            while offset < bytes.count {
                let count = Darwin.write(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
                if count < 0 && errno == EINTR { continue }
                guard count > 0 else { throw JournalFailure.persistenceFailed }
                offset += count
            }
        }
        guard fsync(fd) == 0, rename(temporary, recordURL.path) == 0 else { throw JournalFailure.persistenceFailed }
        let directory = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard directory >= 0 else { throw JournalFailure.persistenceFailed }
        defer { close(directory) }
        guard fsync(directory) == 0 else { throw JournalFailure.persistenceFailed }
    }
}
