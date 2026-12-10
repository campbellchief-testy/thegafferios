import Foundation

/// Future native-unit entry point. This source phase does not execute this file.
@main enum BackendCommandTests055 {
    static func main() throws {
        setbuf(stdout,nil)
        guard (3...4).contains(CommandLine.arguments.count) else {
            throw BackendDomainTestFailure(description:"usage: commands-tests world-resource country-resource [all|negotiation|living]")
        }
        let group = CommandLine.arguments.count == 4 ? CommandLine.arguments[3]:"all"
        guard ["all","negotiation","living"].contains(group) else { throw BackendDomainTestFailure(description:"unknown command test group") }
        print("INPUT native WorldFactory; explicit branch inputs; no oracle corpus or live profiles")
        let support = try BackendDomainTestSupport(bundleURL:URL(fileURLWithPath:CommandLine.arguments[1]),catalogueURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        if group == "all" || group == "negotiation" { try NegotiationBudgetTests.run(support) }
        if group == "all" || group == "living" { try LivingProgressionTests.run(support) }
        let result:[String:Any] = ["status":"PASS","group":group,"checks":support.checks,"cases":support.cases,"PHP_comparison":false,"live_storage":false]
        print(String(data:try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys]),encoding:.utf8)!)
    }
}
