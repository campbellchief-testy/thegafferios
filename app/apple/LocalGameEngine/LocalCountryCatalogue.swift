import Foundation

/// Pinned actual English ICU catalogue; gameplay never derives this ordering from the device Locale.
public struct LocalCountryCatalogue {
    public struct Country: Equatable {
        public let code: String, name: String, playable: Bool
        public var jsonValue: LocalJSONValue { .object(["code":.string(code),"name":.string(name),"playable":.bool(playable)]) }
    }
    public static let sha256 = "4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2"
    public static let byteCount = 13634
    public let countries: [Country]
    public enum Failure: Error { case nonFileURL, wrongArtifact, malformedCatalogue }
    public init(fileURL: URL) throws {
        guard fileURL.isFileURL else { throw Failure.nonFileURL }
        try self.init(data:Data(contentsOf:fileURL))
    }
    public init(data: Data) throws {
        guard data.count == Self.byteCount, GameDataBundle.hash(data) == Self.sha256 else { throw Failure.wrongArtifact }
        guard let entries = try LocalJSONValue.decode(data).array, entries.count == 268 else { throw Failure.malformedCatalogue }
        var countries: [Country] = [], codes = Set<String>()
        for entry in entries {
            guard let fields = entry.object, Set(fields.keys) == ["code","name","playable"],
                  let code = fields["code"]?.string, let name = fields["name"]?.string,
                  case .bool(let playable)? = fields["playable"], codes.insert(code).inserted else { throw Failure.malformedCatalogue }
            countries.append(Country(code:code,name:name,playable:playable))
        }
        self.countries = countries
    }
    public var playableNames: [String] { countries.filter(\.playable).map(\.name) }
    public func names(forCodes codes: [String]) -> [String] {
        let names = Dictionary(uniqueKeysWithValues:countries.map { ($0.code,$0.name) })
        return codes.compactMap { names[$0] }
    }
}
