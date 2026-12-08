import Foundation
@main struct FixedDevelopmentSubjectTests {
    static func main() throws {
        #if DEBUG && targetEnvironment(simulator)
        let mode = LocalHostMode.simulatorDevelopment
        let fixed = "thegaffer.local.simulator-development.player"
        guard try mode.accountKey(userID:fixed) != LocalHostMode.official.accountKey(userID:fixed) else { fatalError("namespace collision") }
        do { _ = try mode.accountKey(userID:"arbitrary-valid-subject"); fatalError("arbitrary development subject accepted") } catch LocalHostFailure.corruptIdentity {}
        guard try LocalHostMode.official.accountKey(userID:"provider-user-001") == "88eb6a988d9d3e52abc281b64095dd70b91d67fcbd0e26b388007b0374df101e" else { fatalError("official formula changed") }
        print("PASS actual DEBUG simulator fixed subject, wrong subject rejection, namespace separation and official vector")
        #else
        fatalError("This test must execute as DEBUG simulator, not a substitute platform")
        #endif
    }
}
