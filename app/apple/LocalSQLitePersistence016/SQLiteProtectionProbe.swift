import Foundation
import Darwin

// Test-only entry point. The runner executes macOS POSIX only; iOS is SDK-typechecked.
@main enum SQLiteProtectionProbe {
    static func main() throws {
        guard let pointer = Darwin.realpath(NSTemporaryDirectory(), nil) else { throw LocalSQLiteFailure.cannotOpen }
        let physical = String(cString: pointer); free(pointer)
        let base = URL(fileURLWithPath: physical)
        var root = base.appendingPathComponent("gaffer-sqlite-probe-" + UUID().uuidString.lowercased(), isDirectory: true)
        var attributes: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        let policy: SQLiteProtectionPolicy
        #if os(iOS)
        policy = .complete
        attributes[.protectionKey] = FileProtectionType.complete
        #else
        guard CommandLine.arguments == [CommandLine.arguments[0], "--temporary-posix"] else { throw LocalSQLiteFailure.invalidInput }
        policy = .temporaryTestPOSIX
        #endif
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false, attributes: attributes)
        defer { try? FileManager.default.removeItem(at: root) }
        var resource = URLResourceValues(); resource.isExcludedFromBackup = true; try root.setResourceValues(resource)
        let connection = try LocalSQLiteConnection(atTrustedURL: root.appendingPathComponent("game.sqlite"), creationPolicy: .createNew, protection: policy)
        let hash = String(repeating: "a", count: 64)
        try connection.withImmediateTransaction {
            try connection.insertMetadata(accountKey: hash, genesisID: "00000000-0000-4000-8000-000000000001")
            try connection.insertHead(SQLiteHead(role: .current, revision: 1, hash: hash, canonical: Data([0,1])))
        }
        try connection.withImmediateTransaction {
            try connection.replaceCurrent(expectedRevision: 1, expectedHash: hash, with: SQLiteHead(role: .current, revision: 2, hash: hash, canonical: Data([1,0])))
            var classes: [Int32] = []
            for name in ["game.sqlite", "game.sqlite-journal"] {
                let file = root.appendingPathComponent(name)
                var info = stat()
                guard lstat(file.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(), info.st_mode & 0o077 == 0 else { throw LocalSQLiteFailure.protection }
                #if os(iOS)
                let value = try FileManager.default.attributesOfItem(atPath: file.path)[.protectionKey]
                let actual = (value as? FileProtectionType)?.rawValue ?? value as? String
                guard actual == FileProtectionType.complete.rawValue else { throw LocalSQLiteFailure.protection }
                let fd = Darwin.open(file.path, O_RDONLY | O_NOFOLLOW)
                guard fd >= 0 else { throw LocalSQLiteFailure.protection }
                let protection = fcntl(fd, F_GETPROTECTIONCLASS); Darwin.close(fd)
                guard protection >= 0 else { throw LocalSQLiteFailure.protection }; classes.append(protection)
                #endif
            }
            #if os(iOS)
            guard classes.count == 2, classes[0] == classes[1] else { throw LocalSQLiteFailure.protection }
            print("Observed Complete DB/live-journal attributes and matching descriptor classes after fixture write; creation-before-bytes and locked-device guarantees remain separate.")
            #else
            print("PASS temporary macOS POSIX DB/live-journal permissions; no iOS protection or before-sensitive-bytes claim.")
            #endif
        }
        try connection.close()
    }
}
