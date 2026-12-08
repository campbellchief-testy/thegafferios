import Foundation
import CryptoKit

public struct GameDataBundle {
    public static let byteCount = 1_287_434
    public static let sha256 = "81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d"
    public static let checksum = "eb7dbe256db3eb4201f900bf2bb8bd64524d660bb01dd160d6f1f95df770aada"
    public static let divisionOrder = ["Premier League", "Championship", "League One", "League Two", "Euro Super League"]
    public let value: LocalJSONValue
    public enum Failure: Error { case wrongArtifact, wrongCatalogue, nonFileURL }
    public init(fileURL: URL) throws {
        guard fileURL.isFileURL else { throw Failure.nonFileURL }
        try self.init(data: Data(contentsOf: fileURL))
    }
    public init(data: Data) throws {
        guard data.count == Self.byteCount, Self.hash(data) == Self.sha256 else { throw Failure.wrongArtifact }
        let decoded = try LocalJSONValue.decode(data)
        guard decoded["version"]?.string == "next-world-v1", decoded["format_version"]?.integer == 2,
              decoded["checksum"]?.string == Self.checksum,
              let clubs = decoded["clubs"]?.object, let squads = decoded["squads"]?.object,
              Self.divisionOrder.allSatisfy({ clubs[$0]?.array?.count == 16 }), squads.count == 176,
              squads.values.allSatisfy({ $0.array?.count == 20 }) else { throw Failure.wrongCatalogue }
        value = decoded
    }
    public static func hash(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
}
