# Independent frontend076 target-advice retry — later weekly blocker

## Accepted revision and scope

- Exact accepted main: `79a59936fcf4a2c90b06159a4c9c33638a383cee`.
- Branch: `delivery/local-fullseason076-retry-qa`.
- Existing accepted frontend076 harness was used without modification.
- Production source was not edited.

The retry used a fresh disposable ordinary Liverpool career with seed `18241`, only schema-2 Controller capabilities, one full Watch match, instant routine fixtures, and byte-exact cold Store/authority/Controller resumes every eight accepted mutations. It did not call `completeSeason`.

## Bounded fixture-43 target-advice regression

Immutable run directory:

`/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend076-build.Xc4Yjo`

- Runner started `2026-12-10 23:57:45 UTC` and ended `2026-12-11 00:00:37 UTC`.
- Protected-C, Swift compile, runtime, and runner exits were all `0`.
- Swift compile ran `23:57:45`–`00:00:20`; runtime ran `00:00:20`–`00:00:37`.
- Exact result:

```text
PASS076-SELECTION fixture=43 callups=[61, 65, 68, 69, 70, 72] staleSelected=[61, 65, 68, 69, 70, 72]
```

The regression reproduced the stale selection of every called-up player, generated target-context advice excluding all six, passed the unchanged lineup validator, and proved Controller advice remained same-revision and write-free.

- `postpins.txt`: `ALL EXACT`.
- `pins.json`: 147 files, SHA-256 `ab4bcbdc97bdba65bd2ef97682c7a2d55bc31c48ce97d5254124abf00bcb99fe`.
- `runtime.stdout` SHA-256: `dde87bd589d73d8469ff3ceb88be1536d491e1f7505cf19f121203daae598fa0`.
- `runtime.stderr` was empty, SHA-256 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

## Fresh mutation-zero full traversal

Immutable run directory:

`/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend076-build.WdHJfs`

- Runner started `2026-12-11 00:00:45 UTC` and ended `01:39:44 UTC`.
- Protected-C compile exit `0`.
- Swift compile ran `00:00:46`–`00:03:22` and exited `0` (2 minutes 36 seconds).
- Runtime ran `00:03:22`–`01:39:44` and exited `133` after 1 hour 36 minutes 22 seconds.
- Runner exit `133`.
- The first 96 mutations were accepted: 28 matches (one full Watch and 27 instant), 27 weekly processes, 27 weekly acknowledgements, and 14 required choices.
- Twelve cold resumes passed exact record-byte, evidence, revision, and free-resume checks; the last was mutation 96 at published account revision 195.
- The corrected target-advice path passed the former mutation-54 `invalidSelection` boundary and continued for another 42 accepted mutations.
- Wallet balance and initial ledger, the single career, and absence of ordinary-career archives remained coherent after every accepted mutation.
- No dead-end, stale revision, stale context, or persistence uncertainty occurred in the accepted prefix.

The new blocker occurred immediately after the twelfth cold resume:

```text
CHECKPOINT076 mutations=96 revision=195 reopens=12
STEP076 #97 action=processLocalWeekly revision=195 season=1 stage=in-season continuation=matchPresentation
FAIL076 stage=processLocalWeekly envelope={"error":{"code":"unsupportedProgression","disposition":"rejectedBeforeAcceptance"},"kind":"rejectedBeforeAcceptance"}
```

The freshly resumed same-revision snapshot advertised `processWeekly`, but the corresponding action rejected before acceptance. This is a safely classified capability/action inconsistency with no known commit or uncertainty. No retry or product correction was attempted.

- `pins.json`: 147 files, SHA-256 `ab4bcbdc97bdba65bd2ef97682c7a2d55bc31c48ce97d5254124abf00bcb99fe`.
- The runner did not write `postpins.txt` after the nonzero runtime exit; an immediate independent comparison rechecked all 147 pinned files with zero mismatches.
- `runtime.stdout` SHA-256: `fbe61ed71c2fa130d0bec27cb3f8b803529719fc137514ba117180adf257d5a8`.
- `runtime.stderr` SHA-256: `a38b08109e1bfd151aa747d64a7b6c0249b23a60db08e48899b559bc248fcd09`.

The accepted prefix proves traversal well beyond the former selection failure, but it does **not** prove close-season, exactly one season increment, or return to next preseason.

## Exclusions retained

No PHP, live profile, Keychain, migration, WK/device, wallet500, network, simulator launch, unsafe season shortcut, or user data was used.
