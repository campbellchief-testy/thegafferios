# Legacy continuation051 — explicit new-engine descendant

PO decision: continue supported old native V1 careers with the new Swift engine, preserve exact progress/evidence and retain original archives. Full imported-career deletion remains blocked by the existing046 archive-policy guard while those archives remain. Archive erasure/export is outside this release scope. This packet implements source only; no actual conversion/import/migration, database, Keychain, claim, pointer or installed profile action is executed.

## Explicit adoption, never historical restamping

`LocalBackendAuthority.adoptLegacy(careerID:operationID:expectedAccountRevision:sourceReference:authorize:)` uses the SAME game owner, recursive operationLock, game/deletion uncertainty and existing Store. The supplied reference is an expectation, not a proof or a selected-career switch. Only the Store may read the actual current selected schema1 candidate after matching a coherent head/capture/reference/account/genesis and verifying its checksum/envelope/record. Pending Store commands require ORIGINAL recovery, not adoption or intent recomputation. Cleanup also blocks admission.

The new strict `legacy-adoption` request creates a NEW immutable schema2 candidate under the current configured context, with unchanged careerID/name and EXACT original encoded `LocalCareerRecord.json`. Factory/ensure/canonical reopen, financial tick, seed/result generation and record rewriting do not run during adoption. Its detail binds adoption version1, old reference/blob hash, exact old record/world digests and the new adoption operation's rule fingerprint. Historical simulation metadata is untouched; no V2 historical match/weekly intent or owned proof is fabricated. Outcome active-match/active-weekly fields are null.

The ordinary preflight/reserve/stage/finish protocol performs its usual two revision advances, changing only the adopted career's latest immutable reference. Account balance/ledger/genesis grant, other careers, named slot entries/timestamps/references, retired IDs and all old blob generations remain intact. Old request/candidate/head encodings remain unchanged for old families. There is no replay/reset/regrant, implicit Load, refund or newly generated career.

## Explicit saved-interval bridge

`continueLegacy(...action:authorize:)` accepts only a current authenticated `legacy-adoption` or `legacy-continuation` V2 source. Supported actions are closed and serialized in original input:

- `settleWeekly`: actual unfinanced matchPresentation/weeklyDue with nil weekly; one current weekly kernel, then weeklyPresentation.
- `acknowledgeWeekly`: no kernel/tick; actual queues select requiredChoices or office.
- `resolve(LocalPendingClubDecision)`: saved settled weekly plus actual pending contract/trial target;035 computation uses029 contract decisions or the corrected031 academy helper with ONE ensure.
- `keepOffersOpen(exactKeys)`: exact current unreviewed pending batch and accepted choice/office continuation, using the real keep-open helper.

Before and after every bridge action, existing `LocalContinuationRules.validate` checks the actual native four-friendly writer format, clocks, retained full/compact result, teams/selection, finance and queues. This is a bounded compatibility boundary, not support for arbitrary historical PHP data. Selection/full report/compact stay byte-exact; weekly stays byte-exact except the explicit one-time settlement. New bridge effects carry actual computational finance/decision/review facts and an authenticated source reference, with NO fabricated match/weekly operation IDs or binding-only echoes. Store link/recovery validation checks source phases/result effects without rerunning the weekly kernel.

Ordinary requests (including unnamed/named saves) are rejected in Authority/pure computation AND private Store source-link validation while a current adoption/bridge record has not reached office. Reads and ordinary paid Load remain available. Once office is reached, ordinary new-engine commands operate on the same preserved career under current context; subsequent new gameplay is not restricted to four friendlies. Future new match/weekly receipts belong to their real new operations. Summary APIs never relabel the historical saved report as a V2 simulated match receipt.

## Ownership, recovery and remaining integration

The V1 reader returns DATA only, never constructs `SQLiteOwnedBackendOperation` for a schema1 record, and is used solely by adoption/source recovery. General backendFields/currentBackend and V1 mutation refusal stay strict. Historical V2 lookup retains the fixed O(1) absent-candidate peek and bounded authenticated ancestry walk; adoption's actual V1 source is a verified terminal, not a forged V2 ancestor or an orphan/equal-account shortcut.

A pending051 operation always reuses its actual original request/reference/current context. Exact staged bytes are reused. An unstaged adoption privately rereads the original current V1 source and reconstructs only unchanged-record adoption; it does not use pendingBackendSource to fabricate a V2 source proof. An unstaged bridge recomputes the original explicit action from its exact owned V2 source. Unknown old durable Store pending is typed originalRecoveryRequired; no old writer, cancel/clear or new-rules replay is supplied. Existing namespace flock, SQLite commit/direct-predecessor, VFS/directory barrier, origin-preserving claim witness and shared uncertainty/deletion protocols stay unchanged. Copy-only receipts and genuine live import authority remain separate.

Newly reached read-only source identity inputs: `LocalController/LocalContinuationRules.swift` and `LocalController/LocalActionPlan.swift` (its action/error types), plus this helper. Existing public views/domain dependencies are already declared. Do not add the old controller/snapshot assembler/host merely because they share a directory. The unused old ContinuationRules.compute academy branch remains historical; this bridge uses035/031 rather than its known narrower AcademyDecisions numbering path. Identity050 must include the actual accepted source closure with049 before real generation; no old installed context is restamped here.

Status: production source implemented, uncompiled/untested. No tests/runner/capture authored, PHP/engine/database/Keychain/claim/pointer/migration/profile/app operation, selected project change or identity generation. Proportional source review and optional static feedback are separate from later test source/execution and explicit PO-authorized PHP comparison.
