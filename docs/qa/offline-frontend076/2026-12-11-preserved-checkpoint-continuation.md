# Independent frontend076 preserved-checkpoint continuation — close-season visibility blocker

## Accepted source and QA-only continuation

- Exact accepted main: `20975ba9c430d7a8581ad7cc2e15ccb61b2f97c3`.
- QA-only continuation commit: `9e68ae6` (`Continue full-season QA from preserved dismissal`).
- Branch: `delivery/local-fullseason076-continuation-qa`.
- Immutable source checkpoint: `/private/tmp/gaffer076-preserved.Etsf39/checkpoint-12/game.sqlite`, SHA-256 `23a31936b5e61061fa3e87b5b9e2db7c5050ce083eac82b82b89e7ad303dce9c`.
- Production source was not edited.

The continuation verifies the source hash before copying the database into a fresh disposable namespace. All mutations and cold reopens operate only on that copy. The original checkpoint was rehashed after both runs and remained byte-exact.

## Committed rev195→205 recovery

Immutable run directory:

`/private/tmp/gaffer076-cont-reg.CPDmk7/gaffer-backend-frontend076-build.EhwmzX`

- Runner ran `2026-12-11 04:04:36`–`04:10:22 UTC`; compile, runtime and runner exits were all `0`.
- Compile ran `04:04:36`–`04:07:05`; runtime ran `04:07:05`–`04:10:22`.
- The recovery settled the owed weekly interval at revision 195, acknowledged it at 197, applied to the projected Luton Town vacancy at 199, accepted the exact offer at 201, and acknowledged the exact appointment at 203.
- Exact result:

```text
PASS076-UNEMPLOYED sourceRevision=195 officeRevision=199 recoveredRevision=205 club=Luton Town sourceUnchanged=true
```

- `pins.json`: 147 files, SHA-256 `1e854a09416ad046db6f0118e41bcac71dc6392e2517a35804ae9a6d002343c9`.
- `production.txt` SHA-256: `543b89a70c226242892184cf715a8ae06bdac4f5e8e8a8fdc94782427740fe62`.
- `runtime.stdout` SHA-256: `35112ecbccf843c47c47682b8a0930bbf5b8718d63690316a1bb0e33cd0e68aa`.
- `runtime.stderr` was empty, SHA-256 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

## Capability-driven continuation from revision 205

Immutable run directory:

`/private/tmp/gaffer076-cont-run.eue3dz/gaffer-backend-frontend076-build.ng5tdd`

- Runner ran `2026-12-11 04:12:10`–`05:21:35 UTC` and exited `133`.
- Compile ran `04:12:11`–`04:14:43` and exited `0`.
- Runtime ran `04:14:43`–`05:21:35` and exited `133` after 1 hour 6 minutes 52 seconds.
- The same disposable run first repeated the exact rev195→205 recovery, then drove only advertised Controller capabilities from employed Luton Town.
- It accepted 55 mutations: five employment-recovery actions, 14 matches, 14 weekly processes, 14 weekly acknowledgements and ten required-choice actions.
- Six cold Store/authority/Controller resumes passed exact revision, record-byte and evidence checks.
- Checkpoint-relative wallet balance, ledger, career identity and archive-name invariants passed after every accepted mutation.
- The original representative full-Watch prefix was retained by the exact source-checkpoint hash; all continuation fixtures used instant playback, with the existing neutral-selection path retained for any neutral final.
- No stale revision, stale context, capability/action rejection, persistence uncertainty or invariant drift occurred.

The final accepted action was:

```text
STEP076 #55 action=playLocalMatch revision=303 season=1 stage=in-season continuation=office
```

After that publication, the next snapshot was season 2 `preseason-weeks`, proving exactly one season increment and return to next preseason. The harness failed its combined milestone assertion because no intermediate snapshot had ever exposed `close-season`:

```text
Swift/ErrorType.swift:254: Fatal error: Error raised at top level: t.Storage053.Failure.assertion("complete traversal milestones")
```

The condition is unambiguous: `watched` was preset from the hash-gated original prefix, 14 continuation matches and 13 post-recovery acknowledgements were accepted, and the assertion is reached only at season 2 `preseason-weeks`. Therefore only `sawCloseSeason` was false.

Read-only production-source inspection explains the observed transition. `LocalManagedMatchComputation.swift` lines 87–94 complete the season, apply the annual lifecycle and call `LocalSeasonRuntime.rollover` inside the final match computation. That single publication advances directly from season 1 `in-season` to season 2 `preseason-weeks`; it does not publish a same-revision `close-season` snapshot or capability boundary.

This is a safely classified blocker to the requested explicit close-season traversal. Exactly one season increment and next preseason are proven, but an observable close-season state is not. No assertion was weakened, no retry was attempted and no production correction was made.

- `pins.json`: 147 files, SHA-256 `1ca05b578cd8f898ed34846fbbb5e22783d6b046780295c71db2e35e7749b63c`.
- The runner did not write `postpins.txt` after the nonzero runtime exit; an immediate independent comparison rechecked all 147 pinned files with zero mismatches.
- `production.txt` SHA-256: `543b89a70c226242892184cf715a8ae06bdac4f5e8e8a8fdc94782427740fe62`.
- `runtime.stdout` SHA-256: `698cb984a84e6b485bd9e58b9b08c70e707d80407f19a23c24b91c1319d39a0f`.
- `runtime.stderr` SHA-256: `f183d25fcd25152d4ab9d8abb534b6a9a3dc6aeacef6207ff47bd3a66fefefbf`.
- The latest external backup is checkpoint 6 at mutation 48/revision 291: `/private/tmp/gaffer076-cont-preserved.tilBOs/checkpoint-6/game.sqlite`, SHA-256 `6c87ab54f42080cd05f47c568c756bc37fb3c545b6dc6f1a71413b7fc4cff50b`.

## Exclusions retained

No unsafe season shortcut, PHP, live profile, Keychain, migration, WK/device, wallet500, network, simulator launch or user data was used.
