import Foundation

/// Closed identity/storage admission only. It owns no credential, claim or filesystem I/O.
internal enum LocalAppleIdentityAdmission079 {
    enum CredentialEvidence:CaseIterable {case noCurrentProfile,cachedCurrentProfile,interactiveAppleSubject}
    enum StorageEvidence:CaseIterable {case ready,emptyWithoutClaim,initializingNative,legacy,switching,incompatibleOrCorrupt}
    enum Action:Equatable {case inspectReady,initializeFresh,resumeOriginal,blocked(String)}

    static func decide(credential:CredentialEvidence,storage:StorageEvidence)->Action {
        guard credential != .noCurrentProfile else{return .blocked("nativeIdentityRequired")}
        switch storage {
        case .ready:return .inspectReady
        case .initializingNative:return .resumeOriginal
        case .emptyWithoutClaim:
            return credential == .interactiveAppleSubject ? .initializeFresh:.blocked("sqliteInitializationRequired")
        case .legacy:return .blocked("sqliteMigrationRequired")
        case .switching,.incompatibleOrCorrupt:return .blocked("sqliteRecoveryRequired")
        }
    }
}
