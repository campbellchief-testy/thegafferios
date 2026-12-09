# Next managed-competitive prerequisite: complete AI manager assessment

Status: APPROVED source implementation under the user’s new Swift-unit-test delivery policy, with a fresh exact DM ownership/protection freeze. CPU020 acceptance and fresh PHP parity do not block AI021. Original seven NEW unselected paths remain reserved; current delivery authors only four (production, unit tests, README, native runner). The PHP capture, corpus and frame helper are deferred and may remain absent. No selected refactor, target/source-list change, controller, frontend, profile or SQLite/importer work.

## Smallest complete public leaf

Port immutable LivingCareerEngine.assessAiManagerAfterMatchday (299–370), not an isolated confidence formula. Proposed public value API:

`LocalAIManagerAssessment.assess(world: LocalWorldState, catalogue: LocalCountryCatalogue, date: String, preferredClubKey: Int? = nil) throws -> LocalWorldState`.

One new production file may contain that facade and uniquely named internal/private extension helpers on LocalLivingCareer. Construct a local value, run its real ensure(), then the missing assessment closure, then snapshot(). Reuse existing module-internal helpers without changing their visibility or existing files. No separate public vacancy/approach commands are introduced. A throw publishes no partial caller value; PHP by-reference partial-failure effects are separately labelled adapter behavior.

The actual public closure is ensure → progressVacancies → collect/date-filter losing clubs → manager assessments/dismissals → maybeCreateApproach. Both early empty branches still run maybeCreateApproach. It is deliberately non-idempotent: repeated calls age vacancies and assess managers again. Do not invent date/tick deduplication.

## Existing coverage and actual gaps

LocalLivingCareer.swift already implements ensure (40–82), expectedRank (34–38), pool construction (154–159), appointment (160–173), recovery vacancy (179–190), playable/worth-considering checks (126–131), clock normalization and trialist/expiry methods. LocalManagerProfiles supplies real generated identities and named RNG. LocalSeasonNarrative implements only the ensure-reached narrative closure; LocalLivingYouth handles intake/name generation. LocalLivingViews contains a real pressure projection; it is not wholly missing and is not an assessment substitute.

Missing methods reached by this leaf: progressVacancies (2425–2464), recentLeaguePoints (946–967), dismissAiManager (2386–2423), recordManagerNews (2466–2476), maybeCreateApproach (1963–2025), and small hiring-reputation/requirement/recent-employment/ordinal helpers. Reuse ensureRecoveryVacancy, appointAI, expectedRank, playable and worthConsidering. Do not duplicate manager-profile generation or the normalization/narrative/projection implementations. A local ordinal formatter is acceptable because the existing same-named narrative helper is private to its file. No hidden human board implementation is required by this public call.

## Source semantics to preserve

1. Ensure is first and may normalize the entire world, initialize missing living state, generate youth, synchronize honours/narrative, repair approaches or restore AI coverage. Never treat no losing clubs as a whole-world no-op. Preserve all source arrays and side effects, including normalization on negative branches.
2. Progress pre-existing vacancies in array order before assessment. Only open vacancies age; an unemployed human's designated recovery vacancy is protected. Age reaching 3 appoints from the real pool, replaces the exact AI index, records appointment news/history, then filled vacancies are filtered. New dismissals appended later in this call do not age immediately.
3. Losing clubs come from every played unequal-score fixture at the exact supplied date, not just league rows. Exclude world.human_club_key, remove duplicates; map employed managers to the first strict matching club-name array position. A later duplicate employed-manager entry overwrites the earlier map entry. Sort candidate club indexes numerically, then move an eligible preferred key to the front. Do not reorder manager rows or use club_key fields in place of the source array-position lookup.
4. Recent points use the final five eligible fixtures in original fixture-array order, not date order. Competition must strictly equal that club's division. Expected rank uses source strength/key tie order. Apply exact form bands, ceil-scaled negative confidence, poor-run decay, clamps, patience/grace/dismissal thresholds and integer division. Finite/overflow rejection on native extremes is an explicit adapter policy, not PHP arithmetic parity.
5. Dismissal updates status, conditionally adds an unemployed copy by strict manager_id comparison, appends vacancy, retains last20 vacancies/news and last200 history with exact messages. Appointment uses real generated pool and stable source tie ordering; maintain pool removal/replenishment effects. No new random draw in the confidence formula; randomness arises only through actual ensure/pool/intake dependencies with existing named streams.
6. Approach evaluation occurs after all assessments, including both early exits. Preserve pending/season-decline/reputation/played/tick cooldown/recent-employment/playability gates; exact unemployed recovery behavior; vacancy-name restrictions; strength-descending/name-ascending candidate ordering; SHA-derived ID using preappend approach count; last10 approach retention and exact last_approach_tick assignment. Do not silently omit approach generation to keep this leaf small.

## Caller and non-reached boundaries

PlayMatchService:199–216 invokes assessment after record, CPU completion, domestic and European advancement; preferred club is the human's defeated opponent, only when the human won. That caller then separately restores its active fixture and invokes human assessAfterMatch. LivingCareerService:84–96 invokes it after unemployed CPU week, calendar/contract clock and expiry. This leaf does none of those caller phases or human-board review, neither simulation nor fixture mutation. Preserve existing active_fixture_index unless genuine ensure changes it; no invented clock advance, ability development, economy settlement, ACK, choices or save side effects.

Human assessAfterMatch (374–455) is a distinct next closure: narrative.recordMatch, reviewManagerPerformance, human dismissal/replacement, finance restoration, HumanSquad and recovery/jobs dependencies. It must be ported completely before a managed competitive path that reaches it is activated. This AI slice alone does not complete the managed match service. No fake no-op board phase is permitted.

## Current acceptance: source inspection and meaningful native tests

The user explicitly changes delivery priority: implement backend APIs in Swift using Architect-reviewed source and meaningful native Swift unit tests for current acceptance/provisional equivalence. Experimental PHP equivalence is deferred. Do not generate a new PHP capture, large corpus or shared framing helper merely to begin or complete this slice. Do not label unit-test success as measured PHP parity. Existing completed PHP evidence remains attributed to its original slices.

Current bounded deliverable is the production API, AIManagerAssessmentTests.swift, README and native runner. Original capture/oracle/frame-helper paths remain reserved/deferred, not compulsory empty placeholders. Fresh DM freeze protects existing files/resources and pins actual TOTAL Swift compilation inputs; no rule visibility widening, source-pin rewriting or profile adoption. Native execution is scheduled through DM/QA; source work can begin immediately and does not wait for near-complete CPU020 runtime. This leaf calls existing Living helpers, not CPU020.

Unit tests must exercise the actual public API with real LocalLivingCareer.ensure and real manager pool/appointment/narrative/intake helpers. Use small deterministic known native factory/context inputs and explicit source-derived input variations; no no-op business substitutes. Assertions target meaningful observable outcomes and unchanged fields, not a second copy of every formula. Include normal, edge, no-op and typed-failure paths with nonvacuity checks and original caller immutability on throw:

- No dated losses, draws, unplayed rows and human-only losses still demonstrate ensure and approach behavior; separately test a normalized genuine no-change boundary where the complete result is actually unchanged.
- Exact date and all-competition loss filtering; duplicate losing clubs/managers; numeric club-index ordering and preferred-first behavior; original-array last-five form; parameter-independent world-human exclusion.
- Confidence/form/poor-run/grace/dismissal boundary outcomes; repeated-call non-idempotence; multiple dismissals; manager-id copy suppression; last20 news/vacancies and last200 history retention.
- Vacancy age2→3 replacement and real pool consumption/replenishment, filled filtering, protected unemployed recovery vacancy, deterministic appointment tie-breaking/generated identity.
- Pending/declined-season/reputation/played/tick-cooldown/recent-club/nonplayable/same-season approach exclusions; positive employed/unemployed approach, vacancy restrictions, stable strength/name choice, generated ID and last10 retention.
- Missing/legacy Living input reaches real normalization; existing pressure/projection helpers remain intact; no invented calendar advance, fixture mutation, human board review, match simulation, financial settlement or development phase.
- Reject malformed/unsupported native input and checked arithmetic extremes with precise typed failures rather than traps. Validate before invoking existing helpers that assume a well-formed world. Tests distinguish deliberate native-adapter rejection from PHP coercion; no broad claim over unsupported shapes.

Source conformance review and independent QA inspection/execution of the unit suite are current acceptance. Freeze actual tested bytes and retain first failures honestly. Full backend coverage, SQLite integration/durability and later app activation keep their own design/QA requirements; this policy does not permit incomplete reached phases, mocks or assertions of device proof. No added user/Root approval gate is needed for routine work inside this approved scope.

## Deferred experimental PHP parity checklist

Retain the16 semantic PHP/13 native-resource pins in the companion plan, original public-call and helper boundaries, and all source-order/RNG caveats above. Later consolidated parity compares actual complete public-method pre/post worlds for at least human0/nonzero contexts; raw and actual persisted inputs where ordering matters; normal/negative/legacy normalization/vacancy/appointment/dismissal/approach/repeat branches; exact args, declared patches, error/partial-world attribution, numeric types/float metadata, provenance and deterministic replay. Private formula outputs are not a replacement for the public method. Unit-created expected examples are not retrospectively relabelled actual PHP captures.

If later capture tooling/corpus is authored, the reserved paths require actual included-source/resource/compile provenance and complete-case framing/size budgets then; these are deferred parity requirements, not present implementation gates. No capture, corpus, helper or parity runtime is required now. Any later mismatch becomes a tracked correction against pinned source, not a reason to claim the current unit evidence was experimental equivalence.

## Discovery caveats before owner freeze/runtime

Companion pins identify reviewed semantic sources, reuse and resources; they are not a claim that a future parity producer include closure has already been measured. Freeze the actual native compile baseline/protected destinations with DM now; do not wait for CPU020. If reuse exposes a real source mismatch, report a bounded amendment; do not silently edit selected code or fork all LivingCareer.ensure. Explicit first-class array order may be required for malformed/noncanonical key inputs; restrict native adapter shape honestly rather than claiming dictionary iteration equals PHP insertion order. No all-Living or all-managed-service acceptance is claimed.
