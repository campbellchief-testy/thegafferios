# The Gaffer Apple delivery

## Current user acceptance priority — Swift unit tests first

Backend ports are currently accepted provisionally through Architect-reviewed source and meaningful native Swift unit tests with independent QA. Fresh PHP oracle capture, replay and full comparative runs are deferred to a consolidated parity phase and do not block a bounded port, commit or next source owner. Preserve immutable source pins and the parity backlog; never describe unit-test acceptance as experimentally measured PHP equivalence. Track ported/unit-tested coverage separately from equivalence-confirmed coverage. Backend/API/SQLite work remains ahead of final frontend work; selected activation, live data and device/durability gates retain their separate reviewed scope. This explicit user decision supersedes conflicting parity-before-port/commit gates in historical text below. See [the current acceptance amendment](docs/contracts/local-engine-programme/backend-swift-unit-priority-amendment.md).

**DEC-014 and DEC-015 — current user authority:** all game logic runs locally in Swift on the device. PHP is a read-only parity oracle, never a gameplay/save/load dependency. All production game data and its database/persistent store stay on-device. External production calls are limited to Apple identity and App Store services; no custom PHP/account API or remote verification exception. See `docs/contracts/local-swift-game-engine.md`, `docs/contracts/native-architecture-governance.md` and `docs/delivery/local-first-playable-assignment.md`. Stop new gameplay API/private-port/wire expansion. Existing hybrid evidence is historical and does not prove the selected native engine.


Read `docs/README.md`, the current game and visual specifications, and `docs/delivery/coordination.md` before work. Use the assigned task IDs, criteria and contracts in `docs/delivery/` and `docs/contracts/`.

## Standing delivery workflow

The product owner has authorized continued implementation through the agreed delivery slices. The five roles are Architect, delivery manager, iOS/Swift developer, backend/domain parity developer and independent QA. The Architect is design authority for significant native interfaces, trust/external-service boundaries, local persistence/database, lifecycle, performance and UX. The manager, developers and QA refer those designs and material changes to the Architect; routine details within checked designs need no per-line approval. The delivery manager owns dependencies/integration and actual activation of the next ready packet. Five roles share the available concurrent slots sequentially; safe current work and independent evidence are preserved. Continue unrelated ready work when a particular environment or decision gate is blocked; do not request repeated blanket implementation approval.

Use isolated branches/workspaces with explicit file ownership. Confirm the exact repository and checkout before every edit or commit. Commit all intended code, tests, fixtures, configuration and required documentation at each completed slice, including QA correction slices. If an agent cannot write shared Git metadata, immediately give the coordinator the exact file scope, message, checks and limitations for a verified commit on its branch. Do not leave a delivered slice uncommitted for that reason. Distinguish local commits, remote pushes, deployed services and releases.

QA independently reviews criteria and verifies the integrated candidate. Record actual revision, source/fixture hashes, environment and observed results. A developer handoff, source copy, successful build or simulated response alone does not close a full gameplay, native runtime, device or purchase requirement. Preserve criterion-level open gates and defects. Product-owner decisions remain necessary for changed promised scope, significant costs and final submission/launch.

## Product and repository boundaries

- Preserve the current web game's green terminal interface and actual retro renderer; reuse the complete player client rather than reconstructing it from gallery examples.
- The captured current world has five sixteen-club divisions. Older twenty/twenty-four-club narratives are superseded; preserve existing career sizes and data when applying compatibility fixes.
- Swift is authoritative for results, careers, AI/CPU matchdays, finances, transfers/contracts/academy, fixtures/seasons, local saves/loads and the local wallet/entitlement effects. Translate the actual PHP domain rules and seeded draw order; do not wrap HTTP or replay canned outcomes as an engine. Current live tactics/substitutions do not reroll the already generated replay.
- `docs/reference/` is immutable development evidence. Never edit it to implement a change or conceal a mismatch. Record baseline refreshes explicitly.
- `/Users/lukecampbell/GitHub/thegafferweb` is a separate repository. Development parity changes require a named isolated packet and its own tests/commit; no production remote game/account dependency is authorized; do not edit the user's current web checkout as a shortcut. Follow its applicable AGENTS/rules for backend work.
- Never commit credentials, cookies, private saves, dependency directories, generated build output or machine-specific workspace state. Use controlled local identities and resettable local/parity fixtures for integration tests. Apple initial identity and explicit optional purchases are separate steps; neither creates a per-action gameplay network dependency. A local account receives its initial 500 credits once through a durable local ledger, never a remote per-load debit. Reinstall/cross-device recovery remains an explicit unverified policy gate; do not invent mandatory cloud sync.

## Validation and environment

Follow the current `app/README.md` and QA packet rather than assuming an old command or result still applies. The selected global developer tools can differ from the installed Xcode. Xcode Beta is currently under `/Users/lukecampbell/Downloads/Xcode-beta.app`; use an explicit `DEVELOPER_DIR` when applicable and verify the actual environment.

Native Mac project build/replay has been observed through Xcode UI. That is separate from iOS Simulator, physical-device, VoiceOver, performance and connected-career acceptance. A locked Mac or unavailable simulator blocks the affected UI check, not code and independent automated work. Do not weaken host security or misreport an unavailable test as passing.
