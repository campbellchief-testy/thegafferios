import Foundation

/// Explicit authoritative-world save/reopen boundary; raw domain producers keep their original values.
internal enum LocalBackendSnapshotAdapter {
    static let version = 1
    static func bytes(_ value: LocalJSONValue, limit: Int = LocalCareerRecord.worldLimit) throws -> Data {
        var data = Data()
        func append(_ text: String) throws {
            let part = Data(text.utf8)
            guard part.count <= limit - data.count else { throw LocalStoreFailure.unsupportedSize }
            data.append(part)
        }
        func string(_ value: String) throws {
            try append("\"")
            for scalar in value.unicodeScalars {
                switch scalar.value {
                case 34:try append("\\\"")
                case 92:try append("\\\\")
                case 8:try append("\\b")
                case 9:try append("\\t")
                case 10:try append("\\n")
                case 12:try append("\\f")
                case 13:try append("\\r")
                case 0...31,0x2028,0x2029:try append(String(format:"\\u%04x",scalar.value))
                default:try append(String(scalar))
                }
            }
            try append("\"")
        }
        func write(_ value: LocalJSONValue, _ depth: Int) throws {
            guard depth <= 128 else { throw LocalStoreFailure.invalidInput }
            switch value {
            case .null: try append("null")
            case .bool(let b): try append(b ? "true":"false")
            case .integer(let n): try append(String(n))
            case .number(let n): try append(LocalPHPNumber.canonicalScalar(n))
            case .string(let text): try string(text)
            case .array(let rows):
                try append("["); for (i,row) in rows.enumerated() { if i > 0 { try append(",") }; try write(row,depth+1) }; try append("]")
            case .object(let rows):
                let keys = rows.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
                // PHP sorts first, then array_is_list:0..10 lexical order must remain an object.
                let list = keys.enumerated().allSatisfy { offset,key in
                    guard let integer = Int64(key), String(integer) == key else { return false }
                    return integer == Int64(offset)
                }
                try append(list ? "[":"{")
                for (i,key) in keys.enumerated() {
                    if i > 0 { try append(",") }
                    if !list { try string(key); try append(":") }
                    try write(rows[key]!,depth+1)
                }
                try append(list ? "]":"}")
            }
        }
        guard limit > 0 else { throw LocalStoreFailure.unsupportedSize }
        try write(value,0); return data
    }
    static func reopen(_ world: LocalWorldState) throws -> LocalWorldState {
        try LocalWorldState(state:LocalJSONValue.decode(bytes(world.state),maximumBytes:LocalCareerRecord.worldLimit))
    }
    static func hash(_ world: LocalWorldState) throws -> String { try GameDataBundle.hash(bytes(world.state)) }
    static func order(_ value: LocalJSONValue?) throws -> [String] {
        guard let value, value != .null else { return [] }
        if let rows = value.array { return rows.indices.map(String.init) }
        guard let rows = value.object else { throw LocalStoreFailure.corrupt }
        return rows.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
}
