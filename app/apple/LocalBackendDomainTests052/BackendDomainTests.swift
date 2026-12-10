import Foundation

@main enum BackendDomainTests052 {
    static func main()throws {
        setbuf(stdout,nil)
        guard (3...4).contains(CommandLine.arguments.count) else{throw BackendDomainTestFailure(description:"usage: domains-tests world-resource country-resource [all|economy|season|managed|reads]")}
        print("INPUT native WorldFactory from accepted resources; no expected-output corpus")
        let support=try BackendDomainTestSupport(bundleURL:URL(fileURLWithPath:CommandLine.arguments[1]),catalogueURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        let group=CommandLine.arguments.count==4 ? CommandLine.arguments[3]:"all"
        guard ["all","economy","season","managed","reads"].contains(group)else{throw BackendDomainTestFailure(description:"unknown unit group")}
        if group=="all" || group=="economy"{try EconomyLivingCommandTests.run(support)}
        if group=="all" || group=="season"{try SeasonAnnualTests.run(support)}
        if group=="all" || group=="managed"{try ManagedAndIntervalTests.run(support)}
        if group=="all" || group=="reads"{try ReadLiveSetupTests.run(support)}
        let result:[String:Any]=["status":"PASS","group":group,"checks":support.checks,"cases":support.cases,"PHP_comparison":false]
        print(String(data:try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys]),encoding:.utf8)!)
    }
}
