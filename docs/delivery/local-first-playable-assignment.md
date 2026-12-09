# LOCAL-SWIFT001 — first on-device playable

## Delivery promise and user-only PHP parity approval

The delivery promise is source-faithful offline Swift backend and typed local APIs validated through meaningful Swift unit tests, Architect review and independent native QA, with each completed slice committed. PHP equivalence remains pending until it is actually measured. The product owner chooses whether PHP parity testing occurs after backend-port completion or after frontend-port completion. Fresh PHP capture, replay and comparative runs start ONLY when the user explicitly approves them. Completion of either port does not automatically authorize or trigger parity testing, and deferred parity must not block progressing to the frontend. Preserve exact source pins, the deferred backlog and all historical measured evidence. This changes comparison scheduling, not offline Swift/SQLite authority, protected saves/credits, meaningful native functional/storage tests or separately scoped live adoption. Any older mandatory or “later consolidated” PHP-parity wording below is deferred evidence criteria, not an automatic start, current commit gate or frontend blocker.

## Current user acceptance priority — Swift unit tests first

Backend ports are currently accepted provisionally through Architect-reviewed source and meaningful native Swift unit tests with independent QA. Fresh PHP oracle capture, replay and full comparative runs are deferred to a consolidated parity phase and do not block a bounded port, commit or next source owner. Preserve immutable source pins and the parity backlog; never describe unit-test acceptance as experimentally measured PHP equivalence. Track ported/unit-tested coverage separately from equivalence-confirmed coverage. Backend/API/SQLite work remains ahead of final frontend work; selected activation, live data and device/durability gates retain their separate reviewed scope. This explicit user decision supersedes conflicting parity-before-port/commit gates in historical text below. See [the current acceptance amendment](../contracts/local-engine-programme/backend-swift-unit-priority-amendment.md).

Authority: [DEC-014](../contracts/local-swift-game-engine.md) and [DEC-015 Architect/Apple-only boundary](../contracts/native-architecture-governance.md). All production mechanics and database/persistent data stay on-device; external calls are Apple services only, never a custom account/game API. Baseline iOS `ffaf3fe`; read-only PHP oracle `3bb0dc5`. Existing remote gameplay work is halted and preserved, not promoted as the native engine.

## Historical harness sequencing — current programme supersedes

The implementation sequence below records the retained first-playable foundation and verification harness, rather than the active full-game assignment. The user now prioritises the [complete lower-level Swift domain/local API and SQLite programme](../contracts/local-engine-programme/full-local-api-and-sqlite-programme.md) before final frontend contracts and frontend expansion. Preserve completed evidence and the installed careers; in-flight012 QA may finish and pure013/014 work continues within frozen scopes. No new live migration, profile reset or final frontend capability follows from this historical assignment.

## Immediate implementation packet A — real RNG and local catalogue

The iOS/Swift owner ports `Domain/Football/SeededRandom.php` exactly and loads the unmodified `next-world-v1.json` catalogue locally. Proposed isolated namespace: `app/apple/LocalGameEngine/`. No gameplay SessionBroker/API methods, network library, cloud service or additional package is permitted.

Freeze the exact first scope before editing: `LocalGameEngine/{SeededRandom,LocalJSONValue,GameDataBundle,LocalWorldState}.swift`, the byte-identical local resource, `LocalGameEngineTests/CoreTests.swift`, a dedicated core runner and module README. LocalWorldState is a lossless value/schema envelope, not a WorldFactory or a canned production career. The PHP/domain owner supplies a tiny reproducible parity capture tool/fixture with source/data hashes. Named RNG streams must use SHA-256 of the exact PHP decimal-seed/colon/UTF-8 stream, take the first two digest bytes little-endian, and preserve the sixteen-bit LCG and every draw, including equal-bound `between` calls. Invalid ranges leave state unchanged. Do not substitute a different or secure random algorithm for gameplay.

Catalogue checks cover the pinned 1,287,434-byte resource SHA-256 `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`, format version 2, catalogue version `next-world-v1`, original ordered five playable divisions with sixteen clubs each, all source squads/metadata and corrupt/truncated resource rejection. Loading the catalogue is not yet a Swift WorldFactory.

Independent QA compares actual PHP-produced RNG fixtures to Swift and verifies source/data pins, boundary behavior and no networking. Commit the bounded packet after QA; do not call it a complete playable game.

## Following vertical packets

1. Port actual WorldFactory and its dependency closure into Swift, preserving source ordering, identities, generated contracts/skills, fixtures and seed behavior. Capture representative worlds from the PHP oracle; no manual mock world stands in for generation.
2. Port the actual `MatchEngine` and `SpatialMatchEngine` path plus selection/tactics, AI and report projection dependencies. Produce a fresh authoritative local result and frames; integrate the existing Retro view without a gameplay API call.
3. Port aftermath, contract/academy clocks and the actual weekly finance/economy effects required by that world. Implement required choices rather than skipping pending queues.
4. Add versioned local career storage and local 500-credit account/wallet/ledger with atomic save/load/command recovery. Verify one limited load consumes one local credit, free save/refresh does not, and failed/duplicate recovery cannot double-debit.
5. Run the complete first local playable offline, terminate/relaunch, restore identical local state and verify zero gameplay/save/load HTTP calls. Repeat on the selected simulator and supported-device matrix; unavailable hardware stays open.

The PHP→Swift inventory determines each following exact source/file/test scope. Full transfers, CPU competitions/tables, cups/seasons/jobs and remaining game systems retain explicit backlog gates; there is no general fixture-range shortcut. Initial Apple sign-in and optional purchases are separate from offline game execution. Independent QA reviews actual Swift execution, not only source similarity or PHP tests.

## Current ownership

Architect: significant native design checks, local database/persistence, trust boundary, lifecycle/performance/UX. Delivery manager: backlog, design referrals, dependencies and reviewed commits. PHP/domain developer: read-only service inventory and deterministic parity capture. iOS developer: local Swift engine implementation and local persistence. QA: independent parity, offline/process recovery and actual UI evidence. Old hybrid HTTP/proof owners stop transport expansion and can be reassigned to the local simulation port once a bounded module is ready.
