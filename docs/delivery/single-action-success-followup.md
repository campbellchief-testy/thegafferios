# NATIVE-SUCCESS-FLOW-017 — preserve one deliberate Load or Start Match

**Decision:** routine UX follow-up authorized by the coordinator within existing parity/safety scope. Prepare/review independently; do not edit the active frozen LOAD015 native candidate. After that slice is committed, implement the small host/client sequence below and independently verify it. Core durable journal and server receipt rules are unchanged. No full task or runtime acceptance is implied by this document.

## Assessment of the current contract

LOAD015 deliberately made every received load200 unknown in the durable journal until an exact operation receipt is validated and explicitly acknowledged. Its native host/client initially exposes Check saved load → Continue for all cases. That is a safe recovery implementation, but unnecessary transaction UI on a positively completed normal user action differs from the web game's ordinary one-action load/kickoff behavior. The same distinction applies to planned firstfriendly016.

The broker's native responseReceived classification already requires a positively received typedvalid200, not merely an HTTP status or a journal phase. The flow returns unknown after that result and still requires observeReceipt+acknowledge. A small **host sequence** can perform those calls under the original deliberate Load/Start Match action, retaining native operation-specific acknowledgement and all current fences, without requiring another player tap. POST200alone never unlocks. A successful standalone Check, a reopened unknown journal or a new user gesture after an inconclusive attempt is not the same authority.

## Exact authority and normal path

On a deliberate begin action, native captures a nonpersistent one-use action context bound to the original trusted view/scene, native account/epoch/origin/career, exact prepared intent/revision and operation UUID. This is not supplied or reconstructible from JS, receipt fields, pending status, balance or a restored journal. It is never persisted across relaunch. Double-tap/reentry cannot duplicate it or dispatch a second operation.

Only a **direct positively returned typedvalid200 from that exact dispatch**, while the original action/context remains live, permits the normal-path chain:

1. Keep durable state unknown; validate current actual context and obtain the exact latest owned receipt through the existing safe GET path.
2. Match original account/career/UUID/canonical digest and all operation-specific effect/version constraints. For match, also validate the actual full report against that receipt and original accepted selection; a receipt cannot make malformed or missing fullframes into a valid full replay.
3. Revalidate latest observation, actual broker/view/scene/account/epoch and durable revision at native acknowledgement under the existing atomic admission/fence. Explicitly call native acknowledge from the still-live original action context; do not weaken journal/flow APIs or treat a GET as acknowledgement. Consume the transient action capability once.
4. Load: free continue, coherent projection hydration and fresh current-wallet GET; open actual Office only when all required reads/identity/version guards pass. Match: enter the existing actual report/lineups/Retro presentation using original valid report. Preserve existing meaningful preview/lineup/playback controls; add no technical Check/receipt-confirm stage to successful normal play.

A phase==unknown check alone is never enough to infer a positive POST. The owner must retain the direct typed dispatch-result provenance separately from any caught/recovered failure. Do not add an exploitable boolean or caller-provided `autoAck` switch. If an internal typed begin result is necessary, scope it to native authority and keep the public message boundary closed.

## Recovery and cancellation remain explicit

A lost/truncated/malformed/non200 POST, unresolved thrown dispatch, absent/corrupt/failed receipt, version/digest/report mismatch, prior/failed-later observation, superseded view/action, background/cancel/scene/account/epoch change revokes the normal-path capability. Do not later resume the chain on a timer/status refresh. Preserve durable pending/unknown/rejected state and use existing explicit **Check saved load/match** and **Continue/View saved result** recovery. There is no automatic mutation retry, replacement key, implicit receipt acknowledgement or new registration/credit grant.

A standalone receipt Check never acknowledges, even when it finds completed. Startup/hash/relaunch/sign-in/free refresh never creates the normal-action capability. Beforeforward/not_observed remains nonterminal; it cannot authorize a new attempt. All prepared/rejected/corrupt-journal blocking rules remain as currently reviewed until a separate terminal-fencing feature is specified.

Once native acknowledgement has actually committed, a free continuation/projection/current-wallet failure is a **free-read recovery**: keep confirmed/consumed durable resolution and offer Resume/Refresh without another POST or charge. Do not inaccurately downgrade a durable confirmed operation to unknown or demand a second paid load. Existing context failures still prevent showing an old-account body. A match receipt after lost full response supports the honest compact fallback; it never licenses regenerated highlights or reroll.

## Small implementation ownership and tests

- iOS developer owns a follow-up native owner sequence after LOAD015 freeze/commit; reuse existing LoadFlow/Port/Journal calls and last-point broker/view/ack admission. Freeze any necessary small typed internal dispatch-result provenance/cancellation hook before editing. No server/engine/wallet/framework change.
- Client developer owns a separate small normal-success reply/Office or kickoff adapter update and focused tests. Public replies contain only already-approved bounded data; no raw receipt, journal, permit, token or new arbitrary command. Recovery buttons remain available only where needed.
- Independent QA reviews exact normal versus recovery authority and affected tests; root runs the actual current-target single-action flow and controlled losses serially. Commit each scoped source/fix/evidence slice with root fallback. Until this follow-up passes, existing three-step UI is an interim safety implementation, not required production parity.

| Case | Independently testable result |
|---|---|
| UX017-01 normal load | One explicit Load, exactly one POST/UUID/debit, then exact receipt read/nativeack/free continuation/coherent Office+freshwallet. No Check/Continue technical interaction required. Receipt read failure prevents normal opening. |
| UX017-02 normal kickoff | One explicit source kickoff, exactly one keyed firstfriendlyPOST, exact latest receipt+valid full-report identity and nativeack, existing presentation unchanged. Invalid receipt or report cannot be shown as success. |
| UX017-03 receipt not bypass | Typedvalid200 without successful exact receipt leaves pending/unknown and recovery UI. Wrong nonce/digest/account/expected/result version, corrupt503 or failed-later observation cannot use prior authority. Core GET-alone and POST200-alone tests remain valid. |
| UX017-04 no borrowed authority | Standalone Check/status/hash/relaunch/background restore, lostPOST even if a later receipt exists, another scene/view/account/epoch and doubletap cannot activate normal-path auto-sequencing. Recovery needs its own explicit action. |
| UX017-05 cancellation/admission | Cancel/context change before receipt/ack aborts this chain without mutation retry or journal clearing. Race immediately before native acknowledgement is fenced atomically; tests exercise change between read and ack and newer observation invalidation. |
| UX017-06 free failure | After a committed nativeack, failed career/projection/wallet read retains confirmed/consumed state and only free Resume/Refresh. Retry never debits, starts a new match or changes authoritative score. |
| UX017-07 runtime/provenance | Pin actual source/binary/assets/controlled fixture, demonstrate successful one-action load and kickoff plus the explicit lost/failed-receipt recovery variant. Label synthetic Apple provider separately; no real Apple/device/full-journey claim. |

This overlay refines normal-success UX in native-career-load-integration-packet.md and native-first-friendly-integration-packet.md. Their unknown/recovery, authority, data/version/receipt and firstjourney gates remain in force. Stable61task/183criteria and immutable historical QA are unchanged; independent follow-up evidence is required before claiming the new sequence shipped.
