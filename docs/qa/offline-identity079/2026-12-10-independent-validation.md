# Slice 079 independent identity validation

Date: 2026-12-10

## Pins and boundary

- Accepted main: `e9f871a0fce2ba018e2bbb1707e2a8189f9db4c2`
- QA branch: `delivery/local-admission079-qa`
- Xcode: `27.0` (`27A5218g`), explicit app path `/Users/lukecampbell/Downloads/Xcode-beta.app`
- No live Apple authorization, Keychain provider, official profile, Simulator launch, device, migration/adoption, PHP, install or network was used.
- All stateful proof used disposable POSIX-backed stores under the runner's temporary directory.

Relevant source pins:

- admission source: `171f80d8f964f96b4c0f9b04b756d4ca9f3c7f65bb632fef1b29b2e0fd61b177`
- production composition: `df1f2a475006b93be7b26d1c2f41ec63082e2d2c33b71b419e7492fd5d79cc4f`
- native connection: `07a181fc2d89d43120d2bae3f4826bd36cacea114037733a92097fd683731afb`

## Admission proof

The focused pure admission runner compiled with the explicit Xcode toolchain and passed:

```text
/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-apple-identity079.fSNwZP
PASS079 admission assertions=18 noApple/noKeychain/noProfileIO
```

The 18 assertions cover the closed table:

- missing current-profile evidence blocks all six storage states with `nativeIdentityRequired`;
- cached and interactive evidence inspect a ready profile;
- cached evidence cannot initialize empty storage;
- only interactive Apple-subject evidence admits fresh initialization;
- cached and interactive evidence select original resume for interrupted native initialization;
- legacy blocks with `sqliteMigrationRequired`;
- switching and incompatible/corrupt states block with `sqliteRecoveryRequired`.

The first sandboxed compiler invocation was denied access to the host compiler cache. It performed no test and is classified as an environment failure; the explicit-Xcode invocation above is the accepted result.

## Wallet and returning-access proof

Pinned output: `/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-apple-identity079.b0L6pG`

```text
runner start: 2026-12-10 22:32:01 UTC
runner end:   2026-12-10 22:33:36 UTC
runner exit:  0
PASS079 wallet assertions=6 disposablePOSIX/noApple/noKeychain/noOfficialProfile
```

The real Store/authority proof creates two careers, then verifies:

- the original grant is exactly 500 with one ledger row;
- the first paid load produces exactly 499 with two ledger rows;
- releasing all Store/authority references and reopening returns 499 without top-up;
- the complete ledger, current-career reference, claim DATA and durable account bytes are unchanged across release/reopen.

This is direct disposable runtime evidence for the grant/debit and returning-account preservation claims. It models access loss by releasing the Store and authority; it does not construct a live marker or claim that a real Apple/Keychain sign-out was executed.

## Production admission and preservation boundary

Source inspection of the exact compiled production members confirms:

- `restoreCached` labels restored marker evidence `.cachedCurrentProfile`; it never upgrades it to interactive evidence.
- Interactive evidence is assigned only after `LocalAppleAuthorization.authorize()` returns an Apple subject.
- An absent root first requires a nil claim; an existing root with nil claim must pass the read-only two-fixed-namespace check. Both the legacy account-key namespace and `gaffer-sqlite-<account-key>` must be absent or Complete and contain only recognized empty lock/protection probes.
- Nonempty, copied or malformed nil-claim namespaces fail that read-only check and map to recovery before `initializeFresh` is called.
- `initializeFresh` rechecks a nil claim under its serialized activation and creates one original native attempt. Its continuation validates the one 500-credit grant, revision 1, empty career set and one ledger row before returning a ready receipt.
- Ready native/SQLite claims use the dispatcher's existing read receipts. They do not call fresh initialization.
- Only `.initializingNative` reaches `resumeOriginal`; `.initializingFile`, legacy, switching, missing-head, unlatched-target, conflicting-pointer and corrupt/incompatible inspection all block before a production mutation path.
- The failure-side checks use `lstat`, directory validation, bounded directory listing, claim reads and existing-store read inspection. They do not delete, restamp, stage, adopt or rewrite the rejected bytes.

Sign-out commits only the native access-marker tombstone, invalidates the in-memory document and releases the composition's in-memory Store reference. Credential states revoked/not-found/transferred call that same sign-out path. Neither path calls career deletion, archive removal, Store initialization or ledger mutation. The disposable reopen proof above independently confirms the Store claim/careers/current selection/credits/ledger survive an access release.

For live-origin careers, `LocalSQLiteOriginReadReceipt.requireNoLegacyArchive` checks the retained source namespace under the target lock and throws `needsArchivePolicy` when any original `career-<ID>-*.json` generation exists. The Controller maps that to `retainedArchive/rejectedBeforeAcceptance`; no archive erasure path exists. This source boundary verifies full deletion remains unavailable while archives exist. No live imported archive was constructed, consistent with the no-migration/no-adoption scope.

## Strict host verification

Both source-only verifiers exited 0:

```text
development: compiled_sources=141
production:  compiled_sources=140
project_sha256=16f16559c03f6d6c76f53aed8154155c7b3beaeb2e1f6c516c8faf5b03656a67
backend_payload_sha256=b8d6926bb33cebcfc6c777ef8ebccf4b7ad4670da68aae28aac200ed497a3105
```

## Clean real-target build and bundle

The build used a private copy of the already accepted immutable offline tree:

```text
dependency tree sha256=e7b61c8f68dd3ff8b4cbc546dffa59cdecb353075debfdd4edbd971778d0e2f0
dependency entries=1533
```

The tree matched the host pin before the build and retained the same hash/count afterward. The fresh unsigned generic iOS Simulator build used the explicit Xcode executable and exited 0. It emitted only the existing unnecessary-`try` warning in `LocalBackendFrontendRequest.swift:137`.

Bundle inspection:

- 25 MB, 30 files, universal arm64/x86_64 Debug binary;
- 140 unique production sources in the receipt;
- `TheGafferApp.swift`, `LocalBackendComposition078/LocalBackendComposition.swift` and `LocalAppleIdentity079/LocalAppleIdentityAdmission.swift` present;
- all three development-host sources and the historical `TheGaffer/LocalGameWebBridge.swift` absent;
- 21 Web files, all matching the receipt;
- all three backend data resources match exact receipt byte counts and SHA-256 hashes;
- no development-host, historical `LocalRules`, fixture/capture, profile, Keychain or migration artifact is a bundle member;
- receipt SHA-256 `b27892acae29c5e98fa9c8d36580ca422e2b4b38909533f2827c8c4ff97096fc`;
- compiled Debug dylib SHA-256 `9bb5e410b707eaf8b35f34b108208b75ac9e3197a50f3c35163d74eb3c53265d`.

This proves the accepted source and resource composition builds. It does not claim a launched Simulator, physical-device identity flow, live Keychain behavior or official-profile migration.
