import Foundation

@main enum BackendPrimitiveTests054 {
    static func main()throws {
        setbuf(stdout,nil)
        guard (3...4).contains(CommandLine.arguments.count)else{throw BackendPrimitiveTestFailure(description:"usage: primitives-tests world-input countries-input [all|core|kernel|competition]")}
        let group=CommandLine.arguments.count==4 ? CommandLine.arguments[3]:"all"
        guard ["all","core","kernel","competition"].contains(group)else{throw BackendPrimitiveTestFailure(description:"unknown native unit group")}
        print("INPUT native factory from accepted resources; no PHP expected outputs")
        let t=try BackendPrimitiveTestSupport(bundleURL:URL(fileURLWithPath:CommandLine.arguments[1]),catalogueURL:URL(fileURLWithPath:CommandLine.arguments[2]))
        if group=="all" || group=="core"{try CoreFactoryTests.run(t)}
        if group=="all" || group=="kernel"{try SelectionAndKernelTests.run(t)}
        if group=="all" || group=="competition"{try CompetitionDevelopmentTests.run(t)}
        print(String(data:try JSONSerialization.data(withJSONObject:["status":"PASS","group":group,"checks":t.checks,"cases":t.cases,"PHP_comparison":false],options:[.sortedKeys]),encoding:.utf8)!)
    }
}
