# Apple client foundation and WebKit packaging spike

This is the first delivery candidate for TASK-006 and preparation for TASK-007/008. It is a development preview, not a connected career client or a selected production packaging architecture.

## What runs

- Exact green terminal stylesheet and 24 renderer/style/helper modules copied from the captured web revision, with per-file hashes in `client/upstream.json`.
- A responsive foundation gallery for Office-style panels, a labelled table/dossier, focus return, large text/reduced motion, and loading/empty/error/pending/saved/stale feedback.
- The actual web `MatchViewer` in read-only replay mode using immutable, engine-generated `fixtures/reports/*.json`. The default is the friendly from seed 36896. Reports load individually so the initial application bundle does not contain every report.
- A minimal SwiftUI/WKWebView iPhone/iPad/Mac host prototype. It serves only bundled web resources through a local custom URL scheme. No credential, purchase or game-command bridge exists yet.

Illustrative gallery balances/players are clearly labelled layout examples. The match results are authoritative fixture outputs, not fabricated UI results. No account, career, debit, ledger or match settlement is changed. This does not implement the first complete saved-career journey.

## Build and check the client

From a clean checkout, install the locked dependencies, then build:

```sh
npm --prefix app/client ci
npm --prefix app/client run build
npm --prefix app/client test
npm --prefix app/client run test:e2e
```

The first local build reused a copy of the installed web dependencies rather than downloading anything; `node_modules` is ignored and is not part of the source artifact. The lockfile preserves the original resolved versions. A clean installation still requires available packages/network.

For interactive review:

```sh
npm --prefix app/client run dev -- --port 4173
```

Open `http://127.0.0.1:4173`. The E2E suite uses port 4183 so it does not reuse an independently reviewed candidate. The development server and Chromium require execution/network permissions in restricted environments.

## Prepare and build the Apple prototype

```sh
./app/prepare-apple.sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  xcodebuild -project app/apple/TheGaffer.xcodeproj -scheme TheGaffer \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath app/apple/build CODE_SIGNING_ALLOWED=NO build
```

`prepare-apple.sh` replaces only the generated `app/apple/Web` bundle from the built client. Open `app/apple/TheGaffer.xcodeproj` in Xcode Beta to inspect the shared scheme. A generic macOS build can use `-sdk macosx -destination 'generic/platform=macOS'` and a separate derived-data directory. Signing and physical-device settings must be established before a real-device run.

The prototype's iOS 17/macOS 14 deployment values are build settings for this spike, not a final shipping support decision. The project has no shipping icon, production bundle identity, store integration or release signing configuration. No Capacitor/Tauri comparison gate is closed by this alternative WebKit host.

## Recorded developer checks

- Portable client TypeScript/Vite production build: passed with the seven actual engine reports; initial JS about 287 KB before compression, reports split into their own chunks.
- Four captured renderer regression suites: 46 tests passed.
- Direct Swift compiler/SDK checks: native host compiled and linked to an arm64 macOS executable, and compiled to an arm64 iOS Simulator object using Xcode Beta 27 SDKs.
- Full `xcodebuild` project execution: not passed in the initial developer process; it exited 143 while CoreSimulatorService/log access failed before compilation. This is separate from the successful direct Swift source check.
- Browser E2E execution: initially blocked because binding localhost port 4183 returned EPERM. These tests are not reported as passed until execution succeeds.

Independent QA records its own build, browser and native outcomes. No physical-device, VoiceOver, thermal, frame-pacing, interruption, purchase or complete-career requirement is accepted by these developer checks.

## Ownership and next integration

The iOS worktree owns `.gitignore`, `app/` and frontend tests. `fixtures/` was copied byte-for-byte from the backend agent's immutable generated reports; integrate its canonical generator/provenance with the backend packet. No files under `docs/reference/` or the live web checkout were edited. Next work is native/browser runtime verification, measured shell comparison, platform boundaries and agreed account/API integration, preserving the authoritative server and current batch replay semantics.

## Disconnected API transport slice

`client/src/platform/careerTransport.ts` adds the [explicit platform/API boundary and saved-state recovery contract](client/src/platform/README.md). It is not connected to this preview. Its injected-adapter tests cover at-most-one mutation, lost responses, stale/known errors and free refresh plus explicit reconciliation. This is preparation for safe real integration, not evidence of native authentication, actual ledger settlement or release-ready command recovery.
