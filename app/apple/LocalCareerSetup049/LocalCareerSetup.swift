import Foundation

/// Pure career-setup DATA projection. No factory, world, account, persistence or transport side effects.
public enum LocalCareerSetup {
    public enum Failure:Error,Equatable {case malformedBundle,unsupportedShape,arithmeticOverflow}
    public static func project(bundle:GameDataBundle,catalogue:LocalCountryCatalogue)throws->LocalJSONValue {
        guard let clubs=bundle.value["clubs"]?.object,let squads=bundle.value["squads"]?.object else{throw Failure.malformedBundle}
        // Source controller order differs from factory/GameDataBundle.divisionOrder.
        let divisions=["Euro Super League","Premier League","Championship","League One","League Two"]
        var leagues:[LocalJSONValue]=[]
        for division in divisions {
            guard let names=clubs[division]?.array else{throw Failure.malformedBundle}
            var projected:[LocalJSONValue]=[]
            for (index,value) in names.enumerated() {
                guard let sourceName=value.string,let squad=squads[sourceName]?.array else{throw Failure.unsupportedShape}
                let starting=squad.prefix(11)
                guard !starting.isEmpty else{throw Failure.malformedBundle}
                var sum:Int64=0
                for player in starting {
                    guard let ability=player["maximum_ability"]?.integer else{throw Failure.unsupportedShape}
                    let addition=sum.addingReportingOverflow(ability)
                    guard !addition.overflow else{throw Failure.arithmeticOverflow};sum=addition.partialValue
                }
                let mean=sum/Int64(starting.count),rank=index.addingReportingOverflow(1)
                guard !rank.overflow,let strength=Int(exactly:mean)else{throw Failure.arithmeticOverflow}
                let reputation=LocalWorldClubRules.reputation(sourceName,division,rank.partialValue,strength)
                projected.append(.object(["name":.string(sourceName),"reputation":.string(reputation)]))
            }
            leagues.append(.object(["name":.string(division),"country":.string(division=="Euro Super League" ? "Europe":"England"),"clubs":.array(projected)]))
        }
        return .object(["countries":.array(catalogue.countries.map(\.jsonValue)),"leagues":.array(leagues)])
    }
}
