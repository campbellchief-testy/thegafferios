# Independent frontend076 full-season traversal — classified runtime blocker

## Accepted source and QA harness

- Accepted production base: `2430f7f48deebd0e6b44da79de7f03b66c09188b`.
- QA authoring commit: `66bd689` (`Add bounded native full-season traversal QA`).
- QA-only helper correction commit: `bfa765543da6f8c7ad5e6c3a508ef79628120b68` (`Correct full-season QA helper signatures`).
- Branch: `delivery/local-fullseason076-qa`.
- Production files were not edited.

The harness creates one disposable ordinary Liverpool career with seed `18241`. It drives only advertised frontend/controller capabilities, uses one full-Watch managed match followed by instant simulation, never calls `completeSeason`, and checks wallet/career/archive coherence after every accepted mutation. Every eight accepted mutations it destroys and rebuilds the Store/authority/Controller stack, then requires exact record bytes, evidence, account revision, and free read-only resume.

## Preserved authoring failure

The first invocation is retained at:

`/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend076-build.B8t1fJ`

- Started `2026-12-10 22:51:50 UTC`; ended `22:51:55 UTC`.
- Protected-C compile exit `0`; Swift compile exit `1`; runner exit `1`; runtime did not start.
- Cause: QA-only helper call labels and an accidentally nested asynchronous return. No production source failed.
- `compile.stderr` SHA-256: `d0335c8e2601b6fbbe477e7e89cd2681cee6dc8846eefe54d63ffbabaeabed24`.

Those QA-only errors were corrected in `bfa7655` before the single corrected traversal below.

## Corrected pinned run

Immutable run directory:

`/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend076-build.zkZrOq`

- Runner started `2026-12-10 22:52:23 UTC` and ended `23:43:44 UTC`.
- Protected-C compile exit `0`.
- Swift compile started `22:52:23`, ended `22:55:50`, and exited `0` (3 minutes 27 seconds).
- Runtime started `22:55:50`, ended `23:43:44`, and exited `133` after 47 minutes 54 seconds.
- Runner exit `133`.
- `pins.json` covers 147 inputs and has SHA-256 `dd29d9bfa8c0acfd734d91a7b57fdd047bb7776f59edb668028c638d679e33fc`.
- An immediate independent post-failure comparison found `147` files checked and `0` mismatches. The runner's normal `postpins.txt` was not written because runtime exited nonzero.
- `runtime.stdout` SHA-256: `968457b943451e247adfc9dcf89e04ecad2a63dc3f68a69b2d115ead563c08b0`.
- `runtime.stderr` SHA-256: `e7de021f458239bb2f944f06c172b5c36cb3493a6afe2839d52d59b6f801cb88`.

## Measured progress

Before the blocker, the runtime completed 53 accepted mutations on season 1:

- 14 successful matches: one full Watch and 13 instant simulations.
- 14 weekly-process actions and 14 weekly acknowledgements.
- 11 required-choice actions.
- Six byte-exact cold resume checkpoints, most recently mutation 48 at published account revision 99.
- Preseason completed and the run progressed through multiple in-season match/weekly cycles.
- No dead-end, stale revision, stale context, wallet drift, archive drift, or persistence uncertainty occurred in the accepted prefix.

The fifteenth match attempt was logged as:

```text
STEP076 #54 action=playLocalMatch revision=109 season=1 stage=in-season continuation=office
FAIL076 stage=playLocalMatch envelope={"error":{"code":"invalidSelection","disposition":"rejectedBeforeAcceptance"},"kind":"rejectedBeforeAcceptance"}
```

The same revision snapshot advertised `playMatch`. Immediately before dispatch, the harness obtained a fresh read-only `localTeamAdvice` selection from that same account revision and used the controller's own fixture-ordering rules. The request was rejected before acceptance; there was no write, uncertainty, or post-acceptance failure.

This is a bounded runtime blocker to the requested complete-season proof. The accepted prefix demonstrates durable progression through preseason and part of the season, but it does **not** prove close-season ordering, exactly-one season increment, or return to next preseason. No production correction or retry was attempted.

## Exclusions retained

No PHP, live profile, Keychain, migration, WK/device, wallet500, network, `completeSeason`, simulator launch, or user data was used.
