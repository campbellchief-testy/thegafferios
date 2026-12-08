import Foundation

/// PHP's default half-away integer rounding, separate from report-number formatting.
public enum LocalPHPNumber {
    public enum Failure: Error { case nonFinite, outsideIntegerDomain, unsupportedDecimalDomain }
    public static func roundedInteger(_ value: Double) throws -> Int {
        guard value.isFinite else { throw Failure.nonFinite }
        let rounded = value.rounded(.toNearestOrAwayFromZero)
        guard rounded >= Double(Int.min), rounded < -Double(Int.min) else { throw Failure.outsideIntegerDomain }
        return Int(rounded)
    }
    /// The match corpus uses precisions 0...2. Preserve the decimal half cases PHP rounds intentionally.
    public static func rounded(_ value: Double, precision: Int = 0) throws -> Double {
        guard value.isFinite else { throw Failure.nonFinite }
        guard (0...2).contains(precision), var decimal = Decimal(string:String(value),locale:Locale(identifier:"en_US_POSIX")) else { throw Failure.unsupportedDecimalDomain }
        var result = Decimal()
        NSDecimalRound(&result,&decimal,precision,.plain)
        let number = NSDecimalNumber(decimal:result).doubleValue
        guard number.isFinite else { throw Failure.nonFinite }
        return number == 0 && value.sign == .minus ? -0.0 : number
    }
    /// SnapshotCodec's finite scalar representation; tests compare real PHP bytes, not parsed values.
    public static func canonicalScalar(_ value: Double) throws -> String {
        guard value.isFinite else { throw Failure.nonFinite }
        if value == 0 { return value.sign == .minus ? "-0" : "0" }
        let sign = value.sign == .minus ? "-" : ""
        let parts = String(abs(value)).lowercased().split(separator:"e",omittingEmptySubsequences:false)
        let exponent = parts.count == 2 ? Int(parts[1])! : 0
        let mantissa = parts[0].split(separator:".",omittingEmptySubsequences:false)
        var digits = Array(mantissa.joined()), position = mantissa[0].count+exponent
        while digits.first == "0" { digits.removeFirst(); position -= 1 }
        while digits.last == "0" { digits.removeLast() }
        let scientificExponent = position-1
        if scientificExponent < -4 || scientificExponent >= 17 {
            let tail = String(digits.dropFirst())
            return sign+String(digits[0])+"."+(tail.isEmpty ? "0" : tail)+"e"+(scientificExponent >= 0 ? "+" : "")+String(scientificExponent)
        }
        if position <= 0 { return sign+"0."+String(repeating:"0",count:-position)+String(digits) }
        if position >= digits.count { return sign+String(digits)+String(repeating:"0",count:position-digits.count) }
        return sign+String(digits.prefix(position))+"."+String(digits.dropFirst(position))
    }
    internal static func round(_ value: Double) -> Int {
        // All callers derive bounded game ratings/coordinates; the throwing public boundary is tested separately.
        Int(value.rounded(.toNearestOrAwayFromZero))
    }
}
