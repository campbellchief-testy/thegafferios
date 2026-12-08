import Foundation
import CoreFoundation

/// Private game state values; no NSDictionary/NSNumber coercions escape this boundary.
public indirect enum LocalJSONValue: Equatable {
    case null, bool(Bool), integer(Int64), number(Double), string(String)
    case array([LocalJSONValue]), object([String: LocalJSONValue])
    public enum Failure: Error { case malformed, oversized, unsupportedNumber, tooDeep }
    public static func decode(_ data: Data, maximumBytes: Int = 16_777_216) throws -> LocalJSONValue {
        guard maximumBytes > 0, data.count <= maximumBytes else { throw Failure.oversized }
        var parser = Parser(bytes: Array(data))
        let value = try parser.value(depth: 0)
        parser.whitespace()
        guard parser.offset == parser.bytes.count else { throw Failure.malformed }
        return value
    }
    private struct Parser {
        let bytes: [UInt8]
        var offset = 0
        mutating func whitespace() { while offset < bytes.count && [9, 10, 13, 32].contains(bytes[offset]) { offset += 1 } }
        mutating func consume(_ byte: UInt8) -> Bool {
            whitespace(); guard offset < bytes.count, bytes[offset] == byte else { return false }
            offset += 1; return true
        }
        mutating func text() throws -> String {
            whitespace(); let start = offset
            guard offset < bytes.count, bytes[offset] == 34 else { throw Failure.malformed }
            offset += 1
            while offset < bytes.count {
                let byte = bytes[offset]; offset += 1
                if byte == 92 { guard offset < bytes.count else { throw Failure.malformed }; offset += 1 }
                else if byte == 34 {
                    // Foundation's per-token temporaries must not accumulate across a whole career decode.
                    let decoded: String? = try autoreleasepool {
                        try JSONSerialization.jsonObject(with: Data(bytes[start..<offset]), options: [.fragmentsAllowed]) as? String
                    }
                    guard let result = decoded else { throw Failure.malformed }
                    return result
                }
            }
            throw Failure.malformed
        }
        mutating func value(depth: Int) throws -> LocalJSONValue {
            guard depth <= 128 else { throw Failure.tooDeep }; whitespace()
            guard offset < bytes.count else { throw Failure.malformed }
            if bytes[offset] == 34 { return .string(try text()) }
            if consume(123) {
                var result: [String: LocalJSONValue] = [:]
                if consume(125) { return .object(result) }
                repeat {
                    let key = try text()
                    guard result[key] == nil, consume(58) else { throw Failure.malformed }
                    result[key] = try value(depth: depth + 1)
                    if consume(125) { return .object(result) }
                } while consume(44)
                throw Failure.malformed
            }
            if consume(91) {
                var result: [LocalJSONValue] = []
                if consume(93) { return .array(result) }
                repeat {
                    result.append(try value(depth: depth + 1))
                    if consume(93) { return .array(result) }
                } while consume(44)
                throw Failure.malformed
            }
            for (literal, result) in [("null", LocalJSONValue.null), ("true", .bool(true)), ("false", .bool(false))] {
                let token = Array(literal.utf8)
                if bytes[offset...].starts(with: token) { offset += token.count; return result }
            }
            let start = offset
            while offset < bytes.count && ![9, 10, 13, 32, 44, 93, 125].contains(bytes[offset]) { offset += 1 }
            guard offset > start, let token = String(bytes: bytes[start..<offset], encoding: .utf8) else { throw Failure.malformed }
            let validNumber = autoreleasepool {
                (try? JSONSerialization.jsonObject(with: Data(token.utf8), options: [.fragmentsAllowed])) is NSNumber
            }
            guard validNumber else { throw Failure.malformed }
            if token.contains(".") || token.contains("e") || token.contains("E") {
                guard let number = Double(token), number.isFinite else { throw Failure.unsupportedNumber }
                return .number(number)
            }
            guard let number = Int64(token) else { throw Failure.unsupportedNumber }
            return .integer(number)
        }
    }
    private func foundation(depth: Int = 0) throws -> Any {
        guard depth <= 128 else { throw Failure.tooDeep }
        switch self {
        case .null: return NSNull()
        case .bool(let v): return v
        case .integer(let v):
            return NSNumber(value: v)
        case .number(let v):
            guard v.isFinite else { throw Failure.unsupportedNumber }
            return NSNumber(value: v)
        case .string(let v): return v
        case .array(let a): return try a.map { try $0.foundation(depth: depth + 1) }
        case .object(let o): return try o.mapValues { try $0.foundation(depth: depth + 1) }
        }
    }
    public func encoded(maximumBytes: Int = 16_777_216) throws -> Data {
        let data = try encodedValue(depth: 0)
        guard maximumBytes > 0, data.count <= maximumBytes else { throw Failure.oversized }
        return data
    }
    private func encodedValue(depth: Int) throws -> Data {
        guard depth <= 128 else { throw Failure.tooDeep }
        switch self {
        case .array(let values):
            return Data("[".utf8) + (try values.map { try $0.encodedValue(depth: depth + 1) }).joinedData(separator: Data(",".utf8)) + Data("]".utf8)
        case .object(let values):
            let keys = values.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            return Data("{".utf8) + (try keys.map { key in
                try LocalJSONValue.string(key).encodedValue(depth: depth + 1) + Data(":".utf8) + values[key]!.encodedValue(depth: depth + 1)
            }).joinedData(separator: Data(",".utf8)) + Data("}".utf8)
        case .number(let value):
            guard value.isFinite else { throw Failure.unsupportedNumber }
            return Data(String(value).utf8)
        default:
            return try autoreleasepool {
                try JSONSerialization.data(withJSONObject: foundation(), options: [.fragmentsAllowed, .withoutEscapingSlashes])
            }
        }
    }
    public subscript(_ key: String) -> LocalJSONValue? {
        guard case .object(let value) = self else { return nil }; return value[key]
    }
    public var string: String? { if case .string(let v) = self { return v }; return nil }
    public var integer: Int64? { if case .integer(let v) = self { return v }; return nil }
    public var array: [LocalJSONValue]? { if case .array(let v) = self { return v }; return nil }
    public var object: [String: LocalJSONValue]? { if case .object(let v) = self { return v }; return nil }
}

private extension Array where Element == Data {
    func joinedData(separator: Data) -> Data {
        var result = Data()
        for (index, data) in enumerated() { if index > 0 { result.append(separator) }; result.append(data) }
        return result
    }
}
