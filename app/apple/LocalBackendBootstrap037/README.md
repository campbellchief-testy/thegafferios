# Backend bootstrap037 / identity refresh043 — declared build identity

## Accepted-source generation043

The real production generator and nonmutating `--check` both completed with exit0 in the SAME checkout after a safe fast-forward to accepted042 commit `e00f84af8189b2a2e0e0e7ccf16ba9da0299e75b`. They used116 actual explicit inputs (112 Swift, one C, one header, generator and input JSON) plus the unchanged world/country resources. No absent/WIP source, placeholder, mixed checkout or old fingerprint override was used.

Generated payload SHA256: `528acff50eea82f5b1aa6c0b6894060ca674f009b82e88ee1f4217ba675ab1fb`. The15977-byte `BackendRules-v1.json` SHA256 is `292ae9a0bdd37b3d31b1eaaabf08e71db35505d6bb4fc5d95fb0e1db422ced83`. Both generated artifacts derive the same actual payload; their generated Swift count is116. This is build-utility authoring/check evidence, not unit/engine execution or binary attestation.

The four authored files were first frozen at preparation base `eb2048cc1a03b86e71d30ff033e89b26988c3cba` while042 was absent; generation was deliberately withheld. All six pre-edit files and the prior generated pair were archived in delivery evidence. That historical037 payload was `ad6a873b7d8723356eca7b635bd21a764531136c3c8dd6b1ddb5c80a213aabe2`, with15272-byte manifest SHA256 `ad56455d8bf08d42f532ae2bae938f179d9ad718f89eb024742f292cb2c72114` and111 inputs. The old generation/optional static feedback does not attest this new snapshot.

The accepted042 refresh explicitly admitted FIVE changed existing protected source paths: S1 Connection, S2 Store/head/types and036 Authority. Of the original611 protected paths,606 stayed exact; three new042 files were added, yielding614 refreshed protected paths. The original611 baseline and exact before/after hashes remain separate evidence. The authored checkpoint survived fast-forward unchanged before generation; all newly declared inputs then existed as actual accepted source. No claim is made that all original611 remained unchanged across that refresh.

## Production interface and format metadata

`LocalBackendBootstrap(manifestData:worldData:countryData:)` accepts explicit Data only. It pins manifest bytes to compiled generated constants, checks strict wrapper/payload schema, versions, source count/paths/hashes/provenance, canonical payload digest and the exact two resource rows. World/country bytes must match their real pinned hashes/counts and pass `GameDataBundle`/`LocalCountryCatalogue` decoders. Only then does it construct the real factory/catalogue and `LocalBackendRuleContext` with the generated payload fingerprint.

Versions agree in bootstrap, input description and generator: `account_head_max=3` describes the highest supported logical account-head format after042; `sqlite_schema=1` remains unchanged because no SQL schema changes. The existing `career_record_inner=2` describes the036 backend candidate blob format, NOT the account-head schema or a migration of selected records. Other existing version fields remain unchanged. Old generated037 versions lack `account_head_max`, so the updated strict bootstrap would reject that archived stale pair. The new actual generated versions match this strict bootstrap.

`makeAuthority(store:)` still accepts an **already-created** `LocalSQLiteGameStore` and invokes the agreed036 initializer. Its public throwing signature is retained; only the redundant `try` on the nonthrowing initializer is removed. This factory never creates/opens an account/store, chooses namespace/protection/identity, grants500, loads/adopts profiles or repairs pending work. No deletion factory is added for symmetry:042 composition can use its own lower initializer with an already-created Store. A syntax-valid `RuleContext(fingerprint:)` is not an identity verifier; trusted composition must use the strict actual bootstrap/resource validation.

## Explicit source identity and generation

The input JSON explicitly enumerates production rule/domain/projection files, S1/S2 and shared codec/file/claim dependencies, real protected-open C/header,036, this bootstrap, generator and input description itself. It adds the actual038 progression helper,039 named-save helper,040 prepared-read helper and both declared042 deletion Swift paths. Existing listed files are rehashed from actual accepted bytes, including041 and S2 changes; no old source hash map is pasted into a new manifest. Tests, runners/probes, PHP, oracles, documentation, selected controller/host/transport composition and both generated outputs remain excluded. No globs or runtime source scans are used.

The digest covers one canonical UTF8 payload of sorted source hashes, exact resource path/hash/byte metadata, strict versions and actual generator/input provenance. It includes no git HEAD, machine/checkout path, timestamp, random UUID or generated self-hash. Source hashes describe an explicit declared source snapshot, NOT executable/binary attestation, the selected target graph, adopted save compatibility or complete backend acceptance.

The actual generation/check commands, run after accepted042 plus the explicit dependency refresh in the SAME checkout:

```
python3 app/tools/generate_backend_rule_manifest.py
python3 app/tools/generate_backend_rule_manifest.py --check
```

The production utility rejects duplicate/missing/nonregular/symlink/escaped paths, unexpected kinds/versions and wrong resources; it rereads the full snapshot before accepting outputs. Outputs are bounded128KiB, staged/fsynced and atomically replaced with shared-directory sync. Two files are not a filesystem transaction: interruption between replacements yields a mismatched pair rejected by compiled digest checks and nonzero check/build status. Generation failure invalidates only its two declared outputs, with explicit failure if invalidation fails. `--check` is nonmutating and rejects absent/stale outputs. Callers must honor failure, not accept the preserved historical pair.

Current status: all SIX authored/generated paths form the accepted-source043 package; actual generation/check passed. No tests authored/executed, PHP execution, engine/database/account/profile operations, selected project/xcfilelist/LocalRules changes or live adoption. Optional production-only static feedback, unit sources/execution and PHP equivalence remain separate evidence. Later S3/S4 existing-save adoption and platform/device policy remain explicit source decisions.
