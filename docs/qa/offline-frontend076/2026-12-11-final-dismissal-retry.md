# Independent frontend076 final retry — post-dismissal dead-end

## Accepted revision and scope

- Exact accepted main: `e6c70cbc16991a7578967c32d3b897d090e825f8`.
- Branch: `delivery/local-fullseason076-final-qa`.
- Existing accepted frontend076 harness was used without modification.
- Production source was not edited.

The retry used a fresh disposable ordinary Liverpool career with seed `18241`, only schema-2 Controller capabilities, one full Watch match, instant routine fixtures, and byte-exact cold Store/authority/Controller resumes every eight accepted mutations. It did not call `completeSeason`.

## Bounded regressions

The target-fixture advice regression ran in:

`/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend076-build.raTSlp`

- Runner ran `2026-12-11 02:01:55`–`02:04:40 UTC`; compile, runtime, and runner exits were all `0`.
- Exact result: `PASS076-SELECTION fixture=43 callups=[61, 65, 68, 69, 70, 72] staleSelected=[61, 65, 68, 69, 70, 72]`.
- `pins.json`: 147 files, SHA-256 `d2eb6c313c53d289f8d1b33b2ab77c84a492050cdc9458550fdcc9746cefc393`.
- `runtime.stdout` SHA-256: `dde87bd589d73d8469ff3ceb88be1536d491e1f7505cf19f121203daae598fa0`.
- `runtime.stderr` was empty, SHA-256 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

The dismissed-weekly cold-resume/ack regression ran in:

`/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend076-build.TYYeiT`

- Runner ran `2026-12-11 02:04:43`–`02:08:46 UTC`; compile, runtime, and runner exits were all `0`.
- Exact result: `PASS076-WEEKLY revision=7 reopened=7 settled=9 acknowledged=11`.
- `pins.json`: 147 files, SHA-256 `d2eb6c313c53d289f8d1b33b2ab77c84a492050cdc9458550fdcc9746cefc393`.
- `runtime.stdout` SHA-256: `df45dedceecf868ab203fb5bdcf7d3426e35115b5b9ef14d175a60c2bf18bc2b`.
- `runtime.stderr` was empty, SHA-256 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

## Fresh mutation-zero full traversal

Immutable run directory:

`/private/tmp/gaffer076-final.ozy1Sk/gaffer-backend-frontend076-build.Ef5cii`

- Runner ran `2026-12-11 02:08:59`–`03:48:42 UTC` and exited `133`.
- Protected-C and Swift compile ran `02:08:59`–`02:11:31` and exited `0`.
- Runtime ran `02:11:31`–`03:48:42` and exited `133` after 1 hour 37 minutes 11 seconds.
- The first 98 mutations were accepted: 28 matches, 28 weekly processes, 28 weekly acknowledgements, and 14 required-choice actions.
- One match used full Watch; the remaining 27 eligible fixtures used neutral instant Simulate.
- Twelve cold resumes passed exact record-byte, evidence, revision, and free-resume checks; the last checkpoint was mutation 96 at revision 195.
- The traversal passed the former STEP54 target-selection boundary.
- It also passed the former STEP97 dismissed-weekly boundary: STEP97 `processLocalWeekly` accepted at revision 195 and STEP98 `acknowledgeLocalWeekly` accepted at revision 197.
- Wallet, career, archive, credits, and ledger invariants remained coherent throughout the accepted prefix.
- No stale revision, stale context, persistence uncertainty, or advertised-action rejection occurred in the accepted prefix.

After STEP98 committed revision 199, the fresh snapshot had an office continuation but only unemployed capabilities. The harness correctly classified that state as a dead-end:

```text
CHECKPOINT076 mutations=96 revision=195 reopens=12
STEP076 #97 action=processLocalWeekly revision=195 season=1 stage=in-season continuation=matchPresentation
STEP076 #98 action=acknowledgeLocalWeekly revision=197 season=1 stage=in-season continuation=weeklyPresentation
Swift/ErrorType.swift:254: Fatal error: Error raised at top level: t.Storage053.Failure.assertion("dead-end revision=199 season=1 stage=in-season continuation=office caps=[\"advanceUnemployedWeek\", \"applyJob\", \"currentSave\", \"deleteCareer\", \"namedSaveSlots\"]")
```

This is a new safely classified runtime blocker after dismissal acknowledgement. The snapshot mixes an employed `office` continuation with unemployed-only capabilities, so the capability-driven traversal has no legal next action. No retry or product correction was attempted.

- `pins.json`: 147 files, SHA-256 `d2eb6c313c53d289f8d1b33b2ab77c84a492050cdc9458550fdcc9746cefc393`.
- The runner did not write `postpins.txt` after the nonzero runtime exit; an immediate independent comparison rechecked all 147 pinned files with zero mismatches.
- `production.txt` SHA-256: `543b89a70c226242892184cf715a8ae06bdac4f5e8e8a8fdc94782427740fe62`.
- `runtime.stdout` SHA-256: `f838d9ff4d17e6009a3a0f55a533ba1bd78fe4d9fb2c8db3029a34c529e026db`.
- `runtime.stderr` SHA-256: `c5a7af961702585b6e38153354ea425dd8755862b8b2cddcb00abc0ceae8e006`.
- A byte-preserved SQLite backup of checkpoint 12 is retained at `/private/tmp/gaffer076-preserved.Etsf39/checkpoint-12/game.sqlite`, SHA-256 `23a31936b5e61061fa3e87b5b9e2db7c5050ce083eac82b82b89e7ad303dce9c`.

The accepted prefix proves both earlier regressions and genuine progression through 98 mutations, but it does **not** prove close-season, exactly one season increment, or return to next preseason.

## Exclusions retained

No PHP, live profile, Keychain, migration, WK/device, wallet500, network, simulator launch, unsafe season shortcut, or user data was used.
