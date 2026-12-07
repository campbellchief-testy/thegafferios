import Foundation

// Scan before Foundation turns objects into dictionaries or normalizes numeric spelling.
public enum AppleAuthWire {
    public static func object(_ data: Data, maximumBytes: Int) throws -> [String: Any] {
        guard maximumBytes > 0, data.count <= maximumBytes, String(data: data, encoding: .utf8) != nil else { throw AppleAuthFailure.invalidDTO }
        var scanner = Scanner(bytes: Array(data))
        try scanner.value(depth: 0)
        scanner.whitespace()
        guard scanner.index == scanner.bytes.count,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw AppleAuthFailure.invalidDTO }
        return object
    }
    public static func envelope(_ data: Data, contentType: String?, maximumBytes: Int, requireMetadata: Bool = false) throws -> [String: Any] {
        guard contentType?.lowercased().split(separator: ";").first?.trimmingCharacters(in: .whitespaces) == "application/json" else { throw AppleAuthFailure.invalidDTO }
        let result = try object(data, maximumBytes: maximumBytes)
        let keys = Set(result.keys)
        guard (keys == ["data"] || keys == ["data", "meta"] || keys == ["error"] || keys == ["error", "meta"]),
              result["data"] is [String: Any] || result["error"] is [String: Any],
              result["meta"] == nil || result["meta"] is [String: Any] else { throw AppleAuthFailure.invalidDTO }
        if requireMetadata {
            guard let meta = result["meta"] as? [String: Any], Set(meta.keys) == ["request_id"],
                  let requestID = meta["request_id"] as? String,
                  requestID.range(of: "^[A-Za-z0-9._:-]{1,128}$", options: .regularExpression) != nil else { throw AppleAuthFailure.invalidDTO }
        }
        return result
    }
    private struct Scanner {
        let bytes: [UInt8]
        var index = 0
        mutating func whitespace() { while index < bytes.count, [9, 10, 13, 32].contains(bytes[index]) { index += 1 } }
        mutating func consume(_ byte: UInt8) -> Bool {
            whitespace()
            guard index < bytes.count, bytes[index] == byte else { return false }
            index += 1; return true
        }
        mutating func string() throws -> String {
            whitespace()
            let start = index
            guard index < bytes.count, bytes[index] == 34 else { throw AppleAuthFailure.invalidDTO }
            index += 1
            var escaped = false
            while index < bytes.count {
                let byte = bytes[index]; index += 1
                if escaped { escaped = false; continue }
                if byte == 92 { escaped = true; continue }
                if byte == 34 {
                    guard let value = try? JSONSerialization.jsonObject(with: Data(bytes[start..<index]), options: [.fragmentsAllowed]) as? String else { throw AppleAuthFailure.invalidDTO }
                    return value
                }
                if byte < 32 { throw AppleAuthFailure.invalidDTO }
            }
            throw AppleAuthFailure.invalidDTO
        }
        mutating func value(depth: Int) throws {
            whitespace()
            guard depth < 64, index < bytes.count else { throw AppleAuthFailure.invalidDTO }
            if bytes[index] == 123 {
                index += 1
                if consume(125) { return }
                var keys = Set<String>()
                while true {
                    let key = try string()
                    guard keys.insert(key).inserted, consume(58) else { throw AppleAuthFailure.invalidDTO }
                    try value(depth: depth + 1)
                    if consume(125) { return }
                    guard consume(44) else { throw AppleAuthFailure.invalidDTO }
                }
            }
            if bytes[index] == 91 {
                index += 1
                if consume(93) { return }
                while true {
                    try value(depth: depth + 1)
                    if consume(93) { return }
                    guard consume(44) else { throw AppleAuthFailure.invalidDTO }
                }
            }
            if bytes[index] == 34 { _ = try string(); return }
            for literal in ["true", "false", "null"] {
                let token = Array(literal.utf8)
                if bytes[index...].starts(with: token) { index += token.count; return }
            }
            if bytes[index] == 45 { index += 1 }
            guard index < bytes.count, (48...57).contains(bytes[index]) else { throw AppleAuthFailure.invalidDTO }
            if bytes[index] == 48 { index += 1 }
            else { while index < bytes.count, (48...57).contains(bytes[index]) { index += 1 } }
            // All numeric fields in these Apple/identity/wallet envelopes are integers.
            if index < bytes.count, [46, 69, 101].contains(bytes[index]) { throw AppleAuthFailure.invalidDTO }
        }
    }
}
