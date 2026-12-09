# DEC-014 — The game runs locally in Swift

## Delivery promise and user-only PHP parity approval

The delivery promise is source-faithful offline Swift backend and typed local APIs validated through meaningful Swift unit tests, Architect review and independent native QA, with each completed slice committed. PHP equivalence remains pending until it is actually measured. The product owner chooses whether PHP parity testing occurs after backend-port completion or after frontend-port completion. Fresh PHP capture, replay and comparative runs start ONLY when the user explicitly approves them. Completion of either port does not automatically authorize or trigger parity testing, and deferred parity must not block progressing to the frontend. Preserve exact source pins, the deferred backlog and all historical measured evidence. This changes comparison scheduling, not offline Swift/SQLite authority, protected saves/credits, meaningful native functional/storage tests or separately scoped live adoption. Any older mandatory or “later consolidated” PHP-parity wording below is deferred evidence criteria, not an automatic start, current commit gate or frontend blocker.

## Current user acceptance priority — Swift unit tests first

Backend ports are currently accepted provisionally through Architect-reviewed source and meaningful native Swift unit tests with independent QA. Fresh PHP oracle capture, replay and full comparative runs are deferred to a consolidated parity phase and do not block a bounded port, commit or next source owner. Preserve immutable source pins and the parity backlog; never describe unit-test acceptance as experimentally measured PHP equivalence. Track ported/unit-tested coverage separately from equivalence-confirmed coverage. Backend/API/SQLite work remains ahead of final frontend work; selected activation, live data and device/durability gates retain their separate reviewed scope. This explicit user decision supersedes conflicting parity-before-port/commit gates in historical text below. See [the current acceptance amendment](local-engine-programme/backend-swift-unit-priority-amendment.md).

Status: explicit product-owner architecture correction, 8 December 2026. This decision supersedes the earlier Laravel-authoritative packaging choice and every conflicting authored plan or agent instruction. The immutable reference snapshot and existing prototype observations remain historical evidence.

## Current engine, API and SQLite delivery priority

Current delivery priority: complete all lower-level gameplay rules and typed native in-process Swift APIs, including on-device SQLite persistence, before final frontend contracts and frontend expansion. The competition roadmap is one part of this full programme. Preserve the installed harness and its committed bounded QA; remaining native-screen journeys are deferred behind the backend programme. Continue reviewed lower-level PHP-to-Swift and SQLite work first. SQLite is the selected design direction, not an already implemented native store or permission to rewrite/reset/import a live profile. Current file/CAS and Keychain guarantees remain authoritative until independently verified native SQLite semantics, copied migration, durability/protection and explicit later adoption gates pass. No custom account/gameplay/sync server or HTTP local API is permitted. Root owns actual UI/lifecycle. See [Full engine/API and SQLite programme](local-engine-programme/full-local-api-and-sqlite-programme.md).

## Required runtime boundary

DEC-015 adds [Architect design authority and the Apple-only external boundary](native-architecture-governance.md). All production game data and its database/persistent store reside on-device.

All football and career rules execute on the device in Swift: world generation, legal selection and assistant/AI decisions, match simulation and reports, CPU results and tables, fixtures/calendar/cups/seasons, finances, transfers/contracts/academy, board/jobs/development, saves, loads and the local credit balance. PHP is a read-only parity oracle and source specification. It is not a production gameplay dependency.

An already established local account must be able to create and play careers, settle weeks, make supported decisions, save, load and restart with networking disabled. There is no gameplay POST/GET, remote save/head, per-load API debit or mandatory cloud synchronization. Apple sign-in is a separate initial account/identity step using Apple services directly; no custom account API or remote application-server verification is allowed. Optional store purchase/restore may use Apple services at that explicit step; previously verified local entitlements do not require a per-action network check. Cloud sync is not selected or authorized; future scope cannot imply a non-Apple external service exception.

Swift owns domain state and transactions. The existing green UI and actual Retro renderer may be reused as an interim view layer over local Swift projections/reports. JavaScript presentation never supplies goals, cash, standings, credits or accepted save state. A new bridge must call local Swift services directly; forwarding to existing SessionBroker/gameplay HTTP is not a Swift engine implementation.

## Parity and retained rules

Translate the actual PHP domain rules, including deterministic random draw order and integer minor-unit finance. Preserve the five sixteen-club playable divisions, source identities, squads, five-player bench, match/tactical semantics, report schema, Retro feel and complete existing game scope. Do not replace simulation with canned fixture playback, a fixed score or a simplified independent game.

PHP-created controlled fixtures provide expected initial state, RNG streams, action/score/report identity, ledger changes, CPU/table/board consequences and saved-state transitions. Tests must exercise new Swift code and independently compare the relevant outcomes. Record source revision/hash, data/engine/schema version and seed. Deliberate parity exclusions or numeric tolerances need an explicit rationale and independent review; test counts alone do not prove game coverage.

## Local persistence and credits

A local account begins with 500 load-game credits once in an atomic local account/wallet/grant transaction; returning use must not reset the balance. Ordinary limited loads consume one credit locally, while manual saves, autosaves and saved-state refresh remain free. Local unlimited entitlement behavior remains consistent with the existing rules. A load interrupted around persistence must reconcile the original local transaction without a second debit.

Use versioned local saves, explicit command boundaries and recoverable atomic persistence. Commit game state, wallet/ledger effects and the operation outcome coherently; prevent duplicate settlement and retain a previous good save on failure. Private account/career namespaces and Keychain identity boundaries remain required. Reinstall/data deletion and cross-device balance recovery are open acceptance/design gates: do not promise a global once-only balance without an approved recovery protocol, and do not introduce mandatory cloud sync to conceal that gap.

## First local playable acceptance

The first vertical slice is a real local world → legal XI/bench → Swift-simulated friendly and actual Retro report → real local weekly effects → local save/load and process restart. Networking is disabled for the entire gameplay/save/load sequence. A request spy or fail-closed transport proves zero gameplay HTTP invocations, and a fresh process loads the exact local saved state with the expected local wallet/ledger.

A successful RNG port, catalogue loader, boot screen, renderer replay or API wrapper alone does not close this slice. If weekly settlement produces required choices not yet ported, preserve and visibly report those queues; never fabricate resolution or claim the full loop complete. The next packet must implement the real rules before further affected progression.

## Delivery and evidence disposition

Use five roles: Architect, delivery manager, iOS/Swift developer, PHP/domain parity developer and independent QA. Significant native interface/storage/trust/lifecycle designs are checked by the Architect before dependent implementation or promotion; independent QA still verifies execution. Preserve safely completed in-flight slices and historical evidence. Freeze small file scopes, run meaningful Swift unit/offline tests now; preserve PHP comparison for the separately approved phase, independently review and locally commit each completed implementation/fix/verification slice. No push, deployment or release is implied.

The previous hybrid four-friendly/inbox/restart checks prove that prototype's UI/transport behavior. They do not establish the selected on-device engine. The old criterion scorecard is historical; its percentages are not local-native app completion. The revised backlog keeps stable task/criterion IDs, explicitly records architecture amendments and requires local evidence reassessment.
