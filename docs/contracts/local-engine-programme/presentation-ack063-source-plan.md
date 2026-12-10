# Architect063 — ordinary presentation acknowledgement

Verdict: implement this bounded missing ordinary V2 operation. No schema, SQL, proof constructor, authority entrypoint, framework or legacy-family widening is needed. Faithful implementation may proceed without another routine Architect gate. This is design/source inspection, not executable validation.

Inspected checkout: `/Users/lukecampbell/GitHub/thegafferios`, clean HEAD `d85b4b74dd7069b88b13f805b6cb52eb4a7f6117` (10 December 2026). Read AGENTS/current scheduling override, coordination, game/visual baseline, source-prep handoff and its 33 pins. All33 pins verified against this checkout in the accompanying manifest. Wallet evidence is not a frontend prerequisite; no running frozen QA snapshot was touched.

## Exact production packet

Existing paths under `app/apple/` only:

1. `LocalBackendAuthority036/LocalBackendOperation.swift`: closed native request/action plus outcome structural validation.
2. `LocalBackendAuthority036/LocalBackendOperationCodec.swift`: strict encoding/decoding.
3. `LocalBackendAuthority036/LocalBackendComputation.swift`: pure acknowledgement validation/result and narrow offer-review provenance admission.
4. `LocalSQLiteStore017/LocalSQLiteGameStore.swift`: independent source-link/result proof checks, including offer-review predecessor validation.
5. `LocalBackendAuthority036/README.md`: operation, two modes, exact preservation, provenance, and honest validation status.

No change to038,051, old LocalController, source kernels, selected host, record schema, SQL schema or public proof interfaces. Existing `perform` / finishPending / saveCareer storage category, preflight, immutable candidate, recovery and durability paths remain authoritative. Test sources are a later separately owned packet; identity regeneration follows source integration under its existing owner.

## Closed request and codec

Use one internal action enum in Operation.swift:

- `LocalBackendPresentationAcknowledgement.weekly(sourceMatch:String, sourceWeekly:String)`
- `.seasonAdvancedMatch(sourceMatch:String)`
- `LocalBackendRequest.acknowledgePresentation(LocalBackendPresentationAcknowledgement)`; family `presentation-acknowledgement`.

Strict disjoint canonical request objects:

- `{family:"presentation-acknowledgement", mode:"weekly", source_match:<operation>, source_weekly:<operation>}`
- `{family:"presentation-acknowledgement", mode:"season-advanced-match", source_match:<operation>}`

IDs pass operationParts/operation, both must belong to the career and match actual captured owned references. Reject null weekly, extra keys, unknown modes, mixed shapes, untyped values and legacy families. The enum has no caller-selected continuation, eligible flag, world, finance, report, identity or arbitrary effect. Descriptor hashes/intent/version/order semantics stay unchanged.

JS later supplies only careerID, expectedAccountRevision, and existing native/document epoch echoes. The native frontend derives the actual closed mode and operation IDs from coherent `currentBackend` + `activeBackendSources` captures, never from JS or mutable reports/history selection. Its general bridge wiring is outside this five-path packet.

## Exact successor and outcome

Implement a small internal read-only acknowledgement helper in Computation.swift, callable by computation and Store with already authenticated source record, request and match/weekly projections. It validates and returns the exact successor and expected effect; it cannot mint an owned proof. Do not route through051 or call its validateLegacy/require four-friendly restrictions.

Construct the successor directly with the original careerID/name/world/selection/report/compact/weekly and only a new continuation. Return early, like manualSave: do NOT enter the generic SnapshotAdapter.reopen/compact-decode/domain-ensure path for an acknowledgement.

Both modes use actual `LocalContinuationRules.requiresChoices(source.world)` (only this general read-only queue predicate, NOT LocalContinuationRules.validate). Any expired adult human contract, pending trialist review or unreviewed pending offer yields requiredChoices; otherwise Office. Propagate malformed queue evidence. Do not infer Office from absence of expired contracts alone. This matches existing nextPhase behavior and adds no policy.

Outcome keeps the existing exact nine-key outer shape. Add family to its allowlist. fixture_index/report_identity are null, season_advanced is false (acknowledgement does not advance a season). source_match is the actual match ID; source_weekly is actual weekly ID in weekly mode, null in final mode. detail has EXACT keys `{acknowledgement_version:1, mode:<closed mode>, continuation:<requiredChoices|office>}`. No financial-review Boolean is accepted or persisted. For this family validate the mode/source cardinality explicitly instead of falling through the old null-source rule. Neither active field may be SELF.

### Weekly presentation mode

Require current source continuation weeklyPresentation and a nonnil weekly payload; reject all051 bridge predecessors explicitly. Require original active match/weekly references equal the captured opaque proofs and requested IDs. Match must be a validated ordinary MATCH with season_advanced=false. Validate retained current report identity using the existing match identity checks. Weekly must be actual WEEKLY, reference later than match and no later than current source, owned same account/genesis/career/context, request/outcome source_match equal original match ID. Reproject its035 ledger against original match world and require equality with its stored outcome. Require current decisionContext with settled world, and source weekly payload bytes equal original weekly.record.weekly bytes. Do not compute settlement again. Preserve exact original active_match and active_weekly immutable references.

The acknowledgement can consume an ordinary save/manual-save preserving weeklyPresentation if these same authenticated bindings and exact evidence remain valid. This allows honest saved-phase continuation, but does NOT re-establish financial offer-review eligibility: see predecessor check below.

### Already-financed season-advanced match mode

Require current continuation matchPresentation, weekly=nil, ordinary owned active MATCH with season_advanced=true, and no active weekly. Validate `LocalOwnedMatchSummary.validateMatch` against the immutable match's independent compact; final rollover intentionally removed current world report slots. Validate source compact identity against that same outcome and require current interval match (sameInterval includeMarket:true). Do not demand a removed retained slot or invent a weekly. Preserve active_match = original match reference and active_weekly = null, including when target phase is Office. This is exactly the existing038 final-financed representation, so038 continues protecting the actual queues/interval on later progression.

Use the saved full report's existing season_finance/season_review for display in the later frontend packet; never copy season_finance into record.weekly.032 already performed weekly, season completion, annual work and rollover. `.completeSeason` is a different computation that does not run annual/rollover and is not a substitute acknowledgement.

If real final queues exist, target requiredChoices. Its nil-weekly binding does not authorize035 `.decision` or financial keepOffersOpen. The later full frontend packet must use the actual general029/031 command for such queues, and general economy.reviewOffers for opening/new-season offers. Do not fabricate a weekly to fit the pending035 shortcut.

## Store proof and no-economic-effect invariants

Extend backendLinks with an explicit family branch, BEFORE generic carry-or-clear acceptance. Rehydrate predecessor, original active match and optional weekly with existing backendFields ownership/genesis/ancestry checks. All reference revisions are at most the immediate source revision; weekly is after match. Require request IDs, outcome sources and bindings exactly agree; reject swapped/stale/historical/orphan sources, cleared/replaced bindings and self markers. Invoke the read-only acknowledgement helper and compare expected successor record bytes and expected outcome/detail. Validate the original match request family and weekly request source, not only asserted outcome labels. Existing context/name/descriptor source checks remain mandatory.

Explicit byte equality: original and successor careerID/name, world.state, selection, full report, compact and weekly must match via existing bounded LocalStoreCodec bytes (or whole expected record bytes). Only continuation differs in record; descriptor/outcome is the new immutable effect. Whole-world equality preserves seeds, calendar tick/week/contract_tick/season/stage, market_tick, all clubs/players/queues/cash/budgets, football ledger, and report history. No kernel, ensure, weekly, CPU, transfer, contract, season or RNG call is permitted.

Account ledger,500-credit grant/debits, balance, claims and retained archives are unchanged; this ordinary save-category operation still consumes the existing reservation/publication revisions and updates its immutable career reference. Do not confuse unchanged financial ledger with unchanged account revision. Existing same-intent replay returns prior receipt with no new head/world/debit; changed intent/mode/source IDs conflicts. Existing Finish must replay only its original descriptor and frozen source under compatible rules. No generic mutation/SQL seam is introduced.

## Financial keepOffersOpen provenance

Keep existing current-family weekly/decision admissions exactly. Add only: current is an OWNED validated presentation-acknowledgement, mode weekly; its stored source IDs/bindings equal the same original owned match+weekly; its command.source equals that original weekly.reference; and that original source record is weeklyPresentation. The acknowledgement validation above proves unchanged world/payload and correct target phase. This makes direct WEEKLY → valid ACK → financial keepOffersOpen work, without trusting a family string/detail echo.

Compute checks current.command.source and owned weekly proof. Store independently loads the current predecessor's original command/source from its authenticated V2 fields and enforces the same equality. No generic ancestry walk, 'latest weekly', saved history or client Boolean may confer eligibility. ACK from save/manual-save, ACK after another ACK, final-mode ACK, generic save after ACK, history-only match/weekly and mismatched source bindings do not qualify. An ACK after save may acknowledge presentation but cannot launder the pre-existing current-family financial restriction. Ordinary general opening-offer review remains economy.reviewOffers; do not widen offer-review to all office records.

Keep existing complete1...10 batch, flag-only world comparison and effect projection. Do not broaden existing035 decision semantics or existing keepOffersOpen continuation policy in this packet.

## Focused later native verification

Use native inputs/expectations, no PHP/golden oracle. Extend existing053 authority/store tests (or a bounded adjacent test file wired by its owner), with affected056 real final-season input:

- Codec both disjoint round trips; invalid/mixed/null/extra/foreign IDs; old descriptor fixtures unchanged.
- Real match → weekly → acknowledge: both no-queue Office and each actual contract/trialist/offer queue requiredChoices. Exact world/report/selection/compact/weekly bytes and account ledger/balance preserved; references/provenance correct. Reject premature, wrong-phase, duplicate fresh acknowledgement and bridge-family ordinary request.
- Real032 final already financed → acknowledge, both Office and actual queue pending. Nil weekly preserved; independent compact survives missing retained slot; exact financial/tick/seed equality; separate weekly still refused; existing038 admits only actual valid later progression.
- Actual keepOffersOpen succeeds through immediate owned normal weekly ACK, fails after save/manual/history laundering, final ACK, mismatched bindings and after review. General economy.reviewOffers still handles actual opening/new-season batch separately.
- Store prospective/stage/reopen/recovery rejects candidate mutation of world/finance/presentation/target phase/source or active bindings even if superficial family/detail labels look right; valid cold reopen retains exact phase/proofs.
- Same-intent retry, changed-intent conflict, original pending finish, authorization/stale revision failure and uncertainty retain existing contracts. No500-load rerun is needed solely for this non-debit operation; assert unchanged account ledger/balance around it.

This consultation ran no compiler/tests/engine/DB/PHP/account/profile/Keychain/adoption actions and edited no repository source. Later native/TS/browser verification and full seven-path frontend / selected-host046 packets remain independently owned.
