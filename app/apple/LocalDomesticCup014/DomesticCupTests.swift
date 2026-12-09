import Foundation
import CryptoKit
import Darwin

/// Reads only complete actual-PHP cases extracted by the dedicated development runner.
@main struct DomesticCupTests {
    enum TestFailure: Error { case failed(String) }
    static var checks = 0
    static func check(_ value: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try value() else { throw TestFailure.failed(message) };checks += 1
    }
    static func hash(_ value: LocalJSONValue) throws -> String {
        SHA256.hash(data:try value.encoded()).map { String(format:"%02x",$0) }.joined()
    }
    static func load(_ url: URL) throws -> LocalJSONValue {
        // Each extracted case has one full preworld plus complete postworlds, never the entire fixture tree.
        try LocalJSONValue.decode(Data(contentsOf:url))
    }
    static func compare(_ actual: LocalJSONValue, _ expected: LocalJSONValue, _ path: String) throws {
        switch (actual,expected) {
        case let (.object(a),.object(e)):
            try check(Set(a.keys)==Set(e.keys),"object keys differ at \(path)")
            for k in e.keys.sorted() { try compare(a[k]!,e[k]!,path+"."+k) }
        case let (.array(a),.array(e)):
            try check(a.count==e.count,"array count differs at \(path): \(a.count)/\(e.count)")
            for i in e.indices { try compare(a[i],e[i],path+"[\(i)]") }
        default: try check(actual==expected,"typed value differs at \(path)")
        }
    }
    static func apply(_ operation: String, _ world: LocalWorldState) throws -> LocalWorldState {
        switch operation {
        case "refreshEntryRounds":return try LocalDomesticCupRuntime.refreshEntryRounds(world:world)
        case "ensureInitialDraws":return try LocalDomesticCupRuntime.ensureInitialDraws(world:world)
        case "advanceCompletedRounds":return try LocalDomesticCupRuntime.advanceCompletedRounds(world:world)
        default:throw TestFailure.failed("unknown captured source operation")
        }
    }
    static func runCase(_ row: LocalJSONValue) throws {
        let id=row["id"]!.string!
        print("START case \(id)");fflush(stdout)
        var world=try LocalWorldState(state:row["input_world"]!)
        try check(hash(world.state)==row["input_world_sha256"]!.string!,"exact reconstructed full preworld \(id)")
        for step in row["steps"]!.array! {
            let operation=step["operation"]!.string!,before=try world.encoded()
            print("START step \(id).\(operation)");fflush(stdout)
            try check(hash(world.state)==step["before_world_sha256"]!.string!,"source-ordered input hash \(id).\(operation)")
            let result=try apply(operation,world)
            try check(world.encoded()==before,"value API input unchanged \(id).\(operation)")
            try check(step["expected_return"] == .null,"actual PHP mutator void return")
            try compare(result.state,step["expected_world"]!,id+"."+operation)
            try check(hash(result.state)==step["world_sha256"]!.string!,"whole canonical world hash \(id).\(operation)")
            // No invented float coverage; actual source metadata is explicit and remains normative.
            try check(step["float_count"]?.integer==Int64(step["float_paths"]!.array!.count),"honest source float metadata")
            print("PASS step \(id).\(operation)");fflush(stdout)
            world=result
        }
        print("PASS case \(id); full worlds/key types/arrays/canonical hashes");fflush(stdout)
    }
    static func rejects(_ body: () throws -> Void, _ message: String) throws {
        do { try body();throw TestFailure.failed("accepted malformed adapter: "+message) }
        catch is LocalDomesticCupRuntime.Failure { checks += 1 }
    }
    static func adapterControls(_ genuine: LocalWorldState) throws {
        try rejects({_ = try LocalDomesticCupRuntime.isFinal(fixture:.array([]))},"fixture is not an object")
        try rejects({_ = try LocalDomesticCupRuntime.isFinal(fixture:.object(["competition":.bool(true)]))},"non-string competition adapter")
        var malformed=genuine.state.object!;malformed["fixtures"] = .bool(false)
        let bad=try LocalWorldState(state:.object(malformed)),before=try bad.encoded()
        try rejects({_ = try LocalDomesticCupRuntime.ensureInitialDraws(world:bad)},"fixture container")
        try check(bad.encoded()==before,"malformed adapter publishes no replacement world")
        try check(!LocalDomesticCupRuntime.isFinal(fixture:.object([:])),"missing competition source false")
        try check(!LocalDomesticCupRuntime.isWatchableFinal(fixture:.object(["competition":.string("Unknown"),"is_final":.bool(true)])),"unknown final source false")
        let minimal=try LocalWorldState(state:.object(["unrelated":.integer(19)]))
        try check(LocalDomesticCupRuntime.reservedRounds(world:minimal,competition:"Unknown").isEmpty,"unknown reservation returns empty without inspecting unrelated world")
    }
    static func main() throws {
        setbuf(stdout,nil)
        let directory=URL(fileURLWithPath:CommandLine.arguments[1]),metadata=try load(directory.appendingPathComponent("reads.json"))
        let contexts=try load(directory.appendingPathComponent("contexts.json"))
        for context in contexts.array! {
            try check(hash(context["world"]!)==context["canonical_sha256"]!.string!,"actual accepted input context canonical hash")
        }
        for url in try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil).filter({$0.lastPathComponent.hasPrefix("case-")}).sorted(by:{$0.lastPathComponent<$1.lastPathComponent}) {
            try autoreleasepool { try runCase(load(url)) }
        }
        for row in metadata["predicates"]!.array! {
            let fixture=row["fixture"]!,before=try fixture.encoded()
            try check(LocalJSONValue.bool(LocalDomesticCupRuntime.isFinal(fixture:fixture))==row["is_final"]!,"actual PHP final predicate")
            try check(LocalJSONValue.bool(LocalDomesticCupRuntime.isWatchableFinal(fixture:fixture))==row["is_watchable_final"]!,"actual PHP watchable exclusions")
            try check(fixture.encoded()==before,"read predicate input unchanged")
        }
        let genuine=try LocalWorldState(state:contexts.array![0]["world"]!)
        for row in metadata["reserved"]!.array! {
            var state=genuine.state.object!,calendar=state["calendar"]!.object!;calendar["season"]=row["season"];state["calendar"] = .object(calendar)
            let world=try LocalWorldState(state:.object(state)),before=try world.encoded()
            try compare(.array(LocalDomesticCupRuntime.reservedRounds(world:world,competition:row["competition"]!.string!)),row["expected"]!,"reserved")
            try check(world.encoded()==before,"reserved dates input unchanged")
        }
        try adapterControls(genuine)
        print("PASS DomesticCup014 \(checks) typed/canonical/full-world/read-only/strict-adapter checks; unselected developer domain only")
    }
}
