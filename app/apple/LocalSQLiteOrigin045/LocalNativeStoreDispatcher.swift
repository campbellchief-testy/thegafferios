import Foundation
import Darwin

/// Dormant existing-account choice. Does not construct/open/grant a new account or start a switch.
internal enum LocalNativeStoreDispatcher {
    enum ResumeReason {case uninitialized,initializingFile,initializingNative,switchingOrigin,missingLegacyHead,unlatchedSQLite,conflictingPointer}
    enum Selection {case needsOriginalResume(ResumeReason),legacy,sqlite(LocalSQLiteOriginReadReceipt),nativeSQLite(LocalNativeSQLiteOriginReceipt)}
    static func inspect(root:URL,accountKey:String,claims:LocalAccountOriginClaimStore,authorize:()throws->Void)throws->Selection {
        func needs(_ reason:ResumeReason)throws->Selection {try authorize();return .needsOriginalResume(reason)}
        try authorize();try LocalAccountOriginFiles.directory(root)
        guard LocalStoreCodec.isHash(accountKey),let liveClaims=claims as? LocalKeychainAccountClaims else{throw LocalStoreFailure.claimUnavailable}
        guard let claim=try liveClaims.load(accountKey:accountKey)else{return try needs(.uninitialized)}
        if claim.origin == .nativeSQLite {
            guard claim.phase == .ready else{return try needs(.initializingNative)}
            return .nativeSQLite(try LocalNativeSQLiteOriginReceipt.inspectReady(root:root,accountKey:accountKey,claims:liveClaims,authorize:authorize))
        }
        if claim.origin == .switchingToSQLite{return try needs(.switchingOrigin)}
        if claim.origin == .sqlite {
            return .sqlite(try LocalSQLiteOriginReadReceipt.inspectPublished(root:root,accountKey:accountKey,claims:liveClaims,authorize:authorize))
        }
        guard claim.phase == .ready else{return try needs(.initializingFile)}
        let legacyURL=root.appendingPathComponent(accountKey,isDirectory:true)
        var info=stat()
        if lstat(legacyURL.path,&info) != 0 {
            guard errno==ENOENT else{throw LocalStoreFailure.inaccessible}
            var target=stat();let targetURL=root.appendingPathComponent("gaffer-sqlite-"+accountKey,isDirectory:true)
            if lstat(targetURL.path,&target)==0{return try needs(.unlatchedSQLite)}
            guard errno==ENOENT else{throw LocalStoreFailure.inaccessible};return try needs(.missingLegacyHead)
        }
        let source=try LocalCopiedDirectory044(legacyURL)
        return try source.withAccountLock(create:false) {
            guard try liveClaims.load(accountKey:accountKey)==claim else{throw LocalStoreFailure.staleRevision}
            if try LocalAccountOriginFiles.pointer(root:root,accountKey:accountKey) != nil{return try needs(.conflictingPointer)}
            guard try LocalAccountOriginFiles.legacyAccount(root:root,accountKey:accountKey) != nil else{return try needs(.missingLegacyHead)}
            // The accepted044 observer is data-only; using it does not mint a copied-import receipt.
            _=try LocalLegacyCopyVerifier.inspect(source,format:LocalCopiedStoreFormat(claim:claim))
            try authorize();guard try liveClaims.load(accountKey:accountKey)==claim else{throw LocalStoreFailure.staleRevision}
            return .legacy
        }
    }
}
