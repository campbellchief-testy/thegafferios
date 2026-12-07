# Milestones and first delivery sequence

**Current product override DEC-013:** native Sign in with Apple only; verified new app accounts are active automatically and receive500 load-game credits once from an atomic server ledger grant. No manual approval or app password flow; existing blocked/deleted identities and balances are preserved. See [Apple sign-in contract and dispatch](apple-sign-in-contract.md). Historical password/approval evidence is reusable infrastructure, not final Apple sign-in acceptance.


**Revision:** 1.0, 7 December 2026. Milestones are now in continuous delivery; none has full milestone acceptance. No dates or staffing estimates are invented; the support/environment inventory and shell spike establish realistic effort. Dependencies in [backlog.json](backlog.json) are authoritative.

| Milestone | Player/delivery outcome | Tasks | Existing slices/phases | Completion gate |
|---|---|---|---|---|
| M0 — Make the first work executable | Shared requirement/criteria baseline, isolated source, environments/contracts/fixtures defined | TASK-001–005 | P0 / N0; N1.3 preparation | QA reviews criteria; exact integration baseline/ownership exists; device/staging/signing gaps are named; agreed contracts and resettable fixtures allow M1 without invented assumptions |
| M1 — Prove the Apple presentation approach | Green interface and actual retro match run in candidate shell with evidence | TASK-006–009 | P1–P2 / N1–N2 | Device spike covers actual sprites/goals/penalties/sound/accessibility/lifecycle; clean build and comparison choose shell only when gates pass |
| M2 — Connect a real career | Private account/library, safe commands, Office, squad/selection and authoritative reports work | TASK-010–021 | Core P3–P4 / N3–N5; report contracts N6 | Approved player reaches a valid confirmed team/report through real API, with correct credits/ownership/stale-write recovery and no separate client simulation |
| M3 — Complete the first real journey | Watch retro match, settle accounts, explicitly resolve required decisions and resume saved Office | TASK-022–031 | Core P7 + minimal P5/P6 vertical behavior / N6 | Independent JOURNEY-001 and variants pass on agreed targets, with genuine weekly ledger and renewal/academy actions; no placeholders. See first-journey-and-qa.md |
| M4 — Complete the football world | Reserves, league/calendar, domestic cups/playoffs/Europe are usable | TASK-032–035 | Remaining P3/P4/P7 and competition P9 / N4–N6 | Boundary fixtures and competition flows reconcile tables, draw/leg/group results and idempotent honours |
| M5 — Complete squad recruitment | Scout/shortlist/bid/negotiate/sell/renew/release with exact eligibility and reservations | TASK-036–041 | P5 / N5 | Capacity/age/fee/cooldown/contract boundaries, atomic money/squad effects and persistent offers pass |
| M6 — Complete club finances and board evidence | Full money views, allocation choices, overdraft/embargo/chairman/board consequences | TASK-042–045 | P5–P6 / N5 | Money/review fixtures agree across Office, market, contracts, ledger and saved career; youth remains protected |
| M7 — Complete a living season and career | Jobs/recovery, youth/plans, ageing/retirement, stadium, settlement/history/next season | TASK-046–052 | P6 + season P9 / N5–N6 | Full season/new-club continuation and saved summer training are coherent, with correct system clocks and no repeated settlement |
| M8 — Complete Apple account commerce and help | Verified load/entitlement/chairman experience and accurate searchable Apple manual | TASK-053–056 | P8 / N7 | Product/policy decisions recorded, actual store test cases and account association/restore/refund paths pass, manual matches shipping behavior |
| M9 — Verify and prepare release | Entire game passes supported-target/regression/security/long-career gates, followed by owner-authorized launch | TASK-057–061 | P9 / N8–N9 | QA recommendation names exact build/evidence/limitations. TASK-061 remains blocked until product owner authorizes submission/launch |

## Current checkpoint, 7 December 2026

**Pinned iOS status:** `66759563accec425d8d3e924bdfd18eadb26e171`. Completed slices and independent QA are committed; no full milestone is accepted. Results below describe bounded evidence, not a completion percentage.

| Milestone | Verified bounded progress | Remaining gate |
|---|---|---|
| M0 | Planning/source baseline, isolated branches,35-route inventory,14 replay reports, actual session/career/friendly/recovery fixtures and load-specific public receipt are committed/reviewed | Full support/signing/staging budget and complete API/game coverage remain open; no repeated blanket development approval |
| M1 | Actual renderer/styles/manual/full PlayerGame reused; Mac build/manual/replay and older Preview0.1.0 simulator26.5 subset observed; restricted bridge/source checks and client regression builds pass | Current integrated target runtime, exact manual focus issue, full visual/audio/accessibility/lifecycle/performance/device matrix and candidate shell gates |
| M2 | Reusable test session/bridge, durable journal, load orchestration/private port and actual native load wire proof committed. Wire:seven processes,68 assertions,46 relay calls,three planned SIGKILL boundaries; attributable load receipt99 HTTP checks. CORE010 pure match identity helper independently59cases/273assertions | DEC013 native Apple-only verified autoactivation/500once grant; actual current-target Apple provider/Keychain/WK/frame/navigation/identity/library integration and deliberate load/noncharging-resume UI; match writer/receipt and safe commands. Mock store/live local HTTP are not actual Keychain/productionTLS |
| M3 | Authoritative first friendly/report and viewer fixtures, full source reuse and operation-specific response-loss proof exist | Actual saved-career selection → attributable match → watch replay → genuine weekly ledger → explicit renewal/academy decision → saved Office, independently verified as JOURNEY-001 |
| M4 | Captured five16-club divisions reconciled; isolated BUG002 movement fix verified | Actual competition/season/native flows and integration/deployment policy; no repair of historical malformed saves inferred |
| M5–M8 | Actual full-client source provides the reusable implementation baseline | Market/finance/living career/Apple commerce/help behavior and independent criterion-level validation remain unaccepted |
| M9 | Independent scoped checks/evidence continue; code and QA slices are committed | Full regression/long careers/security/privacy/beta/device gates and QA recommendation; owner launch authorization separate |

### Next path to the first playable journey

1. Complete the DEBUG-only standard-inspector prerequisite; measure actual manual input, computed font and focus/keyboard viewport bounds. Correct only a confirmed cause and repeat exact native flow plus small browser regression. Preserve deliberate user zoom.
2. Implement APPLE-AUTH-014: verified native Apple identity, automatic activation/500once server-ledger wallet, then connect owned library and free saved-career reads through the current native target. Prove actual Keychain/session lifecycle, trusted WK boundary and account/epoch stale-response behavior; keep legacy automatic load POST and other commands blocked.
3. Expose one deliberate ordinary-load/noncharging-resume path through the proven journal/port/receipt flow, with current wallet separately refreshed, no automatic resend and no second debit on hash hydration/process restoration. Freeze this as its own exact packet before command enablement.
4. Complete the match-attribution writer/receipt contract and bounded implementation; CORE010 only defines canonical identity. Then integrate real selection and authoritative match/report, preserving current replay-only live controls.
5. Deliver JOURNEY-001 including watched retro highlights, genuine weekly account settlement, actual required renewal/academy action and saved Office continuation. Independent QA closes only the exact agreed target/variant evidence.

The [dispatch queue](dispatch-queue.json) and [status register](registers.md) carry commit/evidence identities. Simulator recovery and an older Preview binary subset do not prove current integrated app security or the first playable journey. Root serializes heavy checks and one device on the8GB host while independent ready work continues.

## Dependency and parallel-work rules

The milestone order is the review/reporting order; do not impose unrelated waiting when a task's own dependencies and criteria are ready. For example, commerce product/policy decisions (TASK-053) can begin after M2 prerequisites while gameplay continues. UI and backend implementation can run in parallel only after their interface/fixture contract and isolated ownership exist.

The baseline, isolation and planning review now exist and the user has authorized continuous delivery. Activate each next ready bounded slice without repeat blanket approval, commit it and its independent corrections/evidence, and preserve its exact completion gates. Physical-device/signing gaps remain owned resource actions; simulator evidence cannot silently substitute for them.

M3 deliberately pulls the genuine minimal weekly-account and combined expired-contract/academy decision paths forward into TASK-030. TASK-041 later extends the full contract lifecycle, TASK-042 the complete finance screens and TASK-047 appointment/recovery/queue coverage. This is sequencing, not omission: M3 must complete an actual decision and saved ledger update, not navigate to unfinished later functionality.

For every milestone, developers hand over exact revision/configuration/fixtures and relevant test results. QA tests the integrated candidate independently. The delivery manager accepts only linked passing evidence and updates the status. New fixes require affected retest. Product-owner authority is required for changed promised scope/material cost and final launch, not for routine implementation choices already within an authorized slice.

## Account milestone amendment DEC-013

M2 requires actual native Apple sign-in and server-verified newly registered autoactive account with500once/no purchase needed; password broker and READ012 synthetic users are reusable test infrastructure only. TASK010/011/014 revised criteria supersede older approval/password acceptance. First ordinarylimitedload499 and freeRefreshSavedCareer unchanged must be evidenced. M8 keeps paid products separate and adapts the manual; M9 includes provider revocation/deletion/privacy and real signed-device gates. No full milestone is closed by this amendment.
