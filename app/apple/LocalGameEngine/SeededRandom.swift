import Foundation
import CryptoKit

/// PHP SeededRandom's 16-bit stream. No system randomness participates in gameplay.
public struct SeededRandom {
    public private(set) var state: UInt16
    public init(seed: Int64) { state = UInt16(truncatingIfNeeded: seed) }
    public static func named(baseSeed: Int64, stream: String) -> SeededRandom {
        let digest = Array(SHA256.hash(data: Data("\(baseSeed):\(stream)".utf8)))
        return SeededRandom(seed: Int64(digest[0]) | Int64(digest[1]) << 8)
    }
    @discardableResult public mutating func next() -> Int64 {
        state = UInt16(truncatingIfNeeded: UInt32(state) * 25_173 + 13_849)
        return Int64(state)
    }
    public mutating func between(_ minimum: Int64, _ maximum: Int64) throws -> Int64 {
        guard maximum >= minimum else { throw RandomFailure.invalidInterval }
        let (difference, overflow) = maximum.subtractingReportingOverflow(minimum)
        let (width, widthOverflow) = difference.addingReportingOverflow(1)
        guard !overflow, !widthOverflow, width > 0 else { throw RandomFailure.intervalOverflow }
        return minimum + next() % width
    }
    public enum RandomFailure: Error { case invalidInterval, intervalOverflow }
}
