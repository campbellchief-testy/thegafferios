import Foundation
import Darwin

/// App-private native root. WebKit cache is deliberately outside this tree's protection/backup claims.
enum LocalGameStoragePolicy {
    /// Read-only production discovery. Missing paths stay missing; no profile directory is created or restamped.
    static func existingApplicationRoot(mode:LocalHostMode)throws->URL? {
        let base=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:false).standardizedFileURL
        var current=base
        for component in mode.rootComponents.split(separator:"/").map(String.init) {
            current.appendPathComponent(component,isDirectory:true);var info=stat()
            if lstat(current.path,&info) != 0 {if errno==ENOENT{return nil};throw LocalHostFailure.protectionUnavailable}
            guard info.st_mode&S_IFMT == S_IFDIR,info.st_uid == getuid() else{throw LocalHostFailure.protectionUnavailable}
        }
        return current
    }
    static func applicationRoot(mode:LocalHostMode) throws -> URL {
        let base = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
        return try prepare(base:base,components:mode.rootComponents.split(separator:"/").map(String.init),mode:mode)
    }
    // Internal test entry; production passes only the fixed native Application Support components above.
    static func prepare(base:URL,components:[String],mode:LocalHostMode) throws -> URL {
        guard base.isFileURL,!components.isEmpty,components.allSatisfy({!$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/")}) else { throw LocalHostFailure.invalidConfiguration }
        var current = base.standardizedFileURL
        for (index,component) in components.enumerated() {
            current.appendPathComponent(component,isDirectory:true)
            var attributes:[FileAttributeKey:Any] = [.posixPermissions:0o700]
            #if os(iOS)
            attributes[.protectionKey] = FileProtectionType.complete
            #endif
            if !FileManager.default.fileExists(atPath:current.path) {
                do { try FileManager.default.createDirectory(at:current,withIntermediateDirectories:false,attributes:attributes) }
                catch {
                    if !FileManager.default.fileExists(atPath:current.path) {
                        #if DEBUG && targetEnvironment(simulator)
                        guard mode == .simulatorDevelopment else { throw LocalHostFailure.protectionUnavailable }
                        do { try FileManager.default.createDirectory(at:current,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700]) } catch { throw LocalHostFailure.protectionUnavailable }
                        #else
                        throw LocalHostFailure.protectionUnavailable
                        #endif
                    }
                }
            }
            var info = stat()
            guard lstat(current.path,&info) == 0,info.st_mode&S_IFMT == S_IFDIR,info.st_uid == getuid(),(index == 0 || info.st_mode&0o077 == 0) else { throw LocalHostFailure.protectionUnavailable }
            // The shared historical TheGaffer parent is not the new secret root; preserve it untouched.
            if index == 0 { continue }
            #if os(iOS)
            let attribute = try FileManager.default.attributesOfItem(atPath:current.path)[.protectionKey]
            let protection = (attribute as? FileProtectionType)?.rawValue ?? attribute as? String
            if protection != FileProtectionType.complete.rawValue {
                #if DEBUG && targetEnvironment(simulator)
                guard mode == .simulatorDevelopment else { throw LocalHostFailure.protectionUnavailable }
                #else
                throw LocalHostFailure.protectionUnavailable
                #endif
            }
            #else
            // Standalone Mac policy tests remain POSIX; official app access has no silent protection fallback.
            throw LocalHostFailure.protectionUnavailable
            #endif
        }
        var flags = URLResourceValues();flags.isExcludedFromBackup = true
        try current.setResourceValues(flags)
        guard try current.resourceValues(forKeys:[.isExcludedFromBackupKey]).isExcludedFromBackup == true else { throw LocalHostFailure.protectionUnavailable }
        return current
    }
}
