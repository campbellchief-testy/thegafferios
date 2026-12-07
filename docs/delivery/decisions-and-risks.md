# Decisions, assumptions and initial risks

**Revision:** 1.0, 7 December 2026. This register separates settled baseline from future evidence-dependent choices. None of the open choices prevents production of this backlog. No question is being treated as a reason to abandon independent planning work.

## Recorded baseline decisions

| ID | Decision / evidence | Owner / status |
|---|---|---|
| DEC-001 | Full iPhone/iPad/Mac player client, current web gameplay and green Retro sprite parity, authoritative Laravel/reuse-first architecture; current game/visual overrides take precedence over historical documents | Product-owner scope recorded in supplied/current spec; retain |
| DEC-010 | Canonical captured source is manifest HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`, clean status and empty local patch. Earlier prose used pre-capture `2584fe4…` plus dirty changes; root verified 199 hashes and is correcting stale labels. This is a provenance-label correction, not a new source refresh | Delivery manager/root; evidence recorded during planning; retain immutable snapshot |
| DEC-011 | First journey includes real weekly settlement and combined renewal/academy actions in TASK-030; later tasks extend full features. No placeholders or future-task dependency cycle | Delivery manager sequencing choice within scope; reflected in tasks/milestones/QA plan |

## Open decisions with owners and closure gates

| ID | Question / current assumption | Owner / due gate | Evidence needed; affected tasks |
|---|---|---|---|
| DEC-002 | Shell choice: reuse-first candidate versus fallback; no chosen production shell yet | Delivery manager; M1 exit, product owner for rewrite/material cost | Matched real-device renderer/auth/lifecycle/accessibility/plugin/build evidence; TASK-008/009 |
| DEC-003 | Minimum supported OS/devices, actual device/signing/staging access and measured startup/memory/payload/API budgets | Delivery manager with QA/iOS; before corresponding spike/quality closure | Inventory and measured protocol including open hardware gaps; TASK-003 |
| DEC-004 | Native session/refresh/deep-link and command outcome/idempotency gaps against actual API | Backend+iOS; before dependent integration | Captured route/schema inventory and explicit proposed live changes/compatibility; TASK-004/010–013 |
| DEC-005 | Store territories, product IDs/types/prices/terms, account association, refund/revoke/restore semantics | Product owner with backend/iOS; before M8 implementation/enabling commerce | Current official policy/product configuration reviewed at that stage, test environment and verified ledger contract; TASK-053–055 |
| DEC-006 | Mac App Store/direct/both, universal entitlements, update/coexistence/support policy | Product owner with delivery manager; before related packaging/commerce/release closure | Distribution/cost and signing/notarization/update evidence; TASK-003/008/053/060 |
| DEC-007 | Exact integration baseline/branches/workspaces and review procedure from presently untracked iOS files | Delivery manager; before developer mutation | Recorded reproducible baseline preserving all existing work; TASK-002 |
| DEC-008 | Legacy detail conflicts not restated in current summary: exact job interviews/mandatory bottom-League-Two dismissal, history cap/age99+, anti-resale, stadium duration and old pacing targets | Delivery manager + domain owner/QA; before affected item Ready | Compare actual captured code to historical assertions, record preserve/supersede/gap with exact expectation; no silent implementation from old prose. TASK-004/037/046/051/052/058 |
| DEC-009 | App wordmark/icon/data/club/player rights and actual distribution-ready presentation | Product owner; before release package approval | Rights/identity review of current supplied world and original art; older fictional-only policy does not authorize silently replacing current club identities. TASK-015/023/056/059/060 |

## Working assumptions

Approved-account/server-authoritative current architecture is the baseline; fully local/account-free engine, Android, multiplayer, user database uploads, leaderboards and a result-changing live engine are not included. Offline handling means clear connection/uncertainty recovery, not offline career authority. Existing backend behavior is reused and verified; only demonstrated Apple gaps become live changes. Prices/platform policy/framework support and historical estimates are not revalidated by planning. QA and real devices remain independently required; no evidence availability is assumed. The user authorized commit-then-team delivery; routine scoped implementation follows that authorization rather than a new approval loop. No production deployment or purchase is needed to deliver this planning assignment.

## Current environment observation

Root located Xcode at `/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer`: Xcode27.0 build27A5218g. `xcodebuild -version` and `-showsdks` succeed with an explicit `DEVELOPER_DIR`, including iOS27/macOS27 and simulator SDKs. The global selected developer directory remains `/Library/Developer/CommandLineTools`; a global switch is not required for per-command builds. Native compiler/SDK availability is confirmed, not yet an app build pass.

`simctl list` could not connect to CoreSimulatorService/access the applicable user-library paths under current permissions. Simulator runtime/device readiness and physical-device/signing/staging access remain to be established; do not infer that no simulator runtime is installed. Source portability, contract/fixture and QA planning work can proceed independently while the coordinator resolves execution access.

## Risks

| ID | Risk / impact / likelihood | Owner | Mitigation / gate / status |
|---|---|---|---|
| RISK-001 | Untracked iOS baseline makes isolated checkout incomplete or loses references; high / observed condition | Delivery manager | TASK-002 preserves and records baseline before parallel editing; Open |
| RISK-002 | Unknown mutation response duplicates debit/result/contract/accounts; critical / plausible | Backend+iOS | Fault-injection and free-refresh lock/reconcile contract; TASK-013/014/029/030/054; Open |
| RISK-003 | Devices/signing/staging unavailable leaves shell/lifecycle/purchase claims unproven; high / unknown access | Delivery manager | Inventory resource owner and keep device gate blocked instead of simulator substitution; TASK-003/008/057; Open |
| RISK-004 | Wrapper performs poorly with full sprite/crowd/cutaway/audio workload; high / unmeasured | iOS | Real report spike/full and three-match profile early; evidence-based shell choice; Open |
| RISK-005 | Old palette/credit clocks/postmatch flow or live simulation proposal leaks into implementation; high / observed source conflicts | Delivery manager+QA | Source precedence, full heading disposition, concrete AC and no independent client simulation; Open |
| RISK-006 | API gaps or concurrent web changes cause native contract drift; high / plausible | Backend | Versioned inventory/fixed snapshot, scoped gaps, compatibility tests and reviewed baseline refresh; Open |
| RISK-007 | Store/purchase/account-linking/refund rules invalidate product assumptions; high / not yet researched | Product owner+backend | DEC-005/006 before M8; server-verified durable ledger/store testing; Open |
| RISK-008 | UI passes tests while visual/touch/VoiceOver/large-text state is unusable; high / plausible | QA | Matched gallery, actual input/accessibility matrix and device clips; TASK-057; Open |
| RISK-009 | Long-run world/finance/migration growth corrupts careers or stalls calendar; high / unmeasured | Backend+QA | TASK-052/058 deterministic/property/long-run/corruption recovery; Open |
| RISK-010 | First journey only routes to incomplete decision UI or defers account mutation; high / addressed in plan, unverified implementation | iOS+QA | TASK-030 genuine handlers and FIX-J02/04 required before TASK-031; Open until runtime evidence |
| RISK-011 | Earlier source label2584 conflicts with captured clean3b manifest; medium / found and corrected by root | Delivery manager | DEC-010 plus manifest/hash validation; planning correction recorded, not runtime test |
| RISK-012 | App/data branding rights or store presentation unresolved late; high / unknown review | Product owner | DEC-009 before release; do not replace current supplied identities without decision; Open |

No defect has been asserted against an Apple build that does not yet exist. Planning findings and their fixes belong in the independent planning review; runtime defects/evidence start in registers.md when observed.

## DEC-012 — Current sixteen-club world supersedes historical English counts

**Status:** source-parity correction independently confirmed by QA and approved for integration; full season/runtime acceptance remains open. **Affected promises:** G§4, TASK-015.AC3, TASK-034.AC2 and historical W§3.1 disposition. The user asked to preserve the current web game, not silently enlarge the database to an older narrative.

The captured `web/backend/resources/game-data/next-world-v1.json` declares `[16,16,16,16,16]`; its actual `clubs` dictionary contains16 names in each of Premier League, Championship, League One, League Two and Euro Super League,80 playable in total. Non-league pools contain15 English and81 European clubs. `WorldFactory::create` reads `repository->current()`, iterates the five DIVISIONS and actual bundle `clubs` entries (lines13,24–29), then builds division member lists from those clubs (lines134–143). Thus20/24 is not the current imported world.

`SeasonEngine.php` lines99–102 creates each lower-division play-off from indices2–5 (3rd–6th). `SeasonMovement::promotionCandidates` uses first/second/play-off winner. Its ordinary no-Euro-exchange case exchanges three clubs at each domestic boundary and one at LeagueTwo/non-league; Euro finalist exchange is required to preserve the recorded target sizes. QA demonstrated BUG-002 in the captured implementation: a lower-division finalist plus foreign Euro relegation can leave a domestic division short. That defect has a separately isolated backend regression/fix slice; do not report the invariant as already passing. Do not import a separate real-EFL rule table.

Bundle SHA-256: `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`. WorldFactory SHA-256: `b474f87023d7a14995d13d18eb153b2f12222349d68d7aaa2e960bbc110f80d6`. Coordinator receives `world-parity-evidence.json` with exact hashes for all four relevant source files. Archived files are unchanged. A future enlargement is a separate product/data migration decision rather than an accidental acceptance criterion.
