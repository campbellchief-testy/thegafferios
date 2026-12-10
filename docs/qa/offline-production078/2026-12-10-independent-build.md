# Slice 078 independent production-composition build

Date: 2026-12-10

## Pins and boundary

- Branch: `delivery/local-production078-qa`
- Accepted main revision: `86a128ab48e62c702d5743fd0dd306c7c6687543`
- Xcode: `27.0` (`27A5218g`), iPhone Simulator SDK `27.0` (`24A5380g`)
- Target: `TheGaffer`, Debug, generic iOS Simulator, unsigned
- No application or Simulator runtime was launched. No official profile, Keychain item, account claim, pointer, database, migration, archive, credit balance or career was opened or changed.

## Strict input verification

Both source-only verification commands exited 0 from the pinned checkout:

```text
python3 app/tools/prepare_backend_development_host.py --verify-inputs
{"verified": true, "compiled_sources": 141, "project_sha256": "a858797eecd42e29aebdf4a1908a8bf39cf4d46e6c0099ea52b8e878503b31af", "backend_payload_sha256": "b8d6926bb33cebcfc6c777ef8ebccf4b7ad4670da68aae28aac200ed497a3105"}

python3 app/tools/prepare_backend_production_host.py --verify-inputs
{"verified": true, "compiled_sources": 139, "project_sha256": "a858797eecd42e29aebdf4a1908a8bf39cf4d46e6c0099ea52b8e878503b31af", "backend_payload_sha256": "b8d6926bb33cebcfc6c777ef8ebccf4b7ad4670da68aae28aac200ed497a3105"}
```

## Offline dependency classification

The first build attempt against a reusable QA dependency directory was rejected before compilation by the production resource phase:

```text
RuntimeError: dependency bytes changed
Command PhaseScriptExecution failed with a nonzero exit code
```

That directory retained the accepted installed-lock hash but contained generated cache drift. The final build used only the already accepted offline dependency tree recorded by host 065, copied to a private temporary directory before the build:

```text
tree sha256: e7b61c8f68dd3ff8b4cbc546dffa59cdecb353075debfdd4edbd971778d0e2f0
entries: 1533
installed lock sha256: 00dd832b870148b4b4d0c7f6acde89b983fd7a151884374aa3eb9280c579a346
```

The copied tree retained the same hash and entry count after the build. No dependency installation or network access was performed.

## Clean generic Simulator build

The final build used fresh DerivedData and exited 0:

```text
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
GAFFER_BACKEND_DEPENDENCIES=<private accepted 1533-entry node_modules copy> \
/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer/usr/bin/xcodebuild \
  -quiet \
  -project app/apple/TheGaffer.xcodeproj \
  -scheme TheGaffer \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath <fresh private DerivedData> \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
```

The compiler emitted only the existing `LocalBackendFrontendRequest.swift:137` unnecessary-`try` warning. The produced executable is a Mach-O universal binary for arm64 and x86_64.

## Bundle and receipt inspection

- Bundle size: 25 MB
- Bundle identifier: `uk.co.thegafferfootballgame.preview`
- Bundle file count: 30
- Executable SHA-256: `6eabfa6721f7c126b56ddc10f76763681660e3cd4e6b8852a017388b70b1f158`
- Receipt SHA-256: `54855c251047dcac785a0474c35b4f2f9e0cbf6a85d7bd8ab51552817c5e7fdc`
- Receipt source membership: 139 unique target sources, with all four production exclusions absent
- Receipt Web membership: 21 files; every bundled Web file hash matches its receipt
- Receipt backend payload: `b8d6926bb33cebcfc6c777ef8ebccf4b7ad4670da68aae28aac200ed497a3105`
- Receipt project: `a858797eecd42e29aebdf4a1908a8bf39cf4d46e6c0099ea52b8e878503b31af`

The three data members are present at bundle root with exact receipt bytes and hashes:

| Member | Bytes | SHA-256 |
| --- | ---: | --- |
| `BackendRules-v1.json` | 17,439 | `16efb9c8a80260b4ee1aa9fd46640c4d2f2a3e8f3126e79bd9c21f3b8862297f` |
| `countries-v1.json` | 13,634 | `4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2` |
| `next-world-v1.json` | 1,287,434 | `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d` |

No development-host resource, historical `LocalRules`, fixture/capture corpus, Keychain/profile artifact or migration artifact is a bundle member. The target receipt excludes:

- `LocalBackendDevelopmentHost065/BackendDevelopmentApp.swift`
- `LocalBackendDevelopmentHost065/BackendDevelopmentSession.swift`
- `LocalBackendDevelopmentHost065/BackendDevelopmentClaims.swift`
- `TheGaffer/LocalGameWebBridge.swift`

## Official composition boundary

The source-inspected official path is read-only and ready-or-blocked:

- `LocalNativeConnection` calls `LocalBackendComposition.open` with `initializeDisposable == false` for cached restore, official sign-in and refresh.
- `canInitializeDisposable` is compile- and runtime-gated to `DEBUG && targetEnvironment(simulator)` plus `.simulatorDevelopment`; the official mode cannot expose it.
- `LocalBackendComposition.official` derives the official account key, requires an existing application root, and calls `LocalNativeStoreDispatcher.inspect`.
- Existing `.sqlite` or `.nativeSQLite` receipts may be opened; `.legacy`, `.uninitialized`, initializing/original-resume and recovery selections return classified blockers.
- The official path contains no call that initializes, stages, migrates, activates, resumes the original transition or replaces storage. The only `openAccount` call belongs to the separately gated disposable Simulator provider.
- The UI exposes only refresh/sign-out after a blocked official read. Initialization is displayed only when `canInitializeDisposable` is true, which is impossible for `.official`.

The build/preparer itself reads pinned repository inputs and writes only private DerivedData. It does not construct `LocalNativeConnection`, `LocalKeychainAccountClaims`, a profile root or a store. Consequently this evidence proves source and bundle composition, not official runtime profile behavior.
