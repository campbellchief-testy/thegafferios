import Foundation

typealias PrimitiveValue=LocalJSONValue
struct BackendPrimitiveTestFailure:Error,CustomStringConvertible {let description:String}
/// Independent native test INPUTS. No captured expected world/report/trace and no storage authority.
final class BackendPrimitiveTestSupport {
    typealias V=PrimitiveValue
    let bundleData:Data,countryData:Data,bundle:GameDataBundle,catalogue:LocalCountryCatalogue,base:LocalWorldState
    var checks=0,cases:[String]=[]
    init(bundleURL:URL,catalogueURL:URL)throws {
        bundleData=try Data(contentsOf:bundleURL);countryData=try Data(contentsOf:catalogueURL)
        bundle=try GameDataBundle(data:bundleData);catalogue=try LocalCountryCatalogue(data:countryData)
        base=try LocalWorldFactory(bundle:bundle).create(baseSeed:17,humanClubName:"Primitive Unit FC",country:"England")
    }
    func check(_ condition:@autoclosure ()throws->Bool,_ label:String)throws {guard try condition()else{throw BackendPrimitiveTestFailure(description:label)};checks+=1}
    func test(_ name:String,_ body:()throws->Void)throws {print("CASE \(name)");try body();cases.append(name)}
    func expect<E:Error>(_ type:E.Type,_ label:String,matches:(E)->Bool,_ body:()throws->Void)throws {
        do{try body()}catch let error as E{try check(matches(error),label+" exact case");return}
        catch{throw BackendPrimitiveTestFailure(description:label+" wrong error: \(error)")}
        throw BackendPrimitiveTestFailure(description:label+" did not throw")
    }
    func equalError<E:Error & Equatable>(_ expected:E,_ label:String,_ body:()throws->Void)throws {try expect(E.self,label,matches:{$0==expected},body)}
    func edit(_ input:LocalWorldState,_ body:(inout [String:V])->Void)throws->LocalWorldState {var root=input.state.object!;body(&root);return try LocalWorldState(state:.object(root))}
    func patch(_ input:LocalWorldState,_ path:[String],_ value:V)throws->LocalWorldState {
        func replace(_ current:V,_ keys:ArraySlice<String>)->V {
            guard let key=keys.first else{return value}
            if var list=current.array{let i=Int(key)!;precondition(list.indices.contains(i));list[i]=replace(list[i],keys.dropFirst());return .array(list)}
            var fields=current.object ?? [:];fields[key]=replace(fields[key] ?? .object([:]),keys.dropFirst());return .object(fields)
        }
        return try LocalWorldState(state:replace(input.state,path[...]))
    }
    static func n(_ value:Int)->V{.integer(Int64(value))}
    func select(_ world:inout LocalWorldState,_ club:Int)throws->LocalMatchSelection {
        let raw=try LocalSeasonSelection.selection(world:&world,clubKey:club)
        var individual:[Int:[String:String]]=[:]
        for(key,value)in raw["individual_tactics"]?.object ?? [:]{individual[Int(key)!]=value.object!.mapValues{$0.string!}}
        return LocalMatchSelection(starting:raw["starting"]!.array!.map{Int($0.integer!)},bench:raw["bench"]!.array!.map{Int($0.integer!)},formation:raw["formation"]!.string!,mentality:raw["mentality"]!.string!,tactics:raw["tactics"]!.object!.mapValues{$0.string!},individualTactics:individual)
    }
    func normal()throws->LocalWorldState {var career=LocalLivingCareer(world:base,catalogue:catalogue);try career.ensure();return try career.snapshot()}
    func europe(_ world:LocalWorldState)throws->LocalEuropeanCompetitionState {try LocalEuropeanCompetitionState(world:world,competitionOrder:["European Cup","Cup Winners' Cup","UEFA Cup"].filter{world.state["european_competitions"]?[$0] != nil})}
    func player(_ world:LocalWorldState,_ key:Int)->V?{world.state["players"]?.array?.first{$0["player_key"] == .integer(Int64(key))}}
    func indexed(_ value:V?,_ key:Int)->V?{if let a=value?.array{return a.indices.contains(key) ? a[key]:nil};return value?[String(key)]}
}
