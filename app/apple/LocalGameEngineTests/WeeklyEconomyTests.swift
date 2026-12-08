import Foundation

@main struct WeeklyEconomyTests {
    enum Failure: Error { case failed(String) }
    static var checks = 0
    static func check(_ condition: @autoclosure () throws -> Bool, _ label: String) throws {
        guard try condition() else { throw Failure.failed(label) }; checks += 1
    }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, path: String) throws {
        switch (actual,expected) {
        case (.object(let a),.object(let b)):
            try check(Set(a.keys) == Set(b.keys),path+" keys")
            for key in b.keys.sorted() { try compare(a[key]!,b[key]!,path:path+"."+key) }
        case (.array(let a),.array(let b)):
            try check(a.count == b.count,path+" length")
            for i in b.indices { try compare(a[i],b[i],path:path+"[\(i)]") }
        default:
            guard actual == expected else { throw Failure.failed(path+" scalar expected \(expected) actual \(actual)") }; checks += 1
        }
    }
    static func main() { do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) } }
    static func run() throws {
        let data = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
        try check(GameDataBundle.hash(data) == "4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7","actual D fixture pin")
        let oracle = try LocalJSONValue.decode(data,maximumBytes:33_554_432)
        try check(oracle["schema_version"]?.integer == 1,"fixture schema")
        try check(oracle["oracle"]?["commit"]?.string == "3bb0dc5576841afe3cd68cf4910514b552dc1c67","actual source")
        var totalTransfers = 0, cases = 0
        let fields: Set<String> = ["opening_balance","closing_balance","market_tick","entries","transfer_budget_minor_units","wage_budget_minor_units","weekly_payroll_minor_units","wage_variance_minor_units","chairman_warning","computer_transfers"]
        for record in oracle["cases"]!.array! {
            let id = record["id"]!.string!, before = try LocalWorldState(state:record["expected_post_match_world"]!), originalBytes = try before.encoded()
            try check(GameDataBundle.hash(before.state.encoded()) == record["post_match_sha256"]!.string!,"controlled source component input "+id)
            var world = before
            let finance = try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            try check(Set(finance.object!.keys) == fields,"exact ten finance fields")
            try compare(finance,record["expected_weekly_return"]!,path:id+".finance")
            try compare(world.state,record["expected_post_weekly_world"]!,path:id+".world")
            try check(GameDataBundle.hash(world.state.encoded()) == record["post_weekly_sha256"]!.string!,"complete world canonical hash")
            try check(before.encoded() == originalBytes,"input value untouched")
            for field in ["calendar","fixtures","tables","match_reports"] { try check(world.state[field] == before.state[field],"weekly does not alter match/calendar "+field) }
            totalTransfers += finance["computer_transfers"]!.array!.count
            var repeatWorld = before
            let repeatFinance = try LocalWeeklyEconomy.processWeeklyTick(world:&repeatWorld)
            try check(repeatWorld == world && repeatFinance == finance,"fresh value repeated deterministic")
            // Source weekly is not idempotent; once-only command admission belongs to local storage later.
            let tick = world.state["economy"]!["market_tick"]!.integer!
            _ = try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            try check(world.state["economy"]!["market_tick"]?.integer == tick+1,"same-world second call advances another weekly tick")
            cases += 1
        }
        for row in oracle["interest_cases"]!.array! { try check(LocalClubFinance.interest(Int(row["cash_minor_units"]!.integer!)) == Int(row["expected_interest_minor_units"]!.integer!),"actual source interest primitive") }
        try check(cases == 3 && totalTransfers == 7,"three full cases and seven actual computer transfers")
        var invalid = try LocalWorldState(state:.object(["players":.array([]),"clubs":.array([])])), rejected = false
        let original = invalid
        do { _ = try LocalWeeklyEconomy.processWeeklyTick(world:&invalid) } catch LocalWeeklyEconomy.Failure.malformedWorld { rejected = true }
        try check(rejected && invalid == original,"invalid input rejected without mutation")
        print("PASS local weekly economy: \(checks) checks; \(cases) complete worlds and finance; \(totalTransfers) actual AI transfers")
    }
}
