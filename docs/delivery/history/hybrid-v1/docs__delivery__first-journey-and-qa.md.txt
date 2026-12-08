# First complete journey and QA test design

**Current product override DEC-013:** native Sign in with Apple only; verified new app accounts are active automatically and receive500 load-game credits once from an atomic server ledger grant. No manual approval or app password flow; existing blocked/deleted identities and balances are preserved. See [Apple sign-in contract and dispatch](apple-sign-in-contract.md). Historical password/approval evidence is reusable infrastructure, not final Apple sign-in acceptance.


**Journey:** JOURNEY-001 — server-verified Apple player with500 starting credits completes a watched friendly and returns to a safely saved Office. **Runtime status:** Not run; no app build or runtime evidence is supplied by this planning assignment.

## Preconditions and fixture ownership

Use an isolated resettable non-production account/career for each run. Record integration revision, app/build/platform/OS, logical viewport/orientation, accessibility settings, API/engine/data version, seed and source baseline. TASK-005 supplies fixture data and reset procedure; test identifiers below are planned catalogue entries, not claims that fixtures already exist.

| Fixture | Needed starting state / expected record |
|---|---|
| FIX-J01 | New server-verified Apple app account, active automatically, authoritative500-credit wallet/one registration-grant ledger entry, Season1/Week1 career before first friendly, valid selectable main squad, no required decisions; expected report/score/events/weekly ledger/saved-version deltas |
| FIX-J02 | Same journey with a contract reaching zero and trialist review due after match; expected pending combined queues, valid renewal/release and academy offer/release/retain outcomes, then no pending queue after explicit completion |
| FIX-J03 | Managed injury before substitution limit; another after all three changes; opponent injury control case; resettable same-report variants |
| FIX-J04 | Lost command response before/after server commit during match submission, weekly accounts and each decision; explicit expected saved versions/ledger counts/credit deltas |
| FIX-J05 | Immutable renderer reports covering goal/celebration, scored/saved/wide/over/crossbar penalties, extra time/shootout, all stadium sizes/day/night and clashes; old report lacking modern frames |

Fixtures cannot be production user data. Successful reset must leave original source snapshot untouched. A borrowed mutable career shared by two agents is not reproducible evidence.

## Main end-to-end procedure

| Step | Action | Expected result / criterion links |
|---|---|---|
| 1 | Use native Sign in with Apple to register a new eligible test identity; repeat signin/concurrent-callback controls; compare blocked/deleted/another-owner identities | Server verifies subject/nonce/code before one autoactive account/one+500 grant and private library; no approval/password wait. Existing blocked/deleted mapping cannot reactivate and other-owner access fails. TASK-010/011/014 |
| 2 | Create Quick Start/Choose Club once, or ordinary-load known career with recorded credits; separately free-refresh it | World/club/Season1Week1 match fixture, newaccount500→firstordinarylimitedload499; free Refresh Saved Career/manualsave/autosave unchanged, no charge from create/autosave/manual save/free refresh; TASK-014/015 |
| 3 | Review Office and use Continue | Actual next action shown; tactical/money context present, route prepares first fixture without a hidden time advance; TASK-016 |
| 4 | Inspect dossier, pick eleven and five named substitutes; test both tap orders, one swap, one invalid-GK/unavailable rejection and corrected team | Exact assignment, written fit/selection guide, unique valid eligible XI/bench and complete readable dossier; TASK-017/018/020 |
| 5 | Set formation and seven tactics/personal inheritance, save/reopen draft and choose Full Text | Exact submitted formation/tactics, stable draft, newspaper preview/teamsheets precede explicit Start Match; TASK-019/020/027 |
| 6 | Start actual match; watch normal sequence, goal and related fixture sequences; pause, change speed/filter/camera/style and text-only | Server result committed once, score/events/identity stable, green/pixel presentation and source timings agree; TASK-021–027 |
| 7 | Open live tactics/substitutions and exercise managed injury fixture | Play pauses, only named legal changes and maximum three, affected player identified; batch replay semantics honest and result unchanged; TASK-028 |
| 8 | Background/lock and return; repeat process-termination/connection loss variant at checkpoints | No resubmit/duplicate score, preserved coherent cursor/decision and muted/paused sound, uncertainty reconciled before mutations; TASK-013/029 |
| 9 | Reach full time and expand result details | Full Time summary opens newspaper by default, optional statistics/ratings/assistant/standings reflect actual report; match week retained; TASK-030 |
| 10 | Press Continue once, then repeat tap/refresh fault variant | Real weekly accounts settle exactly once; with FIX-J02 real expired-contract and academy handlers require explicit choices, persist rejected/pending cases and only then return Office; TASK-030. No placeholder screen is acceptable |
| 11 | Reopen Report/Finance and saved career/Office | Assistant/transfer/ledger records remain available, saved version/credit effects reconcile, next Office week correct and no lost decisions. Record outcomes, not a generic “looks good”; TASK-014/030/031 |

JOURNEY-001 cannot close if FIX-J02 only routes to a later unfinished screen. TASK-030 includes genuine early combined decision and account integration; comprehensive contract, finance-screen and appointment/recovery coverage remains TASK-041/042/047. This is intentional vertical slicing and does not declare those later tasks complete.

## Required variants before M3 acceptance

- **JOURNEY-001.Boundary:** insufficient load credits/unlimited loads, invalid XI then correction, empty bench advice, stale career version, old report fallback.
- **JOURNEY-001.Decisions:** both queues present, renewal rejected then resolved, explicit academy retain/offer/release branch fixtures, restart with pending choice. No implicit bulk acceptance or timer acceptance.
- **JOURNEY-001.Unknown:** FIX-J04 before/after commit at match/account/decision boundaries. Assert at most one report/ledger/decision effect and ordinary-load debit; free saved-state refresh never resubmits or charges.
- **JOURNEY-001.Interruption:** background/lock/kill during action motion, goal/penalty cutaway, tactical/injury panel, accounts and decisions. Coherent result/cursor/required decision returns; no unintended audio restart.
- **JOURNEY-001.Accessibility:** usable portrait/landscape phone, iPad/Mac layout; VoiceOver text/control access, keyboard/pointer and no-drag selection; large text/reduced motion and sticky safe-area commands.
- **JOURNEY-001.Visual:** same report/action/viewport comparison for passing, shot/save, goal, penalty and injury, exact tokens/kits/score, agreed geometry/timing and minimum-device performance protocol. Static app launch is insufficient.

The full gallery/special-finals/Europe/season cases remain required in their later task and release suites even when a fixture subset supports M3. Use immutable replay fixtures for early renderer coverage; do not simulate an entire season merely to reach each visual case in the spike.

## Test case register and expected evidence

TEST-001–TEST-061 mirror tasks TASK-001–TASK-061; every AC is a separate result row (`TEST-nnn.AC1`, `.AC2`, `.AC3`) and may have normal/boundary/failure subcases. The detailed expected result is the corresponding numbered AC in [backlog.md](backlog.md), not a developer implementation snapshot. Shared fixtures are named/reset by TASK-005; support/method requirements come from TASK-003.

For every case, record preconditions, exact steps/command inputs, expected and observed results, revision/environment, fixture/seed/report/action, pass/fail/blocked/not-run, evidence and linked defects. QA defines additional cases when risk demands them. Historical bounded runtime cases are recorded separately; amended Apple-auth/500 grant cases remain unverified until their specific execution. Planning review validates criteria quality only; [registers.md](registers.md) stays explicit about missing runtime evidence.

Money/version/report assertions require saved-state/API/ledger evidence. Visual/layout requires matched images. Timing/highlights/audio/lifecycle require clips and/or instrumented metrics plus appropriate physical-device observation. VoiceOver/keyboard/touch require manual environment evidence. A developer unit test does not close each of those categories.

## Risk priority and exit

Highest priority: data loss/duplicate mutation or charge; cross-account access; incorrect score/accepted goals; lost required choice; mismatch in batch semantics; wrong transfer/finance boundary; unreadable or inaccessible critical controls. Then cover visual/pacing/audio/performance and full-world/season continuity.

QA can reject or block the candidate and records reproducible expected/actual evidence in the defect register. Fixes are retested on the integrated revision. Delivery manager accepts M3 only when all applicable criteria pass and required environment evidence exists; missing device access remains an open gate. Whole-game release also requires TASK-057–060 and product-owner launch authorization under TASK-061.

## Amended Apple account/credit variants — TEST010/011/014

Use synthetic signed-token/provider stubs for negative/replay/atomicity tests and label them as such; actual native Apple authorization needs configured signed target/provider evidence. Cover fresh eligible subject500/onegrant, repeat/concurrent callback/reinstall/devicechange sameaccount/nogrant, missingemail/relay/name omitted, wrongnonce/state/key/audience/expiry/code, cancellation, responseunknown, existing blocked/deleted identity, emailcollision/noautolink, grantrollback and existingbalanceunchanged. On that actual newly registered account firstordinaryload499, freeRefreshSavedCareer/manualsave/autosave/training unchanged; account/purchase restoration never repeats the grant. No implicit retroactive500 grant. Actual process termination/relaunch+Keychain, credential revocation/delete and current trustedWK/account epoch evidence stay explicit gates.
