import Foundation

/// Actual conditional country draws, using the pinned source catalogue and preserving pool order.
public struct LocalPlayerCountries {
    public let catalogue: LocalCountryCatalogue
    public init(catalogue: LocalCountryCatalogue) { self.catalogue = catalogue }
    private static let home = ["SCO","WAL","IE"]
    private static let european = ["AL","AD","AT","BY","BE","BA","BG","HR","CY","CZ","DK","EE","FI","FR","DE","GR","HU","IS","IT","LV","LI","LT","LU","MT","MD","MC","ME","NL","MK","NO","PL","PT","RO","SM","RS","SK","SI","ES","SE","CH","TR","UA","VA"]
    private static let southAmerican = ["AR","BO","BR","CL","CO","EC","GY","PY","PE","SR","UY","VE"]
    public func generate(random: inout SeededRandom) throws -> String {
        let roll = try random.between(1,100)
        if roll <= 50 { return "England" }
        if roll <= 70 { return try from(Self.home,random:&random) }
        if roll <= 90 { return try from(Self.european,random:&random) }
        if roll <= 95 { return try from(Self.southAmerican,random:&random) }
        let excluded = Set(["ENG","GB","EU","EZ","QO","UN","AQ"]+Self.home+Self.european+Self.southAmerican)
        let rest = catalogue.countries.filter { !excluded.contains($0.code) }
        return rest[Int(try random.between(0,Int64(rest.count-1)))].name
    }
    private func from(_ codes: [String], random: inout SeededRandom) throws -> String {
        let names = catalogue.names(forCodes:codes)
        return names[Int(try random.between(0,Int64(names.count-1)))]
    }
}
