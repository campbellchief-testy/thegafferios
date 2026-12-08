import Foundation

@main struct WeeklyEconomyBranchTests {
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
            guard actual == expected else { throw Failure.failed(path+" expected \(expected) actual \(actual)") }; checks += 1
        }
    }
    static func main() { do { try run() } catch { FileHandle.standardError.write(Data("FAIL \(error)\n".utf8)); exit(1) } }
    static func run() throws {
        let data = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
        try check(GameDataBundle.hash(data) == "a1705c610fd604780d8dc350e6caf5c289d87fbc747fa2cb3a423fe00e198657","exact actual source branch oracle")
        let oracle = try LocalJSONValue.decode(data,maximumBytes:67_108_864)
        try check(oracle["schema_version"]?.integer == 1,"schema")
        try check(oracle["oracle"]?["commit"]?.string == "3bb0dc5576841afe3cd68cf4910514b552dc1c67","actual source")
        let fields: Set<String> = ["opening_balance","closing_balance","market_tick","entries","transfer_budget_minor_units","wage_budget_minor_units","weekly_payroll_minor_units","wage_variance_minor_units","chairman_warning","computer_transfers"]
        var cases = 0, fundingAtPriorTick = 0, branchEntries = 0
        for record in oracle["cases"]!.array! {
            let id = record["id"]!.string!, before = try LocalWorldState(state:record["input"]!["world"]!), bytes = try before.encoded()
            try check(GameDataBundle.hash(before.state.encoded()) == record["pre_world_sha256"]!.string!,id+" exact declared input")
            try check(record["float_count"]?.integer == 0,id+" source observed numeric types")
            var world = before
            let finance = try LocalWeeklyEconomy.processWeeklyTick(world:&world)
            try check(Set(finance.object!.keys) == fields,id+" ten source finance keys")
            try compare(finance,record["expected_finance"]!,path:id+".finance")
            try compare(world.state,record["expected_world"]!,path:id+".world")
            try check(GameDataBundle.hash(world.state.encoded()) == record["canonical_sha256"]!.string!,id+" full world canonical")
            try check(GameDataBundle.hash(finance.encoded()) == record["finance_sha256"]!.string!,id+" full finance canonical")
            try check(before.encoded() == bytes,id+" original value unchanged")
            let ledger = world.state["economy"]!["ledger"]!.array!, observed = record["observed"]!
            try check(ledger.count == observed["ledger_count"]!.integer.map(Int.init),id+" ledger cap/count")
            let beforePlayers = Dictionary(uniqueKeysWithValues:before.state["players"]!.array!.map { ($0["player_key"]!.integer!,$0) })
            let changed: [LocalJSONValue] = world.state["players"]!.array!.compactMap { p in
                let key = p["player_key"]!.integer!, old = beforePlayers[key]!
                return p["club_key"] == old["club_key"] ? nil : .object(["player_key":.integer(key),"before":old["club_key"]!,"after":p["club_key"]!])
            }
            try compare(.array(changed),observed["changed_owners"]!,path:id+".actual ownership effects")
            for entry in observed["new_required_branch_entries"]!.array! {
                try check(ledger.contains(entry),id+" actual required branch entry")
                if entry["tick"]!.integer! < finance["market_tick"]!.integer! {
                    try check(!(finance["entries"]!.array!).contains(entry),id+" prior-tick funding excluded from current-tick finance entries")
                    fundingAtPriorTick += 1
                }
                branchEntries += 1
            }
            for field in ["calendar","fixtures","tables","match_reports"] { try check(world.state[field] == before.state[field],id+" unchanged match section "+field) }
            if id == "model1-null-defaults-ledger-cap" {
                try check(ledger.count == 260 && world.state["economy"]?["financial_model_version"]?.integer == 2,"actual legacy model and ledger cap")
                try check(world.state["economy"]?["transfer_history"]?.array != nil,"actual null history normalization")
            }
            cases += 1
        }
        try check(cases == 7 && branchEntries == 6 && fundingAtPriorTick == 2,"all seven source branches plus both tick0 funding entries")
        print("PASS local weekly branches: \(checks) checks; \(cases) complete worlds/finance; \(fundingAtPriorTick) prior-tick funding effects")
    }
}
