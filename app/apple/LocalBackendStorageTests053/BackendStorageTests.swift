import Foundation
import Darwin

/// No top-level side effects; this program is authored now and must NOT run during test-source porting.
@main enum BackendStorageTests053 {
    static func main() {
        setbuf(stdout,nil)
        do {
            guard CommandLine.arguments.count==3 else{throw Storage053.Failure.assertion("Expected repository root and closed suite mode")}
            let assets=try Storage053.Assets(repo:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)),mode=CommandLine.arguments[2]
            let suites:[(String,(Storage053.Assets)throws->Void)] = [("authority",AuthorityStoreTests053.run),("legacy",LegacyContinuationTests053.run),("named-deletion",NamedDeletionTests053.run),("origin-bootstrap",OriginAndBootstrapTests053.run),("wallet",NamedDeletionTests053.wallet),("game-reentry",GameReentryTests053.run)]
            guard ["--core","--all"].contains(mode) || suites.contains(where:{"--"+$0.0==mode})else{throw Storage053.Failure.assertion("Unknown suite mode")}
            for (name,run) in suites where (mode=="--all" || mode=="--core" && name != "wallet") && name != "game-reentry" || mode=="--"+name {
                print("START053 \(name)");let start=Date();try run(assets);print("END053 \(name) assertions=\(Storage053.assertions) elapsed=\(Date().timeIntervalSince(start))")
            }
            print("PASS053 assertions=\(Storage053.assertions) mode=\(mode) disposable-Mac-native-only")
        }catch{fputs("FAIL053 \(error)\n",stderr);exit(1)}
    }
}
