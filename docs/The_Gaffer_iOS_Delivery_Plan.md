# The Gaffer — local Swift delivery and parity acceptance

[DEC-014](contracts/local-swift-game-engine.md) is the explicit user architecture: every game rule, simulation/AI, career/economy, local save/load and credit effect runs on-device in Swift. PHP is a development parity oracle only. [DEC-015](contracts/native-architecture-governance.md) adds Architect design authority and requires the complete production database/persistent data on-device, with external calls only to Apple identity/App Store services and no custom account API. Initial Apple identity and explicit optional purchases are separate steps, never per-action game dependencies. The complete original game, five sixteen-club playable divisions and Retro feel remain required.

## Delivery sequence

| Phase | Concrete result | Independent promotion gate |
|---|---|---|
| A — Deterministic local foundation | Exact RNG/named streams, lossless data values, pinned local catalogue and local world envelope | Actual PHP capture matches Swift; resource/schema/corruption/boundary checks; no network |
| B — Real local world | Swift equivalent of WorldFactory and actual initialization dependencies | Representative seed/club worlds match oracle identities/contracts/skills/fixtures/budgets; no canned career |
| C — Actual match engine | Compatibility MatchEngine, spatial engine, selection/tactics/AI and report projection | Real Swift score/seed/actions/frames and aftermath match justified parity fixtures; no API or fixed replay |
| D — First local playable | Local world → XI/bench → Swift match/Retro → weekly/required choices → local save/load/restart | Networking disabled, zero gameplay/save/load transport calls, actual UI and transaction/restart invariants |
| E — Complete football/career | CPU matchdays/tables/board, recruitment/finance/academy, cups/jobs/development/seasons | Existing full-game boundary and long-career criteria pass on actual Swift code |
| F — Apple experience and release | Identity/purchases/help/accessibility/performance/privacy and supported targets | Actual provider/store/device gates, independent QA recommendation and explicit owner launch authority |

The [61-task/183-criterion backlog](delivery/backlog.md) retains stable IDs and explicit architecture amendments. [Current assignments](delivery/assignments.md) and [LOCAL-JOURNEY-001](delivery/first-journey-and-qa.md) define bounded work. Do not turn a catalogue/RNG unit pass, successful renderer replay, PHP suite or historical hybrid journey into acceptance of the local engine.

## Required game parity

Preserve the current complete world, deterministic rules and all player flows: selection/five-player bench/assistant/tactics, match controls/frames/kits/goals/penalties/injuries/substitutions, CPU results/tables/competitions/calendar, contracts/transfers/finance/academy/jobs/board/development/stadium/history/season rollover. Source references are fixed by the inventory and versioned oracle captures. Report views consume the one Swift-generated result; presentation never rerolls it. Port actual integer, RNG and rounding behavior, with independently reviewed numeric tolerances only where justified.

## Local persistence and wallet

The local account starts with 500 credits once, limited ordinary load consumes one locally, and autosave/manual save/refresh/training remain free. Local commands commit world, wallet/ledger and version/outcome coherently and recover after interruption without duplicate settlement/debit. Corrupt/newest saves retain a previous good state or explicit supported recovery. Account namespace and Keychain identity boundaries remain private. Reinstall/cross-device balance recovery is an open design/acceptance gate, not a reason to invent mandatory cloud sync.

## Verification and closure

For each bounded slice obtain a focused Architect check for significant interface/storage/trust/lifecycle designs, then freeze exact source/resource/schema/seed inputs, implement and run meaningful parity/boundary checks, independently verify the integrated candidate, and commit all source/tests/resources/docs. Run actual offline UI and process restart, with unchanged accepted state/ledger and no gameplay HTTP invocation. Physical-device, accessibility, performance, StoreKit, live Apple, long-career and release gates remain separate; no missing run is marked passed. No push/deploy/submission is implied by local development authorization.

Historical plans and prototype observations remain in the [verbatim archive](delivery/history/hybrid-v1/README.md) and QA records; they do not establish local-native completion. Never modify the 199 immutable source references to hide a parity mismatch. A later source refresh requires a new explicit version/hash manifest.
