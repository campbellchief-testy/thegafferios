import Foundation

/// Future independent native competition units. No computation is executed by this authoring phase.
@main enum BackendCompetitionTests057 {
    static func main()throws {
        setbuf(stdout,nil)
        guard (3...4).contains(CommandLine.arguments.count) else { throw BackendDomainTestFailure(description:"usage: competition-tests world-resource country-resource [all|europe|cpu]") }
        let group = CommandLine.arguments.count == 4 ? CommandLine.arguments[3]:"all"
        guard ["all","europe","cpu"].contains(group) else { throw BackendDomainTestFailure(description:"unknown competition group") }
        let t = try BackendDomainTestSupport(bundleURL:URL(fileURLWithPath:CommandLine.arguments[1]),catalogueURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        print("INPUT native WorldFactory plus declared played fixture facts; no PHP expected worlds")
        if group == "all" || group == "europe" { try EuropeanStageTests.run(t) }
        if group == "all" || group == "cpu" { try CPUCompetitionDayTests.run(t) }
        let result:[String:Any] = ["status":"PASS","group":group,"checks":t.checks,"cases":t.cases,"PHP_comparison":false,"live_storage":false]
        print(String(data:try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys]),encoding:.utf8)!)
    }
}
