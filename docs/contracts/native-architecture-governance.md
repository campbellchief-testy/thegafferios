# DEC-015 — Architect authority and the on-device boundary

## Current user acceptance priority — Swift unit tests first

Backend ports are currently accepted provisionally through Architect-reviewed source and meaningful native Swift unit tests with independent QA. Fresh PHP oracle capture, replay and full comparative runs are deferred to a consolidated parity phase and do not block a bounded port, commit or next source owner. Preserve immutable source pins and the parity backlog; never describe unit-test acceptance as experimentally measured PHP equivalence. Track ported/unit-tested coverage separately from equivalence-confirmed coverage. Backend/API/SQLite work remains ahead of final frontend work; selected activation, live data and device/durability gates retain their separate reviewed scope. This explicit user decision supersedes conflicting parity-before-port/commit gates in historical text below. See [the current acceptance amendment](local-engine-programme/backend-swift-unit-priority-amendment.md).

Status: explicit product-owner direction, 8 December 2026. Extends DEC-014 and supersedes conflicting current role, custom-account-service and external-runtime wording. This is a design/workflow decision, not implementation or release acceptance.

## Runtime and data authority

All production game mechanics and game data, including the database/persistent store, run and reside on the phone in Swift. Shared Apple targets preserve that same local authority. World generation, simulation, AI, finances, contracts, academy, offers, fixtures, seasons, local accounts, credits, saves and loads cannot depend on a custom backend, PHP endpoint, remote account database or remote verification service.

External production calls are limited to Apple services for the explicitly supported Sign in with Apple and App Store/StoreKit operations. Initial identity establishment is separate from gameplay. An established local identity must play, save, load and restart with networking disabled. There is no custom account API exception. Do not route Apple identity or purchase validation through a custom application server. Apple revocation, account switching, purchase/restore and offline entitlement policies require concrete native design and tests; this decision does not claim those gates passed.

PHP, Composer and the immutable web source are development-only rule references and parity tools. They must not ship as a game runtime or be called by the installed app. An interim reused UI/Retro renderer consumes authoritative Swift state and reports; JavaScript cannot supply game outcomes or durable money/state. Optional cloud synchronization is not selected or authorized. No non-Apple service is implicitly approved by mentioning future recovery or sync.

## Five roles and design checks

The Architect is the team's design authority. The delivery manager, developers and independent QA refer significant bounded designs to this role. The Architect checks iOS suitability, the offline/external-service boundary, local database and persistence, account/Keychain trust, lifecycle and crash recovery, performance/memory, module and bridge interfaces, and usable player flows. The product owner retains promised scope, significant cost and release authority. Independent QA retains verification authority; Architect approval cannot turn an unexecuted check into a pass.

The delivery manager submits an exact source baseline and small design proposal before a new significant interface, storage/schema, lifecycle, external-service or platform approach is implemented. The Architect records a concise verdict, rationale, required changes and remaining evidence. Developers implement within that checked boundary. A material design change returns for a focused check; routine rule translations, implementation details and bug fixes within the approved design do not require per-line approval. QA checks conformance and may raise a new design concern with the Architect rather than weakening acceptance.

Preserve completed code, source fixtures, commits and historical evidence. Existing in-flight bounded parity work may finish safely. Record an Architect review of existing significant designs before dependent production integration or acceptance; do not relabel earlier developer/QA evidence as Architect approval. Source reads and unrelated ready work continue while a particular review or runtime gate is pending.

Five accountable roles do not require five simultaneous agents. Respect the available four execution slots, reuse roles sequentially and reserve the next free slot for a needed Architect check. Heavy PHP/Swift/build tests and watched playback remain explicitly serialized. Actual role activation must be verified; a queued message to an idle role is not activation.

## Acceptance boundary

The first complete local playable remains generated world → legal XI → real Swift match/Retro report → weekly effects and explicit required choices → atomic local save/load/credits → normal process restart, with game/save/load traffic disabled. Local credit grant and debit behavior remains DEC-014. The user now selects on-device SQLite as the desired persistence direction. The Architect owns its bounded native design; the current tested file/CAS store remains in place until preservation-safe SQLite implementation, equivalent transaction/claim/recovery proof and copied migration/device gates pass. This is not authorization for a blind rewrite, live-profile migration/reset, new framework, source-hash restamping or extra grant/debit. The [full lower-level programme](local-engine-programme/full-local-api-and-sqlite-programme.md) precedes final frontend contracts/work.

Keep device/real Keychain, Apple identity, StoreKit, accessibility/performance, long careers and release gates explicit. Commit each independently reviewed implementation, correction and QA slice. No push, deployment or release is authorized here.
