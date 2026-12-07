# Coordinated assignments and interface handoffs

**Current product override DEC-013:** native Sign in with Apple only; verified new app accounts are active automatically and receive500 load-game credits once from an atomic server ledger grant. No manual approval or app password flow; existing blocked/deleted identities and balances are preserved. See [Apple sign-in contract and dispatch](apple-sign-in-contract.md). Historical password/approval evidence is reusable infrastructure, not final Apple sign-in acceptance.


**Revision:** 1.0, 7 December 2026. The product owner has authorized committing the completed planning baseline and then starting the team on delivery. These are the first coordinated packets to activate after that commit; no further blanket implementation approval is needed. The initial role packets below retain their original sequencing context; isolated developer workspaces are now active and the coordinator records exact current dispatch/revision.

## Repository and isolation boundary

Destination is `/Users/lukecampbell/GitHub/thegafferios`; it currently has untracked specifications/reference files and no Apple application implementation verified by this planning assignment. Before developers begin, TASK-002 must establish and record an exact reproducible integration baseline without losing those files. Branch/workspace names below are proposals, not existing resources:

| Role | Proposed isolated workspace/branch | Allowed initial scope |
|---|---|---|
| Delivery manager | Integration baseline in thegafferios; proposed `delivery/ios-integration` | Maintain backlog/records/assignments and integrate reviewed planning work |
| iOS developer | Isolated thegafferios checkout; proposed `delivery/ios-foundation` | Begin inventory/build/portability work after baseline commit; implement ready assigned tasks as their dependencies pass |
| Backend developer | Separate read-only thegafferweb inspection plus its own planning output; proposed later `delivery/ios-api` | Contract/fixture inventory initially; no live-web mutation or deployment |
| QA engineer | Separate checkout of exact integrated thegafferios candidate; proposed `delivery/qa-evidence` | Independent criteria/test-plan review first; runtime verification only after build exists |

Confirm the actual path and baseline before every edit. Proposed branch names do not bypass ownership or environmental access. Captured code under `docs/reference/` remains immutable reference, not the live server tree. No two agents edit a shared working checkout concurrently.

## DM-INITIAL — Delivery manager

**Active planning assignment:** TASK-001, coordinate TASK-002–005. Preserve current scope/architecture and ask only material questions that cannot be resolved from the baseline. Maintain source coverage and acyclic dependencies, record independent QA findings, and correct criteria before implementation dispatch. Report complete/verified, in progress, blocker/decision, defects/impact and next deliverable separately.

**Outputs:** this backlog plus QA-reviewed refinements, source/ownership/environment inventory, agreed first-journey definition, contracts and fixtures, decisions/risks and activation-ready role packets. All app verification remains unperformed until evidence exists. No significant scope/cost or release decision is delegated away from the product owner.

## IOS-INITIAL — Front end/iOS developer

**Prepared planning scope:** inspect TASK-003/004 prerequisites and produce portability/build inventory for TASK-006–008. Confirm target checkout; inventory navigation/storage/audio/timers/lifecycle/build dependencies and selected source assets. Identify smallest reuse-first extraction needed; do not choose a wholesale rewrite from an old options section. Record native signing/device gaps as facts, not inferred access.

**First implementation packet after activation:** TASK-006–008, after TASK-002/003/004/005 and independent criteria review where applicable. Reuse terminal styling and actual report renderer; candidate shells must render real goal/penalty scenarios, not mocks. Leave session/commerce business logic with authoritative backend; adapters cannot manufacture success.

**Required handoff:** exact baseline/build/revision, changed component/platform boundaries, commands/configuration to reproduce, fixture/report/action IDs, meaningful checks, matched screenshots/clips, measured device limitations and any API gap requiring backend work. Primary future tasks are listed by owner in backlog.json; a task being listed does not start it.

## API-INITIAL — Backend developer

**Prepared inspection/contracts packet:** TASK-004–005. Read actual captured OpenAPI/routes/domain/application services and compare the selected live checkout read-only only if needed to identify drift. Publish a route/command/error/authority inventory and reusable deterministic fixture catalogue. Source HEAD/local changes are not proof of deployment or passing tests.

Agree these first interfaces with iOS and QA before dependent parallel work:

| Contract | Required agreement and tests |
|---|---|
| Session/account | Native AuthenticationServices + verified Apple exchange/nonce/subject, automatic new-app activation/500 atomic grant, blocked/deleted states, owner isolation, secure session/revocation and unchanged web approval/CSRF compatibility |
| Library/load/refresh | Read-only free refresh versus credit-consuming ordinary load; expected effects/version; duplicate/unknown-outcome lookup/reconciliation |
| Career commands | Actual route/schema, expected version, request identity/idempotency where available, validation/conflict/timeout/maintenance responses and pending operation state |
| Match report | Engine/report version, fixture/seed, immutable events/action IDs, packed/unpacked frames/identity map, resolved kits/stadium, goals versus shootout and old-report fallback |
| Replay management | Exact current live tactics/substitution persistence and error semantics; no future simulation outcome change promised |
| Post-match/decisions | Weekly accounts exactly once, pending renewal/academy state/actions, explicit decisions and return-to-Office saved version |
| Later market/finance/store | Reservation/cost units, eligibility, contract/ledger changes and verified receipt/entitlement contract before dependent work |

Classify each behavior as existing/reusable, missing Apple capability, or unresolved with evidence. Do not rebuild working simulation/financial services merely because a backlog task says Deliver. For a demonstrated gap, prepare a follow-on packet naming the live repository, exact target files, tests, compatibility/migration/rollback impact and isolated branch. The coordinator can activate that concrete follow-on packet under the user's delivery authorization without asking for duplicate blanket approval. Deployment remains a separate release action.

**Required handoff:** actual route/schema examples, known validation/error cases, resettable non-production fixture identities, required environment/configuration, gap list, relevant upstream test commands/results if run, and existing-versus-proposed distinction. Never fabricate passing tests or production state.

## QA-INITIAL — QA engineer

**Prepared planning review packet:** TASK-001 AC2 and test preparation for TEST-001–TEST-031. Independently check every current source heading has coverage/disposition, measurable boundaries and unambiguous expected results; inspect dependencies for first-journey feasibility. Record criterion defects before implementation and never weaken promises to match code.

Build normal/boundary/failure cases using [first-journey-and-qa.md](first-journey-and-qa.md) and criteria in [backlog.md](backlog.md). Reserve missing device/environment cases as Not run/Blocked with owner/resource needs. Review visual timing, batch-result semantics, load-credit accounting and genuine early decision/account settlement explicitly.

**First runtime packet:** TASK-031 after candidate integration. Independently run exact build on agreed matrix and trace each result to criterion, fixture and evidence. Developer evidence assists reproducibility but does not count as independent QA execution. Review remaining game slices as their owner hands them over; TASK-057/058/060 are release gates, not already scheduled runs.

**Required handoff:** planning findings; approved/blocked criterion set; test case/subcase matrix; then runtime results/defects/retests/evidence and release recommendation when warranted. QA may reject criteria failures; it cannot remove functionality or declare missing hardware tests passed.

## Dispatch readiness checklist

Before any implementation packet starts: source baseline and isolated ownership recorded; relevant criteria independently reviewed; actual contracts/fixtures agreed; build/environment access or explicit blocked cases identified; routine decisions resolved within role authority; scope-changing decisions escalated only when material. Do not dispatch the whole product as one unbounded task. Activate one reviewable packet with its IDs/dependencies and concrete handoff expectation.

## Current auth dispatch supersession

[APPLE-AUTH-014A–D](apple-sign-in-contract.md) assigns backend contract/config then server identity+grant, native Apple UI/session adaptation and independent QA. These supersede final-product password/account-approval portions of earlier role packets; old fixture infrastructure remains test-only. Do not wait for the conditional focus CSS investigation to prepare native Apple source/interfaces. Backend owns actual provider verification, unique Apple mapping and atomic500 registration ledger; iOS owns system authorization/presentation and native-only secrets; QA owns amended task matrix and real signed-target versus stub attribution. Root assigns actual signing/key/resource access and serial checks; no new blanket permission stage.
