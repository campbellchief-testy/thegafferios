import Foundation
import Darwin

/// Disposable native store proof only. No Apple provider, Keychain claim store or official profile is constructed.
@main enum AppleIdentityWalletTests079 {
    typealias T=Storage053

    static func main() {
        setbuf(stdout,nil)
        do {
            guard CommandLine.arguments.count==2 else{throw T.Failure.assertion("Expected repository root")}
            let assets=try T.Assets(repo:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
            let h=try T.Harness(assets);defer{h.close()}
            _=try h.create();_=try h.create(id:T.second,name:"Returning account proof")
            let fresh=try h.store.captureCurrent()
            try T.check(fresh.account.balance==500 && fresh.account.ledger.count==1,"original grant is exactly 500 once")

            _=try h.authority.beginPaidLoad(careerID:T.career,expectedAccountRevision:fresh.account.revision,authorize:{})
            let charged=try h.store.captureCurrent(),claim=try h.claims.exported(),evidence=try h.evidence()
            try T.check(charged.account.balance==499 && charged.account.ledger.count==2,"first ordinary paid load demonstrates 500 to 499")

            // Releasing all app-owned store/authority references models loss of access; reopening is inspect-only.
            try h.reopen();let returned=try h.store.openAccount(),after=try h.store.captureCurrent()
            try T.check(returned.balance==499 && returned.ledger==charged.account.ledger,"returning open never tops up")
            try T.check(after.account.balance==charged.account.balance && after.account.ledger==charged.account.ledger && after.currentReference==charged.currentReference,"credits ledger and current selection survive access release")
            try T.check(try h.claims.exported()==claim && h.evidence()==evidence,"claim and all durable account bytes remain unchanged")
            print("PASS079 wallet assertions=\(T.assertions) disposablePOSIX/noApple/noKeychain/noOfficialProfile")
        }catch{fputs("FAIL079 \(error)\n",stderr);exit(1)}
    }
}
