import Foundation

/// Versioned private value envelope. This does not generate a career or simulate a match.
public struct LocalWorldState: Equatable {
    public let state: LocalJSONValue
    public enum Failure: Error { case invalidEnvelope }
    public init(state: LocalJSONValue) throws {
        guard state.object != nil else { throw Failure.invalidEnvelope }
        // Validate all nested values before accepting an in-memory envelope.
        _ = try state.encoded()
        self.state = state
    }
    public init(data: Data) throws {
        let envelope = try LocalJSONValue.decode(data)
        guard let fields = envelope.object, Set(fields.keys) == ["schema_version", "state"],
              fields["schema_version"]?.integer == 1, let state = fields["state"] else { throw Failure.invalidEnvelope }
        try self.init(state: state)
    }
    public func encoded() throws -> Data {
        try LocalJSONValue.object(["schema_version": .integer(1), "state": state]).encoded()
    }
}
