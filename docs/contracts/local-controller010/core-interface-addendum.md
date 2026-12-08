# Controller010 C1–C4 interface freeze candidate

Read-only addendum to design8f78dad7 and Architect verdict35194e86. No implementation yet. Projection009's eleven files remain frozen. This selects the existing additive design; no error-terminal/cancel/reset schema is added.

## Exact bounded source ownership

New `app/apple/LocalController/{LocalActionPlan,LocalGameController,LocalSnapshotAssembler,LocalContinuationRules}.swift`, `app/apple/LocalControllerTests/LocalGameControllerTests.swift`, `app/apple/test-native-local-game-controller.sh`, `app/apple/LocalController/README.md`. Existing `LocalGameEngine/LocalStore/LocalGameStore.swift` only for additive reviewOffers/acknowledgeWeekly, coherent capture, shared deterministic preflight and prepared reserve. Permit LocalCareerRecord.swift solely to expose/reuse existing validation if required; preserve schemas/encodings/caps. No projection/domain rule, old remote, host/project/client or renderer edits in this packet.

## C1: shared deterministic admission, before reserve

Opaque native types have internal initializers; neither JS nor a caller-created dictionary can construct a capture/preflight ticket.

```swift
// All are native/private values, never bridge payloads.
struct LocalStoreCapture {
    let account: LocalAccountSnapshot
    let currentReference: LocalCareerReference?
    let currentRecord: LocalCareerRecord?
    // private account key/genesis/head bytes+hash bind this capture to its store.
}
struct LocalPreparedCommit {
    // private capture binding, immutable command/input/source/result,
    // validated candidate/reserve-head/completion-head encodings+hashes.
}

LocalGameStore.captureCurrent(expectedAccountRevision: Int64? = nil)
    throws -> LocalStoreCapture
LocalGameStore.readForAction(careerID: String, expectedAccountRevision: Int64)
    throws -> LocalStoreCapture
LocalGameStore.preflight(capture: LocalStoreCapture,
    action: LocalStoredAction, careerID: String,
    input: LocalJSONValue, result: LocalCareerRecord)
    throws -> LocalPreparedCommit
LocalGameStore.reservePrepared(_ prepared: LocalPreparedCommit,
    authorize: () throws -> Void) throws -> LocalPendingCommand
LocalGameStore.requireCurrent(_ capture: LocalStoreCapture) throws
```

`captureCurrent` reads the ready head, current ref and that exact immutable record in ONE account lock (or a truthful no-current state). It may return the actual pending slot privately; `readForAction` additionally rejects pending, wrong-current and stale revision. Initial creation captures the ready library/head with no pending. No arbitrary noncurrent save is freely opened for JS.

The controller computes the actual pure transform and validates world/report/selection/continuation/clock/queue coherence first. A normal thrown choice returns before preflight/reserve; source input/head/wallet stay unchanged. Returned business rejection is a valid changed result and continues normally.

`preflight` reuses the store's real LocalPendingCommand/record/reference validators and LocalStoreCodec, NOT copied cap formulas. On the captured genesis/head it builds the exact prospective pending input (64KiB), candidate wrapper/reference, reserve head and completion head, including actual predecessor hashes, metadata and revision bounds. Check all field/aggregate/read-write budgets and allowed transitions before writing anything. Candidate is NOT written by dry validation. Bind the prepared immutable result and input to exact account genesis/head revision/hash/current ref and compatibility pins.

`reservePrepared` re-reads under the account lock and matches all bindings before accepting; reuses shared validation then commits the already-preflighted reservation. Stage/finish use ONLY prepared original result and returned original command through existing store methods. No deterministic metadata/size failure should first appear after reservation. I/O remains fallible. Explicit pending recovery performs the same shared candidate/finish-head preflight against the already accepted original command before staging/finishing; no new reserve and no new input. Helpers may be factored internally rather than duplicate encode/read predicates. Existing core APIs remain test/internal compatibility, not exposed as generic bridge writers.

Compatibility data inside private plan input is exact `{planSchema,worldSchema,careerRecordSchema,ruleManifestSHA256,worldBundleSHA256,countryCatalogueSHA256}`. The rule manifest covers RNG, generation, selection, compatibility/spatial engines, report projection, aftermath, weekly, choices and continuation rules that can change the prepared/recomputed record. Even a staged candidate must pass compatibility and semantic checks before finish. Incompatible pending stays unavailable; no automatic migration/reset/rekey.

## C2: uncertain writes and free reconciliation

Controller reply is a discriminated native union: `snapshot`, `rejectedBeforeAcceptance`, `outcomeUnknown`, or `unavailableRead`. Fixed safe error codes distinguish stale, busy, insufficientCredits, protectedDataUnavailable, corruptStore, unsupportedSize, incompatibleRecovery and actual known domain rejection; never raw localized/provider text.

Domain/preflight errors before write admission are known nonacceptance. Any possibly mutating I/O/Keychain failure during initial open, reserve, stage, finish or explicit Load is outcomeUnknown until a FREE coherent store capture proves old, pending or committed state. Suppress prepared output and new mutations meanwhile. Keep the original captured revision/source/action identity privately. Do not refresh a revision and retry Load, regenerate seed/handle, change terms or clear pending.

Free reconciliation may finish only the store's exact durability/witness repair; it never executes game/weekly/choice functions. If the original committed source/result/ref or load ledger successor is proven, present that saved state. If original pending exists, present explicit Finish interrupted action (same source/input only). If no new acceptance occurred, permit a newly explicit user action after refreshed state; never an automatic retry. Corrupt/protected/unreadable state remains unavailable, not empty library/500. A projection/delivery failure after known commit is saved-game presentation unavailable plus free refresh, never failed gameplay or rollback.

## C3: capture and delivery coherence

Both library/current resume and action preparation use the atomic capture API. Heavy projections run outside the lock on that immutable capture. Before any reply, recheck synchronized native context AND `requireCurrent(capture)`; discard stale/mixed-generation results. A successful commit obtains a new coherent capture before assembly. Do not combine wallet from one library read and record from another.

Snapshot exact durable fields are `accountRevision` and `careerBlobRevision`; ephemeral context fields are `nativeAccountEpoch` and `viewEpoch` (native-issued opaque epochs). WK document binding stays private. Restart does not mutate durable versions/credits but creates fresh runtime epochs. Echoed native epochs may be required as stale-call guards; they do not select an account or confer authority. Strict bridge dispatch also binds the actual trusted main frame/document and current native identity.

Explicit snapshot assembly unwraps only source club.club/divisions.divisions/fixtures.fixtures and retains actual squad/calendar data. Validate the full shape against real projection fixtures. Actual full report/private compact/weekly/selection/continuation remain one coherent record. Finite account credits never come from economy cash. Projection normalization is never saved. Out-of-safe-range public numeric display values fail visibly without changing/clamping native Int64 state.

## Separate library/setup contract (before any current career)

`localLibrary` returns a distinct `LocalLibraryReply`, NOT an incomplete LocalCareerSnapshot: `{schemaVersion,accountRevision,nativeAccountEpoch,viewEpoch,draftScope,credits,careers,currentCareerID,pendingAction,setup}`. `careers` is the native-owned list of `{id:opaqueUUID,name,clubName,season,displayedWeek,careerBlobRevision}`. `currentCareerID` is nullable; no numeric ID aliases. Credits are `{balance,unlimited:false}` from the account head. Pending summary never exports original input/seed/digest/source path.

`setup` is `{clubOptions,countryOptions}` from the pinned native bundle/catalogue. Options contain opaque native optionID plus public label/division/country/playable metadata; include an explicit custom-name option if supported by the actual factory. Creation accepts exact `clubOptionID`, `countryOptionID`, `careerName` and `customClubName` only where applicable. Native resolves options and applies actual factory name-lookup semantics, not JS reconstructed raw catalogue IDs. No world/seed/override enters from JS. Exact option labels/list/order require a source-backed setup fixture before host acceptance.

`draftScope` is opaque and stable for the local profile, distinct from runtime epochs: derive a fixed versioned hash from the account's random durable genesis ID, NEVER email/Apple userID/public account selector. Expose the same draftScope in LocalCareerSnapshot too. Normal restart preserves it while epochs renew; another profile gets another scope. Drafts are UI state keyed by this scope plus opaque careerID and have no authority to bypass current native selection/revision validation.

Local career metadata is a distinct typed model: `{id:String,name,club_name,season,game_week,last_saved_at:null,save_mode:'current-only'}`. It does NOT fabricate a manual_saves array/counter. `capabilities.namedSaveSlots=false` and currentSave capability gate the local UI before named-slot controls/0-of-5 reads. `saveLocalCareer` accepts only current careerID/expectedAccountRevision plus native context echoes; manualName or other unsupported keys reject before acceptance. It may persist the same coherent current record via the existing saveCareer action, free, returning saved-current rather than claiming a named checkpoint. No Date.now timestamp on reads and no silent ignored name. Durable named slots/timestamps require a later explicit metadata design/migration. Web metadata remains unchanged in its separate platform type.

Runtime epochs are native-issued opaque strings. Strict requests after native binding echo expectedNativeAccountEpoch/expectedViewEpoch only as stale-call guards, never account or operation selectors; the actual WK document binding/identity remains native. Identity replacement recreates the bound local document/platform so old closures cannot handshake into another profile. Initial localLibrary is permitted only through that new trusted native binding; it never selects an account from JS.

Freeze failure disposition separately from payload shape: known domain/decode/preflight/stale failure is rejectedBeforeAcceptance; ambiguous writes are outcomeUnknown with free read reconciliation; incompatible/corrupt/locked pending is recoveryUnavailable without reset; a known saved commit whose projection/delivery is unavailable is snapshotUnavailable with free refresh. Never turn these into ordinary hidden Load/action retries.

## C4: one immediate, synchronized admission authority

Use one small native `LocalContextAuthority` owned by LocalGameController, not another serial-worker cached flag. Its short mutex protects active identity/account/document/view epochs, invalidation and issuance/consumption of one-use logical admission leases. Main lifecycle callbacks update/revoke delivery synchronously through this authority immediately; they do not queue invalidation behind CPU work.

A lease binds one exact prepared operation, source revision/hash and finite allowed steps. For an ordinary prepared action the prevalidated reserve→stage→finish attempt may be admitted as one finite synchronous sequence; a recovery lease permits only original stage/finish, a Load lease only that explicit debit, and initial-open lease only that identity's account opening. Every mutating call consumes its matching step. No new source/parameters or second operation can reuse the lease. Lease issuance is the linearization point: invalidation before issuance denies mutation; invalidation after issuance may allow the exact already-admitted old-account atomic attempt to finish, but revokes all old-context reply delivery immediately.

The authority mutex is NEVER held over game computation, filesystem/Keychain work or await. It atomically issues the logical lease, then releases. Store callbacks consume/check lease steps under a short mutex while holding the store lock. No path holds the authority mutex while acquiring a file lock: nested order is store→authority; lifecycle invalidation touches authority only. The lease lives logically through admitted synchronous work, not as a long-held UI-blocking mutex. CPU preparation/projection is off MainActor and outside leases. The worker prevents reentrancy with an in-flight token; the authority, not that token, handles concurrent lifecycle events. Stale responses are discarded after await and immediately before WK reply.

Explicit tests bracket invalidation before admission, after reservation, during final publication and before reply; admitted old-account work may persist once but never leak to the new context. Protected-data errors still follow C2. No lock crosses await and no main-thread wait on long work. This concrete logical-lease interpretation requires Architect confirmation; it is not a claim that a cached epoch read is atomic.

## Actual progression/source guard closure

Use reviewed local first-friendly and pure Weekly rules inside checked typed commands, not remote receipt identities. DM confirmed actual WeeklyAccountsService invokes Economy.processWeeklyTick after source interval/clock/stage/employment guards, with no hidden second Living tick. The first-loop controller must enforce corresponding native persisted continuation and source match/report/clock/marketTick/contractTick/employed guards, then compare complete post-world/result. Unsupported progression rejects before reserve. KeepOpen is reviewOffers with the actual complete native batch captured in input, never saveCareer. Explicit acknowledgeWeekly changes presentation/required-choice continuation only; actual remaining queues determine saved Office. No timer-driven financial action.

Root/protection/Apple-only/host composition remain the previous proposal as qualified by verdict35194e86: fixed native identity scope, device-only claims, Complete protection from file creation, no-backup LIMITED DEVELOPMENT policy only, shipping restore/retention gates open. Separate cursor checkpointing is later and not part of this core packet. Native production composition replacement is a separate reviewed host/client slice, with no custom account/gameplay/API fallback.
