import Foundation

/// Explicit validated build/resource configuration, not a runtime executable attestation.
/// No default Bundle lookup, account opening, profile read or selected application adoption.
internal struct LocalBackendBootstrap {
    enum Failure: Error { case invalidManifest, incompatibleFormat, invalidResource }
    let catalogue: LocalCountryCatalogue
    let factory: LocalWorldFactory
    let context: LocalBackendRuleContext
    let sourceHashes: [String:String]

    init(manifestData: Data, worldData: Data, countryData: Data) throws {
        guard manifestData.count <= 128*1024, GameDataBundle.hash(manifestData) == LocalBackendBuildIdentity.manifestSHA256,
              let wrapper = try LocalJSONValue.decode(manifestData,maximumBytes:128*1024).object,
              Set(wrapper.keys) == Set(["schema_version","payload","sha256"]), wrapper["schema_version"] == .integer(1),
              let payload = wrapper["payload"], let fields = payload.object,
              Set(fields.keys) == Set(["format","versions","sources","resources","provenance"]), fields["format"] == .string("local-backend-rules-v1"),
              wrapper["sha256"] == .string(LocalBackendBuildIdentity.payloadSHA256),
              GameDataBundle.hash(try payload.encoded(maximumBytes:128*1024)) == LocalBackendBuildIdentity.payloadSHA256 else { throw Failure.invalidManifest }
        let versions: [String:LocalJSONValue] = ["rule_identity":.integer(1),"backend_authority":.integer(1),"backend_operation_codec":.integer(1),"career_record_inner":.integer(2),"world_envelope":.integer(1),"sqlite_schema":.integer(1),"account_head_max":.integer(3),"account_claim_max":.integer(2)]
        guard fields["versions"] == .object(versions) else { throw Failure.incompatibleFormat }
        guard let sources = fields["sources"]?.object, !sources.isEmpty, sources.count <= 512, sources.count == LocalBackendBuildIdentity.sourceCount else { throw Failure.invalidManifest }
        let generatorPath = "app/tools/generate_backend_rule_manifest.py", inputPath = "app/apple/LocalBackendBootstrap037/backend-source-inputs.json"
        let excluded = Set(["app/apple/LocalBackendBootstrap037/LocalBackendBuildIdentity.swift","app/apple/LocalBackendBootstrap037/BackendRules-v1.json"])
        var hashes: [String:String] = [:]
        for (path,value) in sources {
            guard path.utf8.count <= 256, path.range(of:"^[A-Za-z0-9_./-]+$",options:.regularExpression) != nil,
                  !path.hasPrefix("/"), !path.contains("//"), !path.split(separator:"/",omittingEmptySubsequences:false).contains(where:{$0 == "." || $0 == ".." || $0.isEmpty}),
                  !excluded.contains(path), let hash = value.string, LocalStoreCodec.isHash(hash) else { throw Failure.invalidManifest }
            let suffix = (path as NSString).pathExtension
            guard path == generatorPath || path == inputPath || path.hasPrefix("app/apple/") && ["swift","c","h"].contains(suffix) else { throw Failure.invalidManifest }
            hashes[path] = hash
        }
        guard let provenance = fields["provenance"]?.object,
              Set(provenance.keys) == Set(["generator_path","generator_sha256","input_description_path","input_description_sha256"]),
              provenance["generator_path"] == .string(generatorPath), provenance["input_description_path"] == .string(inputPath),
              let generatorHash = hashes[generatorPath], let inputHash = hashes[inputPath],
              provenance["generator_sha256"] == .string(generatorHash), provenance["input_description_sha256"] == .string(inputHash) else { throw Failure.invalidManifest }
        let expectedResources: LocalJSONValue = .object([
            "world":.object(["path":.string("app/apple/LocalGameEngine/Resources/next-world-v1.json"),"sha256":.string(GameDataBundle.sha256),"bytes":.integer(Int64(GameDataBundle.byteCount))]),
            "countries":.object(["path":.string("app/apple/LocalGameEngine/Resources/countries-v1.json"),"sha256":.string(LocalCountryCatalogue.sha256),"bytes":.integer(Int64(LocalCountryCatalogue.byteCount))])])
        guard fields["resources"] == expectedResources,
              worldData.count == GameDataBundle.byteCount, GameDataBundle.hash(worldData) == GameDataBundle.sha256,
              countryData.count == LocalCountryCatalogue.byteCount, GameDataBundle.hash(countryData) == LocalCountryCatalogue.sha256 else { throw Failure.invalidResource }
        let bundle = try GameDataBundle(data:worldData)
        catalogue = try LocalCountryCatalogue(data:countryData)
        factory = LocalWorldFactory(bundle:bundle)
        context = try LocalBackendRuleContext(fingerprint:LocalBackendBuildIdentity.payloadSHA256)
        sourceHashes = hashes
    }

    /// Store creation/protection/account namespace are explicit caller responsibilities; this never opens or grants.
    func makeAuthority(store: LocalSQLiteGameStore) throws -> LocalBackendAuthority {
        LocalBackendAuthority(store:store,catalogue:catalogue,factory:factory,context:context)
    }
}
