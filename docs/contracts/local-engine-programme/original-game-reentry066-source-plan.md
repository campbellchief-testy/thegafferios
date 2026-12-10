# Architect066 — explicit original game reentry

Proceed. Actual clean main `6294b840b2919819c75ac7e4e3842e2b9356c33d` has the reported gap. SQLiteUncertainAttempt.mutation.proves intentionally covers unchanged source, reserved pending and completed states; it must not be treated as a completed receipt. A revoked authorization at reservePrepared leaves no DB pending but real native retained intent. Finish currently cannot retry it. No product decision, Store/schema/public proof or frontend protocol change is needed.

## Exact bounded packet

Production: `app/apple/LocalBackendAuthority036/LocalBackendAuthority.swift` and its existing `README.md` only. Tests: new `app/apple/LocalBackendStorageTests053/GameReentryTests.swift`, plus existing `BackendStorageTests.swift` and `test-native-backend-storage.sh` to register/include a closed `--game-reentry` suite. Reuse existing053 disposable Harness/Assets/Claims; no fixture/store seam or new framework. Separate subsequent artifact-only identity refresh remains its owner;127-source descriptor list need not change.

## One private original game attempt

Replace the loose game uncertainty with ONE private retained GameAttempt containing actual opaque SQLitePreparedCommit, corresponding SQLiteUncertainAttempt.mutation evidence, and a native-only reservation-retry eligibility bit set from the ORIGINAL publish(reserve:true) route. The bit records provenance, not caller permission; prepared.recovery is fileprivate and must NOT be exposed. Exact command/result/reference are obtained from that prepared value. Install before first reserve/stage authorization or write. Never accept replacement request/source/context/ID/seed/result, never re-preflight an unchanged original, never construct proof or candidate bytes outside Store.

If retaining uncertainty as a separate field is mechanically smaller, update/clear BOTH in one helper and maintain a strict paired invariant; one GameAttempt is preferred to eliminate stale prepared/evidence pairs. hasUnresolvedGameOperation/FrontendOperation must reflect this retained attempt, including failures of final reply authorization. Reads/getters never release it.

The old requireGameCertain must not silently discard an unreserved retained original merely because proves accepts unchanged head. With a retained GameAttempt, reject fresh mutation/load/delete and direct users to explicit finishPending. The no-attempt path remains as before. This removes reliance on the current private fresh-perform clearing escape hatch and keeps frontend unknown blocking honest. Finish is the sole original recovery transition. Successful fixed completion can clear; unrelated successful reads, a new operation request or altered head cannot.

## Explicit Finish branches

Under existing owner lock and mutation guard, authorize, require no paid load/deletion and capture fresh current state. Validate retained descriptor.context matches configured context and descriptor.operationID/command/source/result/reference agree with retained preparation. Do not use request data from client.

1. Retained attempt + no DB pending + EXACT unchanged source: require original reservation-retry eligibility, sameNamespace/head, sameNamedState (includes retirement/cleanup), current selection/reference/record and account snapshot equality with original proofSource, no staged record and no pending. Require evidence.proves as additional consistency, NOT as completion. Call existing publish pipeline on SAME retained prepared with reserve:true; Store.reservePrepared performs authoritative under-lock CAS. No compute, factory, timestamp, RNG or replacement intent. If it fails, retain same original again.
2. Retained attempt + DB pending: pending must equal its original command and evidence must prove that exact capture. Reject a different pending command; do not overwrite native original with it. Reuse SAME retained prepared with reserve:false (stage validates immutable candidate bytes and finish validates source links). Do not rerun computation just because process-local original is available. Never use reserve:true for a recovery-derived preparation.
3. Retained attempt + no pending + changed head: require actual COMPLETED branch, including expected revision reserved+1/current reference/result/unchanged balance+ledger, evidence.proves AND ownedBackendOperation for exact original candidate. Existing ownership/current checks remain mandatory. Return alreadyCompleted only after final authorized reply/current proof. Unchanged-source proves alone is never sufficient. Any unrelated changed head, swapped origin, deletion/manual-slot change or absent completed owned candidate fails closed and retains original.
4. No retained attempt: preserve existing actual on-disk pending recovery (strict descriptor/fingerprint, staged candidate or authentic original recomputation only when needed). PreflightRecoveryBackend can install a new retained attempt for failures, marked NOT eligible for fresh reservation. No no-pending original is guessed after process death.

Compute final reply FIRST (reply performs authorize + requireOwnedBackendCurrent), then clear original and return, with no throwing callback after clearance. Current publish and completed Finish clear before final reply; fix that order so a lost/revoked final reply can still be explicitly checked. Do not clear after a merely successful store.captureCurrent. Keep exact original expected/reserved/published/current revision semantics.

Do not change SQLiteUncertainAttempt.proves, Store constructors, reserve/stage/finish, proof constructors, candidate codecs, durability, schema or financial logic. Its existing broad proves contract is useful; this owner must distinguish unchanged versus completed explicitly.

## Reentry and mutual exclusion

NSRecursiveLock alone permits authorize callbacks to reenter same owner. Add ONE private executingMutation flag covering externally entered game perform/saveNamed/finishPending, beginPaidLoad/finishOriginalPaidLoad and deleteCareer/finishDeletion. Check/set BEFORE the first authorize callback; defer clear on every exit. Reject reentrant public mutations before any capture/computation/uncertainty replacement. Keep paidLoadAttempt/executingPaidLoad/deletionAttempt mutual exclusion and their status behavior; do not weaken paid-load proof.

Use small private performCore/finishPendingCore helpers for legitimate saveNamed→perform and saveNamed→finish delegation under a SINGLE guarded outer operation. Thin createNamed/adoptLegacy/continueLegacy wrappers can still delegate directly to guarded public perform because they do not authorize or mutate first. Do not allow arbitrary internal bypass tokens or convert recursive locking into a new framework. Guard getter/read paths remain nonmutating and may report debt; no reentrant read can clear an attempt.

Potential concurrent other-owner changes still use existing Store CAS; the flag protects this owner's original against callback recursion, not database concurrency. Keep flags scoped under operationLock and authorization closures synchronous.

## Focused native acceptance, no match kernel

New --game-reentry suite uses actual WorldFactory createNamed (one real fresh creation) and actual .save of its record; no match/weekly/AI engine or PHP oracle. Only bounded disposable native storage executes later, after identity refresh.

- Revoke on the actual reserve authorization callback (direct perform/create first authorize succeeds, reserve authorize throws): assert head/ledger/balance/careers unchanged and no pending, owner unresolved true. Free capture/library/resume and named/diagnostic reads preserve debt.
- Explicit Finish with restored authorization commits SAME original once, expected candidate key/revisions/labels/seed/saved bytes, unchanged ledger/balance. Save verifies whole original record bytes; create verifies original careerID/seed/labels and only that one new career. No new request/ID/clock is supplied to Finish.
- Denied explicit retry retains original; subsequent valid Finish succeeds. Fresh perform/load/delete cannot abandon it. Completed-but-final-reply-denied returns debt then alreadyCompleted on explicit Finish without new head/ledger effects.
- Actual fault after reserve and after candidate stage exercises retained same-prepared Finish; existing cold-owner pending/staged recovery still works. Changed head/different pending/wrong context fail closed and keep original; generate competing real .save/valid load through a separately controlled owner, never SQL mutation or new proof seam.
- Nested perform/Finish/load/delete from authorize callbacks reject before changing outer original. Verify legitimate saveNamed internal delegation still succeeds, timestamp captured once, existing paid/deletion mutual exclusion retained.

Existing053 authority/recovery slice can be run proportionately if these paths change its expectations. No wallet500/all-engine rerun is warranted for this bounded owner recovery change; no changes to historical evidence.064 QA source and065 host source can proceed independently. No runtime/compiler/account action occurred during this consultation; faithful implementation has no further routine Architect gate.
