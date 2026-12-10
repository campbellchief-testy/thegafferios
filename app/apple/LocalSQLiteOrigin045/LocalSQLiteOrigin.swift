import Foundation

/// Live-origin receipt, not a copied-import receipt or a caller-supplied ownership flag.
/// Only inspectPublished can call the private constructor after actual production-role reads.
internal struct LocalSQLiteOriginReadReceipt {
    let root:URL
    let format:LocalCopiedStoreFormat
    let pointer:Data
    let claims:LocalKeychainAccountClaims
    private let anchor:LocalSQLiteOriginAnchor
    private init(root:URL,format:LocalCopiedStoreFormat,pointer:Data,claims:LocalKeychainAccountClaims,anchor:LocalSQLiteOriginAnchor){self.root=root;self.format=format;self.pointer=pointer;self.claims=claims;self.anchor=anchor}

    static func inspectPublished(root:URL,accountKey:String,claims:LocalKeychainAccountClaims,authorize:()throws->Void)throws->Self {
        try authorize();try LocalAccountOriginFiles.directory(root)
        guard let initial=try claims.load(accountKey:accountKey),initial.origin == .sqlite,initial.phase == .ready,let anchor=initial.sqliteAnchor else{throw LocalStoreFailure.claimUnavailable}
        let sourceURL=try LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey),targetURL=try LocalAccountOriginFiles.target(root:root,accountKey:accountKey)
        let source=try LocalCopiedDirectory044(sourceURL),target=try LocalCopiedDirectory044(targetURL)
        return try source.withAccountLock(create:false) {
            try target.withAccountLock(create:false) {
                guard try claims.load(accountKey:accountKey)==initial else{throw LocalStoreFailure.staleRevision}
                try LocalAccountOriginFiles.requireCompletePointer(root:root,accountKey:accountKey)
                guard let pointer=try LocalAccountOriginFiles.pointer(root:root,accountKey:accountKey),GameDataBundle.hash(pointer)==anchor.pointerSHA256,
                      pointer == (try anchor.pointerBytes(accountKey:accountKey,genesisID:initial.genesisID))else{throw LocalStoreFailure.corrupt}
                let format=try LocalCopiedStoreFormat(data:pointer)
                guard format.accountKey==accountKey,format.genesisID==initial.genesisID,format.sourceRevision==anchor.revision,format.sourceHeadHash==anchor.headHash else{throw LocalStoreFailure.corrupt}
                // Existing ONLY, production Complete policy. No SQL creation/import/claim acknowledgement.
                let db=try LocalSQLiteConnection(atTrustedURL:targetURL.appendingPathComponent("game.sqlite"),creationPolicy:.openExisting,protection:.complete)
                do {
                    try db.withReadTransaction {
                        guard !(try db.isLogicallyEmptyAndForeignKeysValid()),try db.metadata()==SQLiteMetadata(accountKey:accountKey,genesisID:initial.genesisID,importRevision:anchor.revision,importHash:anchor.headHash,migrationComplete:true),let row=try db.head(.current)else{throw LocalStoreFailure.corrupt}
                        let head=try LocalSQLiteHeadCodec.decode(row)
                        guard head.accountKey==accountKey,head.genesisID==initial.genesisID,head.revision>=anchor.revision else{throw LocalStoreFailure.corrupt}
                        if head.revision==initial.revision {guard row.hash==initial.headHash else{throw LocalStoreFailure.corrupt}}
                        else {
                            guard head.revision==initial.revision+1,head.previousRevision==initial.revision,head.previousHash==initial.headHash,
                                  let prior=try db.head(.predecessor),prior.revision==initial.revision,prior.hash==initial.headHash else{throw LocalStoreFailure.corrupt}
                            // Actual transition/durability/witness recovery remains the existing S2 ready responsibility.
                        }
                    }
                    try db.close()
                }catch{try? db.close();throw error}
                try authorize()
                guard try claims.load(accountKey:accountKey)==initial,try LocalAccountOriginFiles.pointer(root:root,accountKey:accountKey)==pointer else{throw LocalStoreFailure.staleRevision}
                try source.recheck();try target.recheck()
                return Self(root:root,format:format,pointer:pointer,claims:claims,anchor:anchor)
            }
        }
    }
    /// Called with the existing target flock held BEFORE any SQLite handle is opened.
    /// Never takes the legacy flock in inverse order. The completed marker fences legacy writers.
    func validateUnderTargetLock()throws {
        try LocalAccountOriginFiles.directory(root)
        _=try LocalAccountOriginFiles.target(root:root,accountKey:format.accountKey)
        guard let claim=try claims.load(accountKey:format.accountKey),claim.origin == .sqlite,claim.phase == .ready,claim.genesisID==format.genesisID,claim.sqliteAnchor==anchor,claim.revision>=anchor.revision else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.requireCompletePointer(root:root,accountKey:format.accountKey)
        guard try LocalAccountOriginFiles.pointer(root:root,accountKey:format.accountKey)==pointer,GameDataBundle.hash(pointer)==anchor.pointerSHA256 else{throw LocalStoreFailure.corrupt}
    }
    /// Target lock held; completed origin fences source writers. Never acquire source flock in reverse order.
    func requireNoLegacyArchive(careerID:String)throws {
        guard LocalStoreCodec.isID(careerID)else{throw LocalStoreFailure.invalidInput}
        try validateUnderTargetLock()
        let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:format.accountKey)),prefix="career-"+careerID+"-"
        let names=try source.names()
        guard !names.contains(where:{$0.hasPrefix(prefix) && $0.hasSuffix(".json")})else{throw LocalSQLiteActivationFailure.needsArchivePolicy}
        try source.recheck()
    }
    func accepts(_ claim:LocalAccountClaim)->Bool {claim.accountKey==format.accountKey && claim.genesisID==format.genesisID && claim.origin == .sqlite && claim.phase == .ready && claim.sqliteAnchor==anchor}
    func makeStore()throws->LocalSQLiteGameStore {try LocalSQLiteGameStore(liveOrigin:self)}
}

/// Separate no-anchor native origin. Only actual initializing-original or coherent ready factories construct it.
internal struct LocalNativeSQLiteOriginReceipt {
    let root:URL,accountKey:String,genesisID:String
    let claims:LocalKeychainAccountClaims
    private let opening:Bool
    var permitsOriginalOpening:Bool{opening}
    private init(root:URL,claim:LocalAccountClaim,claims:LocalKeychainAccountClaims,opening:Bool){self.root=root;accountKey=claim.accountKey;genesisID=claim.genesisID;self.claims=claims;self.opening=opening}
    static func openingOriginal(root:URL,original:LocalAccountClaim,claims:LocalKeychainAccountClaims)throws->Self {
        guard original.origin == .nativeSQLite,original.phase == .initializing,original.sqliteAnchor==nil,let actual=try claims.load(accountKey:original.accountKey),actual.origin == .nativeSQLite,actual.genesisID==original.genesisID,
              actual==original || (actual.phase == .ready && actual.revision==1)else{throw LocalStoreFailure.claimUnavailable}
        try LocalAccountOriginFiles.requireCompleteDirectory(root)
        try LocalAccountOriginFiles.requireCompleteDirectory(LocalAccountOriginFiles.target(root:root,accountKey:original.accountKey))
        try LocalAccountOriginFiles.requireCompleteDirectory(LocalAccountOriginFiles.legacy(root:root,accountKey:original.accountKey))
        try LocalAccountOriginFiles.requireEmptyNativeDirectory(LocalAccountOriginFiles.legacy(root:root,accountKey:original.accountKey))
        return Self(root:root,claim:original,claims:claims,opening:true)
    }
    static func inspectReady(root:URL,accountKey:String,claims:LocalKeychainAccountClaims,authorize:()throws->Void)throws->Self {
        try authorize();try LocalAccountOriginFiles.requireCompleteDirectory(root)
        guard let initial=try claims.load(accountKey:accountKey),initial.origin == .nativeSQLite,initial.phase == .ready,initial.sqliteAnchor==nil else{throw LocalStoreFailure.claimUnavailable}
        let source=try LocalCopiedDirectory044(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey)),target=try LocalCopiedDirectory044(LocalAccountOriginFiles.target(root:root,accountKey:accountKey))
        return try source.withAccountLock(create:false){try target.withAccountLock(create:false){
            try LocalAccountOriginFiles.requireCompleteDirectory(source.url);try LocalAccountOriginFiles.requireEmptyNativeDirectory(source.url);try LocalAccountOriginFiles.requireCompleteDirectory(target.url)
            guard try claims.load(accountKey:accountKey)==initial else{throw LocalStoreFailure.staleRevision}
            let db=try LocalSQLiteConnection(atTrustedURL:target.url.appendingPathComponent("game.sqlite"),creationPolicy:.openExisting,protection:.complete)
            do{try db.withReadTransaction{
                guard try db.metadata()==SQLiteMetadata(accountKey:accountKey,genesisID:initial.genesisID,importRevision:nil,importHash:nil,migrationComplete:false),let row=try db.head(.current)else{throw LocalStoreFailure.corrupt}
                let head=try LocalSQLiteHeadCodec.decode(row)
                guard head.accountKey==accountKey,head.genesisID==initial.genesisID else{throw LocalStoreFailure.corrupt}
                if head.revision==initial.revision{guard row.hash==initial.headHash else{throw LocalStoreFailure.corrupt}}
                else{guard head.revision==initial.revision+1,head.previousHash==initial.headHash,let p=try db.head(.predecessor),p.revision==initial.revision,p.hash==initial.headHash else{throw LocalStoreFailure.corrupt}}
            };try db.close()}catch{try? db.close();throw error}
            try authorize();guard try claims.load(accountKey:accountKey)==initial else{throw LocalStoreFailure.staleRevision}
            try source.recheck();try target.recheck()
            return Self(root:root,claim:initial,claims:claims,opening:false)
        }}
    }
    func accepts(_ claim:LocalAccountClaim)->Bool {claim.accountKey==accountKey && claim.genesisID==genesisID && claim.origin == .nativeSQLite && claim.sqliteAnchor==nil && (claim.phase == .ready || opening)}
    func validateUnderTargetLock()throws {
        try LocalAccountOriginFiles.requireCompleteDirectory(root)
        try LocalAccountOriginFiles.requireCompleteDirectory(LocalAccountOriginFiles.target(root:root,accountKey:accountKey))
        try LocalAccountOriginFiles.requireCompleteDirectory(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey))
        try LocalAccountOriginFiles.requireEmptyNativeDirectory(LocalAccountOriginFiles.legacy(root:root,accountKey:accountKey))
        guard let claim=try claims.load(accountKey:accountKey),accepts(claim)else{throw LocalStoreFailure.claimUnavailable}
    }
    func makeStore()throws->LocalSQLiteGameStore {try LocalSQLiteGameStore(nativeOrigin:self)}
}
