# Native first-friendly bridge v1 — frozen client interface

## NEXT-FRIENDLY-019 client adapter extension

The reviewed extension adds `beginNextFriendly` with exactly the same selection and expected-version keys and 16KiB begin budget as `beginFirstFriendly`. Native fixes its fixture to -3; the original action remains fixed to -4. The client adapter exposes this as `beginNext`, sharing the existing pending-action lock, epoch checks and error handling. Neither action accepts a JS fixture selector, source ID or operation UUID. Neither implicitly retries, resumes or posts on status/mount.

Full and compact presentations accept only correlated index/round pairs `(-4,1)` and `(-3,2)`. Mixed pairs, later friendlies and league fixtures remain invalid. Actual native receipt/identity validation remains authoritative before this projection reaches the adapter. The synthetic second-pair codec tests are not a second engine/report fixture or runtime proof; the actual captured first-friendly fixture and its provenance remain unchanged.

This adapter extension alone does not enable the second-friendly screen. Native cycle retention, host integration, backend sequencing, client Continue/kickoff wiring and actual HTTP/native UI verification are separately coordinated delivery slices. The original v1 description below remains the first-friendly baseline; its first-only projection restriction is extended only by the exact pair above in the reviewed adapter.

## Original first-friendly baseline

016B/016C, 2026-12-08. Reuses the trusted bundled-mainframe envelope and existing load reply conventions. These are domain-specific messages, not a URL/body proxy. Native creates exactly one operation UUID and fixes fixture_index=-4. No mount/hash/status action submits a match.

## Requests

Every request has exact keys `version:1`, `binding:string`, `action:string`, `accountID:positive safe integer`, `epoch:nonnegative safe integer`, `careerID:positive safe integer`. Binding is the existing per-view bridge binding. Unknown/extra keys fail closed.

| action | Additional keys |
|---|---|
| careerMatchStatus | none |
| beginFirstFriendly | expected_version, starting, bench, formation, tactics, individual_tactics, playback_mode; optional mentality, planned_substitutions |
| checkMatchReceipt | none |
| confirmMatchReceipt | confirmationID |
| resumeMatchWithoutSubmission | none |

Begin encoded message <=16KiB; other messages <=2KiB. Integers reject booleans, fractional/unsafe/negative values. WK structured numeric values are validated semantically then converted to native Int before the frozen CORE010 canonicalizer; no string coercion. expected_version>=1. starting exactly11 distinct nonnegative safe integer player keys; bench<=5 distinct keys; starting/bench disjoint. formation/tactics/mentality/individual_tactics/planned_substitutions use the actual current web selection and frozen CORE010 validators/defaults. Seven tactics are positioning,possession,passing,aggression,defence,offside,marking. Individual numeric-string keys must be canonical decimal player keys, with sparse valid tactic overrides. Planned substitutions default [], max3, original array order; outgoing_player_key/incoming_player_key are player keys, earliest_minute1..120; optional new_formation and new_slot_index0..10. playback_mode is full|key-actions|critical-only|instant. No operation_id, fixture_index, receipt, digest, URL or headers accepted from JS.

confirmationID is a native-created canonical unpadded base64url encoding of32 secure bytes: regex `^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$`. It is bound to the exact current account/epoch/view/document, durable intent/revision and latest observation. No token survives view/context change or process restart.

## Replies

All replies have exactly eight common fields: accountID,epoch,careerID,phase,reason,canCheckReceipt,canContinue,canResume. reason is null or a safe fixed code (never arbitrary server/provider text). careerID is the requested positive ID, or null only when unavailable. phase is empty|unknown|confirmed|unavailable. Booleans are strict. Empty/unavailable have all capabilities false. Unknown has canCheckReceipt true, canResume false, canContinue false except the successful latest completed check described below. Confirmed has canResume true and other capabilities false.

Only a successful `checkMatchReceipt` unknown reply may add `confirmationID` and canContinue=true. Failed/negative/malformed receipt checks reject safely and retain the durable unresolved state; a later status exposes no confirmation token. `confirmMatchReceipt` acknowledges that exact candidate, returns confirmed, and never submits a match. A received, fully validated original POST200 may verify its exact latest receipt and acknowledge within the same still-live explicit begin action; begin then returns confirmed. Lost/malformed responses, cancellation, context changes and failed receipt validation always require manual Check/Continue and never mint that normal-action authority.

Only `resumeMatchWithoutSubmission` adds `result`. It performs free reads only and returns one of these exact objects:

* `{presentation:"full", resultingVersion:positive integer, match:ActualMatchReport}` — ONLY the actual original POST200 report retained in this current native process, validated against intent and immutable completed receipt. Preserve actual frames/lineups and selected playback mode; no replay generation. Report limit8MiB.
* `{presentation:"compact", resultingVersion:positive integer, summary:CompactMatchSummary}` — after response/process loss or absent valid original full report. This is NOT a MatchReport or MatchViewer input. Show actual saved score and ordered commentary with an explicit saved-summary label.

CompactMatchSummary has exactly10 keys: fixture_index,fixture_date,competition,competition_round,home_club,away_club,home_goals,away_goals,penalties,timeline. Values are validated from the owner-scoped historical summary effect. fixture_index=-4; competition_round=1; fixture_date strict YYYY-MM-DD; club/competition nonempty UTF8<=4096bytes; goals nonnegative safe integers; penalties null or exact `{home,away,winner}` with unequal nonnegative safe integer scores and consistent home|away winner. timeline<=1000 ordered exact `{action_id,minute,commentary}` objects; IDs sequential A001...A999,A1000, minute integer0..180, commentary nonempty UTF8<=4096bytes. Entire historical summary HTTP envelope <=512KiB. Native validates the complete action-ID digest/report identity against the completed receipt BEFORE mapping this sanitized UI object. Authority fields/operation UUID/digests/raw saved state are not returned to JS.

resultingVersion is the immutable receipt result_version (expected_version+1), not an inferred current career version. Client hydration must bracket its free projections with current owned career GETs and reject conflicting versions. Refresh current wallet independently; receipt score/version/history is not current-wallet authority. In full mode validate complete action IDs; in filtered playback validate the actual ordered subset against the complete historical summary, never claim filtered timeline equals all persisted actions.

Any error rejects the bridge promise with a fixed safe code; never fabricate empty/success. Native rechecks actual broker readiness/account/epoch and trusted view/document fence after every await and at dispatch/ack. Cross-document navigation invalidates; normal in-page hashes do not. Cancellation does not clear a durable outcome. All other game commands and generic POST remain blocked.
