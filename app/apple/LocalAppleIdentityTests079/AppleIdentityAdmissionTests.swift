import Foundation

@main enum AppleIdentityAdmissionTests079 {
    typealias A=LocalAppleIdentityAdmission079
    static var assertions=0
    static func check(_ value:@autoclosure()->Bool,_ label:String)throws {guard value()else{throw Failure.assertion(label)};assertions+=1}
    enum Failure:Error {case assertion(String)}

    static func main()throws {
        for state in A.StorageEvidence.allCases {try check(A.decide(credential:.noCurrentProfile,storage:state) == .blocked("nativeIdentityRequired"),"missing marker never creates or resumes")}
        for credential in [A.CredentialEvidence.cachedCurrentProfile,.interactiveAppleSubject] {
            try check(A.decide(credential:credential,storage:.ready) == .inspectReady,"ready profile inspect only")
            try check(A.decide(credential:credential,storage:.initializingNative) == .resumeOriginal,"interrupted native opening resumes")
            try check(A.decide(credential:credential,storage:.legacy) == .blocked("sqliteMigrationRequired"),"legacy remains blocked")
            try check(A.decide(credential:credential,storage:.switching) == .blocked("sqliteRecoveryRequired"),"switching remains blocked")
            try check(A.decide(credential:credential,storage:.incompatibleOrCorrupt) == .blocked("sqliteRecoveryRequired"),"unsafe storage remains blocked")
        }
        try check(A.decide(credential:.cachedCurrentProfile,storage:.emptyWithoutClaim) == .blocked("sqliteInitializationRequired"),"cached marker cannot mint account")
        try check(A.decide(credential:.interactiveAppleSubject,storage:.emptyWithoutClaim) == .initializeFresh,"interactive subject may enter one original opening")
        print("PASS079 admission assertions=\(assertions) noApple/noKeychain/noProfileIO")
    }
}
