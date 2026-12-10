import Foundation

typealias DomainValue=LocalJSONValue
struct BackendDomainTestFailure:Error,CustomStringConvertible {let description:String}
/// Native test inputs only. No PHP corpus, expected-state loader, storage or account authority.
final class BackendDomainTestSupport {
    typealias V=DomainValue
    let bundle:GameDataBundle,catalogue:LocalCountryCatalogue,base:LocalWorldState
    var checks=0
    var cases:[String]=[]
    init(bundleURL:URL,catalogueURL:URL)throws {
        bundle=try GameDataBundle(fileURL:bundleURL);catalogue=try LocalCountryCatalogue(fileURL:catalogueURL)
        base=try LocalWorldFactory(bundle:bundle).create(baseSeed:90210,humanClubName:"Native Domains Unit FC",country:"England")
    }
    func check(_ condition:@autoclosure ()throws->Bool,_ label:String)throws {
        guard try condition()else{throw BackendDomainTestFailure(description:label)};checks+=1
    }
    func expect<E:Error & Equatable>(_ expected:E,_ label:String,_ body:()throws->Void)throws {
        do{try body()}catch let error as E{try check(error==expected,label+" exact error");return}
        catch{throw BackendDomainTestFailure(description:label+" wrong error: \(error)")}
        throw BackendDomainTestFailure(description:label+" did not throw")
    }
    func test(_ name:String,_ body:()throws->Void)throws {print("CASE \(name)");try body();cases.append(name)}
    static func n(_ value:Int)->V{.integer(Int64(value))}
    func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState {
        var root=input.state.object!;body(&root);return try LocalWorldState(state:.object(root))
    }
    func patch(_ input:LocalWorldState,_ path:[String],_ value:V)throws->LocalWorldState {
        func replacing(_ node:V,_ path:ArraySlice<String>)->V {
            guard let key=path.first else{return value}
            if var rows=node.array {let index=Int(key)!;precondition(rows.indices.contains(index));rows[index]=replacing(rows[index],path.dropFirst());return .array(rows)}
            var fields=node.object ?? [:];fields[key]=replacing(fields[key] ?? .object([:]),path.dropFirst());return .object(fields)
        }
        return try LocalWorldState(state:replacing(input.state,path[...]))
    }
    /// Actual normalization is future INPUT preparation, never an expected-output oracle.
    func normal()throws->LocalWorldState {
        var career=LocalLivingCareer(world:base,catalogue:catalogue);try career.ensure();return try career.snapshot()
    }
    func europe(_ world:LocalWorldState)throws->LocalEuropeanCompetitionState {
        let order=["European Cup","Cup Winners' Cup","UEFA Cup"].filter{world.state["european_competitions"]?[$0] != nil}
        return try LocalEuropeanCompetitionState(world:world,competitionOrder:order)
    }
    func cups(_ world:LocalWorldState)->[String]{["FA Cup","League Cup"].filter{world.state["cups"]?[$0] != nil}}
    func economy(_ world:LocalWorldState,order:[String]=[])throws->LocalEconomyCommandState {try LocalEconomyCommandState(world:world,rejectedOfferOrder:order)}
    func living(_ world:LocalWorldState)throws->LocalLivingCommandState {try LocalLivingCommandState(european:europe(world),cupOrder:cups(world),planOrder:[])}
    func selection(_ world:inout LocalWorldState)throws->LocalMatchSelection {
        let raw=try LocalSeasonSelection.selection(world:&world,clubKey:Int(world.state["human_club_key"]!.integer!))
        return LocalMatchSelection(starting:raw["starting"]!.array!.map{Int($0.integer!)},bench:raw["bench"]!.array!.map{Int($0.integer!)},formation:raw["formation"]!.string!,mentality:raw["mentality"]!.string!,tactics:raw["tactics"]!.object!.mapValues{$0.string!},userControlled:true)
    }
    func player(_ world:LocalWorldState,_ key:Int)->V?{world.state["players"]?.array?.first{$0["player_key"] == Self.n(key)}}
}
