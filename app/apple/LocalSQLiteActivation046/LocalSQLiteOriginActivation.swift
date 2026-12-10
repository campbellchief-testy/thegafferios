import Foundation

internal enum LocalSQLiteActivationFailure:Error,Equatable {case needsPolicy,needsArchivePolicy,needsOriginalResume,needsRecovery,conflictingAttempt}

/// Dormant, explicitly constructed per root/account. No selected host invokes this coordinator.
internal final class LocalSQLiteOriginActivation {
    enum LegacyDisposition {case needsDecision,preserveLegacyReadOnlyEvidence}
    enum Status {case idle,originalSwitchPending,originalNativeOpeningPending}
    private final class SwitchAttempt {
        let file:LocalAccountClaim,snapshot:LocalLegacyCopyVerifier.Snapshot
        init(file:LocalAccountClaim,snapshot:LocalLegacyCopyVerifier.Snapshot){self.file=file;self.snapshot=snapshot}
    }
    private final class NativeAttempt {
        let original:LocalAccountClaim
        var witness:SQLiteOpeningWitness?
        init(_ claim:LocalAccountClaim){original=claim}
    }
    private enum Attempt {case switching(SwitchAttempt),native(NativeAttempt)}
    private let root:URL,accountKey:String,claims:LocalKeychainAccountClaims
    private let operationLock=NSRecursiveLock()
    private var attempt:Attempt?
    private var executing=false
    init(root:URL,accountKey:String,claims:LocalKeychainAccountClaims)throws {
        guard root.isFileURL,LocalStoreCodec.isHash(accountKey),root.path == (try LocalAccountOriginFiles.physical(root.path))else{throw LocalStoreFailure.invalidInput}
        self.root=root;self.accountKey=accountKey;self.claims=claims
    }
    var status:Status {
        operationLock.lock();defer{operationLock.unlock()}
        switch attempt{case .none:return .idle;case .switching:return .originalSwitchPending;case .native:return .originalNativeOpeningPending}
    }
    private func serialized<T>(_ body:()throws->T)throws->T {
        operationLock.lock();defer{operationLock.unlock()}
        guard !executing else{throw LocalSQLiteActivationFailure.needsOriginalResume}
        executing=true;defer{executing=false};return try body()
    }
    func stageExisting(disposition:LegacyDisposition = .needsDecision,authorize:()throws->Void)throws->LocalSQLiteOriginReadReceipt {
        try serialized {
            guard case .preserveLegacyReadOnlyEvidence=disposition else{throw LocalSQLiteActivationFailure.needsPolicy}
            guard attempt==nil else{throw LocalSQLiteActivationFailure.needsOriginalResume}
            try authorize();try LocalSQLiteActivationFiles.completeDirectory(root)
            try LocalSQLiteActivationFiles.withSourceLock(root:root,accountKey:accountKey,create:false){a in
                guard let current=try claims.load(accountKey:accountKey),current.origin == .file,current.phase == .ready else{throw LocalSQLiteActivationFailure.needsOriginalResume}
                let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey));try LocalSQLiteActivationFiles.requireCompleteSource(source)
                guard try LocalAccountOriginFiles.pointer(root:root,accountKey:accountKey)==nil else{throw LocalSQLiteActivationFailure.needsRecovery}
                let original=try LocalLegacyCopyVerifier.inspect(source,format:LocalCopiedStoreFormat(claim:current))
                let saved=SwitchAttempt(file:current,snapshot:original)
                attempt = .switching(saved) // Before target directory/lock/staging or any origin write.
                try continueSwitch(saved,legacyFD:a,authorize:authorize)
            }
            // Both flocks released before a receipt factory takes them itself.
            let receipt=try LocalSQLiteOriginReadReceipt.inspectPublished(root:root,accountKey:accountKey,claims:claims,authorize:authorize)
            attempt=nil;return receipt
        }
    }
    func initializeFresh(authorize:()throws->Void)throws->LocalNativeSQLiteOriginReceipt {
        try serialized {
            guard attempt==nil else{throw LocalSQLiteActivationFailure.needsOriginalResume}
            try authorize();try LocalSQLiteActivationFiles.completeDirectory(root)
            guard try claims.load(accountKey:accountKey)==nil else{throw LocalSQLiteActivationFailure.needsOriginalResume}
            let original=try LocalAccountClaim(accountKey:accountKey,genesisID:UUID().uuidString.lowercased(),phase:.initializing,revision:0,headHash:nil,origin:.nativeSQLite)
            let saved=NativeAttempt(original);attempt = .native(saved) // Before namespace/lock creation and SecItemAdd.
            return try continueNative(saved,authorize:authorize)
        }
    }
    enum Completion {case switched(LocalSQLiteOriginReadReceipt),native(LocalNativeSQLiteOriginReceipt)}
    /// No replacement root, claim, genesis, anchor, disposition or command is accepted on retry.
    func resumeOriginal(authorize:()throws->Void)throws->Completion {
        try serialized {
            try authorize();try LocalSQLiteActivationFiles.completeDirectory(root)
            if attempt==nil {
                guard let marker=try claims.load(accountKey:accountKey)else{throw LocalSQLiteActivationFailure.needsOriginalResume}
                if marker.origin == .switchingToSQLite,let anchor=marker.sqliteAnchor {
                    try LocalSQLiteActivationFiles.withSourceLock(root:root,accountKey:accountKey,create:false){_ in
                        guard try claims.load(accountKey:accountKey)==marker else{throw LocalSQLiteActivationFailure.needsRecovery}
                        let original=try LocalAccountClaim(accountKey:accountKey,genesisID:marker.genesisID,phase:.ready,revision:anchor.revision,headHash:anchor.headHash)
                        let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey));try LocalSQLiteActivationFiles.requireCompleteSource(source)
                        attempt = .switching(SwitchAttempt(file:original,snapshot:try LocalLegacyCopyVerifier.inspect(source,format:LocalCopiedStoreFormat(claim:original))))
                    }
                }else if marker.origin == .nativeSQLite,marker.phase == .initializing {attempt = .native(NativeAttempt(marker))}
                else{throw LocalSQLiteActivationFailure.needsOriginalResume}
            }
            guard let retained=attempt else{throw LocalSQLiteActivationFailure.needsOriginalResume}
            switch retained {
            case .switching(let saved):
                try LocalSQLiteActivationFiles.withSourceLock(root:root,accountKey:accountKey,create:false){a in try continueSwitch(saved,legacyFD:a,authorize:authorize)}
                let receipt=try LocalSQLiteOriginReadReceipt.inspectPublished(root:root,accountKey:accountKey,claims:claims,authorize:authorize)
                attempt=nil;return .switched(receipt)
            case .native(let saved):return .native(try continueNative(saved,authorize:authorize))
            }
        }
    }
    private func continueSwitch(_ saved:SwitchAttempt,legacyFD:Int32,authorize:()throws->Void)throws {
        guard let observed=try claims.load(accountKey:accountKey)else{throw LocalSQLiteActivationFailure.needsRecovery}
        let file=saved.file,format=try LocalCopiedStoreFormat(claim:file),pointer=try format.bytes
        let anchor=try LocalSQLiteOriginAnchor(revision:file.revision,headHash:format.sourceHeadHash,pointerSHA256:GameDataBundle.hash(pointer))
        let switching=try LocalAccountClaim(accountKey:accountKey,genesisID:file.genesisID,phase:.ready,revision:file.revision,headHash:file.headHash,origin:.switchingToSQLite,sqliteAnchor:anchor)
        let completed=try LocalAccountClaim(accountKey:accountKey,genesisID:file.genesisID,phase:.ready,revision:file.revision,headHash:file.headHash,origin:.sqlite,sqliteAnchor:anchor)
        guard observed==file || observed==switching || observed==completed else{throw LocalSQLiteActivationFailure.needsRecovery}
        let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey));try LocalSQLiteActivationFiles.requireCompleteSource(source)
        guard try LocalLegacyCopyVerifier.inspect(source,format:format)==saved.snapshot else{throw LocalSQLiteActivationFailure.needsRecovery}
        if let existing=try LocalAccountOriginFiles.pointer(root:root,accountKey:accountKey){guard existing==pointer,observed != file else{throw LocalSQLiteActivationFailure.needsRecovery}}
        else{guard observed != completed else{throw LocalSQLiteActivationFailure.needsRecovery}}
        try LocalSQLiteActivationFiles.withTargetLock(root:root,accountKey:accountKey,legacyFD:legacyFD,create:observed==file){b in
            try authorize();guard try claims.load(accountKey:accountKey)==observed else{throw LocalSQLiteActivationFailure.needsRecovery}
            try LocalSQLiteActivationFiles.stage(root:root,format:format,original:saved.snapshot,allowEmptyStaging:observed==file)
            guard try LocalLegacyCopyVerifier.inspect(source,format:format)==saved.snapshot,try claims.load(accountKey:accountKey)==observed else{throw LocalSQLiteActivationFailure.needsRecovery}
            try authorize()
            let marker:LocalAccountClaim
            if observed==file {marker=try claims.beginSQLiteOrigin(expectedReadyFile:file,anchor:anchor,root:root,legacyLockFD:legacyFD,targetLockFD:b)}else{marker=observed}
            try LocalSQLiteActivationFiles.publish(pointer,root:root,accountKey:accountKey,legacyFD:legacyFD,targetFD:b)
            try authorize()
            if marker==switching{_=try claims.completeSQLiteOrigin(expectedSwitching:switching,root:root,legacyLockFD:legacyFD,targetLockFD:b)}
            guard try claims.load(accountKey:accountKey)==completed else{throw LocalSQLiteActivationFailure.needsRecovery}
        }
    }
    private func continueNative(_ saved:NativeAttempt,authorize:()throws->Void)throws->LocalNativeSQLiteOriginReceipt {
        let original=saved.original
        if try claims.load(accountKey:accountKey)==nil {
            try LocalSQLiteActivationFiles.withLocks(root:root,accountKey:accountKey,createSource:true,createTarget:true){a,b in
                try authorize();guard try claims.load(accountKey:accountKey)==nil else{throw LocalSQLiteActivationFailure.needsRecovery}
                try LocalAccountOriginFiles.requireEmptyNativeNamespaces(root:root,accountKey:accountKey)
                try claims.addNativeSQLiteInitializing(claim:original,root:root,legacyLockFD:a,targetLockFD:b)
            }
        }
        guard let observed=try claims.load(accountKey:accountKey),observed==original || (observed.origin == .nativeSQLite && observed.genesisID==original.genesisID && observed.phase == .ready && observed.revision==1)else{throw LocalSQLiteActivationFailure.needsRecovery}
        // No borrowed source/target locks survive this boundary. S2 owns its actual opening lock/barrier.
        let opening=try LocalNativeSQLiteOriginReceipt.openingOriginal(root:root,original:original,claims:claims),store=try opening.makeStore()
        let account=try store.openAccount(authorize:authorize,recordOpening:{saved.witness=$0})
        let capture=try store.captureCurrent(expectedAccountRevision:1)
        guard account.revision==1,account.balance==500,account.careers.isEmpty,account.ledger.count==1,let witness=saved.witness,witness.matches(capture)else{throw LocalSQLiteActivationFailure.needsRecovery}
        let receipt=try LocalNativeSQLiteOriginReceipt.inspectReady(root:root,accountKey:accountKey,claims:claims,authorize:authorize)
        attempt=nil;return receipt
    }
}
