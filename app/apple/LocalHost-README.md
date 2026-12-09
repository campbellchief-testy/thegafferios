# Local native app host011

The selected app target now uses the actual local Swift engine/controller/store and direct `gafferLocal` bridge. The app owns one default Keychain-backed coordinator and one active game scene. Historical network implementation files remain preserved but are not selected by the target. Gameplay, save/load and load-credit allocation have no service fallback.

The current iOS Simulator candidate built from reviewed frontend sources (92 modules), all75 selected native production sources, two pinned game resources and a complete bundled rule identity. The first target build passed; source review then added an active-scene entry guard and explicit native development-mode explanation, and the corrected target rebuilt successfully. These are unsigned build/source/bundle checks, not installed WebKit, Apple, Keychain, phone protection or offline-device acceptance.

Reproduce the unsigned target build from the repository root with a verified physical dependency tree matching `app/client/package-lock.json`:

```sh
DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer xcodebuild \
  -project app/apple/TheGaffer.xcodeproj -scheme TheGaffer -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/gaffer-local-host-build CODE_SIGNING_ALLOWED=NO build
bash app/apple/test-native-local-host.sh --composition \
  /tmp/gaffer-local-host-build/Build/Products/Debug-iphonesimulator/TheGaffer.app
```

## Simulator runtime signing

The unsigned command above is a compile and bundle audit only. Do not use that artifact, or a manually resource-sealed ad-hoc copy, as proof that native Keychain access works. Both installed variants actually failed with `errSecMissingEntitlement` (`-34018`) before opening the local store; no account or career action was taken in those launches.

For an installed Simulator check, build the same sources with Xcode's normal Simulator signing and base-entitlement generation:

```sh
DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer xcodebuild \
  -project app/apple/TheGaffer.xcodeproj -scheme TheGaffer -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/gaffer-local-host-runtime \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- build
codesign --verify --deep --strict \
  /tmp/gaffer-local-host-runtime/Build/Products/Debug-iphonesimulator/TheGaffer.app
```

The tested Xcode route resolved base-entitlement injection and signing requirements to `YES` without supplying a Team, provisioning profile, access group or hand-written entitlement override. Xcode generated its Simulator application identity in `TheGaffer.app-Simulated.xcent` and injected the corresponding XML/DER sections into the actual launcher and preview binaries. Inspect those actual sections against the generated files: an empty ordinary `.xcent` or `codesign` entitlement display alone does not establish their absence. The generated Simulator identity is not an Apple user credential or production signing identity; never copy its prefix into source or a device entitlement.

[Independent Xcode artifact evidence](../../docs/qa/local-host011/independent-xcode-signing-review.md) records the generated files, linker provenance, embedded sections, all source/resource hashes and both prior `-34018` failures. [The separate manual-signing audit](../../docs/qa/local-host011/independent-signed-runtime-review.md) proves only that clone's static seal and unchanged code, not startup recovery. The Xcode-generated artifact subsequently reached the normal native signed-out screen; live gameplay and offline restart require their own installed evidence.

Before any coordinated install, audit and pin the exact new bundle and preserve existing career data. Never reset the profile or regenerate credits to repair a signing error. The explicit fixed simulator development mode remains DEBUG-only and visibly badged; it does not establish official Apple authorization, device signing, protected-device storage or release readiness.

The prebuild step removes stale generated/packaged rule manifests before the existing local TypeScript/Vite preparation. No dependency install or registry request is part of the build. Resources copy before the always-run manifest generator validates the actual target source closure and writes its immutable runtime identity before signing. Build script sandboxing is disabled only to allow these explicit development source/dependency reads; no phone runtime protection fallback is added. The simulator bundle's frontend files must equal both the prepared Web folder and Vite output, while resources and manifest match current source hashes. Native launcher/debug dylib hashes are recorded separately.

Official Apple identity is the default. The fixed, explicit DEBUG simulator development identity always carries its native badge and explanation; it does not prove Apple authorization or device protection. Native read repair is free/original-account-only; an uncertain tombstone blocks new sign-in. Named save slots, purchases, cross-device/reinstall policy and physical-device protection remain outside this checkpoint. The Mac app explicitly presents an unavailable-platform panel; CLI POSIX tests do not establish Mac app storage support. No install or launch is authorized by a build pass alone: paired source/resource auditing and the coordinated runtime window come first, preserving historical journals and services.

## Earlier source checkpoints

Unwired first source slice at accepted local core4af946c. Independent official ASAuthorization provider (no remote challenge/code/token exchange), fixed namespace and native per-profile persistent WebKit store identity, device-only current marker and serialized ticket/readback worker. Later app-owned coordinator must enforce the approved exclusive signout barrier/single scene/document; this source checkpoint does not instantiate a production root.

Official namespace: SHA256 UTF8(`uk.co.thegafferfootballgame.local-profile.v1|` + exact OS credential user). Cache UUID: first16 SHA256 UTF8(`local-webkit-drafts:v1|` + mode scope + `|` + trusted64hex genesis draftScope), with custom version8/variant bits. This is not UUIDv5/SHA1 and never a caller selector. Bound WebKit data is a managed presentation cache, not covered by the native Complete/no-backup claim. Unbound sign-in will remain nonpersistent.

The DEBUG+simulator fixed development profile requires exact native boolean launch opt-in, disjoint scope/root/current marker and persistent native badge in composition. No Release/device selector or arbitrary root/user/seed/credit flag. Core file access uses a verified Complete class and a fixed C ABI wrapper around open_dprotected_np; unsupported official protection fails closed. Mac CLI POSIX and explicit badged simulator exception are distinct from device protection acceptance. Existing bytes/caps/fsync/link/rename and historical files remain preserved.

Rule generator is build-only. Explicit source/resource list must equal the actual selected Sources phase; both generated/packaged stale outputs are removed before failure. Runtime reads only the bundle manifest and metadata, never source files. The current list includes future bridge/composition sources intentionally: actual app generation must fail until those sources and selected project closure exist. Synthetic build-topology unit tests do not claim actual selected app closure, which is checked in composition. No generated manifest or injected test binding is a release identity.

Run `bash app/apple/test-native-local-host.sh` for component tests and Mac/iOS SDK checks. Marker tests use injected memory state, not actual Keychain/Apple. Build tests use actual pinned resources but synthetic project topology. Phone protection, real Apple/entitlement, marker IO, native scene/WK lifecycle/CSP, cached offline restore, genuine option-to-create, actual local app/Retro/restart, performance/accessibility remain open. No localhost/PHP/SessionBroker fallback is selected.

Architect source review found and closed a fixed-development-subject boundary: development accountKey rejects any valid but nonfixed subject. Official hash formula is unchanged. Run `bash app/apple/test-native-local-host.sh --development-identity <already-booted-simulator-UUID>` for the actual guarded pure simulator test. This mode compiles only LocalJSONValue, identity policy and its test, then spawns that executable; it does not install/relaunch the app or use provider/Keychain/account files. Mac official app storage remains explicitly unavailable under this current phone-focused policy; Mac CLI POSIX tests do not establish Mac app acceptance.

## Bridge/coordinator source checkpoint

`bash app/apple/test-native-local-host.sh --bridge` compiles the accepted core plus all seven host files, runs strict request/setup/resource and native transition helper controls, then typechecks iOS17 DEBUG simulator and Release device graphs. This source packet does not yet select the app root or project target.

The exact R3 parser bounds graph nodes/depth/UTF8 bytes before WebKit-body conversion; it rejects extra fields and caller operation/source/seed/account/path selectors. Native owned career handles remain legal. Setup resolves all80 real playable club options and actual country IDs against the same resource/published hashes; custom input must be a genuine fallback name. Initial Library bootstrap stays pinned to one originating controller/document; all subsequent calls require original epoch echoes. Account, scene, document and callback fences are checked before dispatch and again after off-main reply conversion.

One app-owned coordinator owns at most one scene/WK. Signout revokes the old document synchronously and acknowledges only after serialized native tombstone write plus exact readback; ignored, stale or uncertain writes do not acknowledge. Sign-in is blocked behind an unresolved tombstone. Cached restoration uses inspect only, never open/grant fallback. A valid native identity with unavailable local data retains the actual core failure and original controller for free inspection, rather than suggesting a fresh identity or grant. Revocation work captures its original user/ticket/scene before Task. Bound WebKit stores use the approved native mode+trusted draftScope UUID and remain separate from native protected saves.

Bundled-resource IO/HTML preparation and potentially large reply encoding/Foundation conversion run off MainActor. Stopped task generations suppress callbacks; post-conversion context checks suppress stale public data. The signed-bundle handler rejects nonlocal/traversal/symlink escapes, inserts a no-connect CSP and does not proxy requests. Transport injection additionally blocks and counts network API attempts. Live WebKit navigation/CSP enforcement, real mainframe/origin behavior and attempted-request instrumentation still require the actual composed app checks.

Developer history: first compiler rejected self capture before initialization (corrected order); first resource negative used a dangling test symlink (corrected to an actual outside file, policy unchanged); initial311 controls/SDK passed before source review. Review then required durable signout-before-ack, off-main work/cancellation, truthful core failure preservation and pre-serialization body bounds. Corrected suite passed362 plus Mac/iOS SDK graphs. The explicit Swift5 test-only fake scheme-task conformance emits a Swift6 migration warning; it is not selected for the shipping target. No actual Apple/Keychain/account-data/provider or phone-protection runtime claim follows these tests. Root/project/entitlement signing/build manifest actual closure and installed app offline lifecycle remain subsequent gates.

Final F1 mapping follow-up: a native marker read failure uses the valid `claimUnavailable/readUnavailable` pair; ambiguous marker writes retain `outcomeUnknown`. A reply-conversion failure preserves every existing fixed failure. Successful free reads/advice map to readUnavailable; only a confirmed successful mutating Snapshot maps to snapshotUnavailable. `--bridge-mapping` executes the focused350-control matrix plus SDK checks. The normal `--bridge` includes this matrix and the earlier362 controls (712 combined; independent final execution required). Tests read the exact committed R3 contract and extract unchanged Library/Snapshot/advice values from the reviewed native producer capture into a temporary test input. No frontend fixture, public envelope or world is fabricated or modified; these are test dependencies, not packaged production data.

Marker-phase follow-up (Architect faab321e): initial signout read remains a known read failure; once marker write starts, failed write/status/verification/final-read becomes outcomeUnknown, with stale context separately fenced. The shared Keychain verifier applies this same post-SecItem rule to sign-in. `--bridge-marker` runs66 focused controls including unavailable-after-write/final-read and actual coordinator barrier/new-signin/foreground suppression with a native-only marker-store override. Production constructs the coordinator with its default fixed Keychain implementation; no JS/environment store selector exists. These66 and SDK checks passed separately; prior independent712 remains pre-correction evidence. Final normal runner includes778 controls, requiring independent execution. Actual Keychain/provider/device fault behavior remains open.
