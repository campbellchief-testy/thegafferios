import Foundation

/// Immutable signed-bundle rule identity. Manifest paths are metadata, NEVER runtime source-file read instructions.
struct LocalRuleManifest {
    let binding:LocalRuleBinding
    let sourceHashes:[String:String]
    init(bundle:Bundle = .main) throws {
        guard let url = bundle.url(forResource:"LocalRules-v1",withExtension:"json"),url.isFileURL else { throw LocalHostFailure.ruleManifestUnavailable }
        try self.init(data:Data(contentsOf:url))
    }
    init(data:Data) throws {
        guard let value = try? LocalJSONValue.decode(data,maximumBytes:128*1024),let wrapper = value.object,Set(wrapper.keys) == ["schema_version","payload","sha256"],wrapper["schema_version"] == .integer(1),
              let payload = wrapper["payload"],let p = payload.object,Set(p.keys) == ["format","sources","resources"],p["format"] == .string("local-rules-v1"),
              let sources = p["sources"]?.object,!sources.isEmpty,sources.count <= 256,
              let resources = p["resources"]?.object,Set(resources.keys) == ["world","countries"],
              resources["world"] == .string(GameDataBundle.sha256),resources["countries"] == .string(LocalCountryCatalogue.sha256),
              let hash = wrapper["sha256"]?.string,hash.utf8.count == 64,
              GameDataBundle.hash(try payload.encoded(maximumBytes:128*1024)) == hash else { throw LocalHostFailure.ruleManifestUnavailable }
        var hashes:[String:String] = [:]
        for (path,value) in sources {
            guard path.hasPrefix("app/apple/"),!path.contains(".."),!path.contains("\\"),path.utf8.count <= 256,
                  let digest = value.string,digest.range(of:"^[a-f0-9]{64}$",options:.regularExpression) != nil else { throw LocalHostFailure.ruleManifestUnavailable }
            hashes[path] = digest
        }
        binding = try LocalRuleBinding(ruleManifestSHA256:hash);sourceHashes = hashes
    }
}
