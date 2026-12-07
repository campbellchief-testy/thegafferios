# The Gaffer — Apple delivery and parity acceptance plan

**DEC-013 product amendment:** [Sign in with Apple and500 starting credits](delivery/apple-sign-in-contract.md) supersedes native approval/password signup. New verified app accounts activate automatically, receive500 once atomically on server and can begin without buying credits; existing accounts/balances and original web approval policy are unchanged.


**Revision:** 1.2, 7 December 2026; delivery-manager backlog and assignments linked. Supplements phases N0–N9 in the [migration assessment](../native-macos-ios-packaging-migration-plan.md). This update completes documentation capture only. All app-build, device, purchase and release work below remains to be delivered.

## Team ownership and acceptance

Use the [four-agent team agreement](The_Gaffer_Agentic_Development_Team.md). The delivery manager owns the backlog/sequencing and records acceptance; iOS and backend developers own their implementation; QA independently verifies the integrated build against agreed criteria and may reject failures. All roles share requirement IDs, contracts, decisions, defects and evidence. Work uses isolated branches/workspaces and reviewed integration. The product owner retains decisions about promised functionality, significant costs, launch scope and final release authorization.

The first planning assignment has been dispatched to the delivery manager. Use the [operational planning pack](delivery/README.md) for requirement IDs, milestones, testable tasks, coordinated assignments and the first complete journey. The [independent QA planning review](delivery/qa-planning-review.md) concerns specification/backlog readiness; it does not verify app behavior or begin implementation. Apply the team's definition of done together with section 6 below; current physical-device and visual gates remain required.

## 1. Current baseline and scope

Build the complete player client described by the [game specification](The_Gaffer_iOS_Game_Spec.md), [visual specification](The_Gaffer_iOS_Visual_and_Highlight_Spec.md) and complete imported manual. Preserve authoritative web rules and close visual parity. Use the captured implementation and manifest for exact comparison. The manifest records captured commit `3b755533297da1ef0e521a8fcea5e05cf6e9a49c` and a clean working tree; runtime validation/deployment status remains unasserted.

The older packaging assessment is an options analysis. Its line counts, framework support, estimates and policy links are dated evidence. Recheck them only when making the corresponding delivery decision; do not treat this documentation refresh as a framework selection or new estimate. Full offline simulation and account-free local careers require a separate product decision and engine/persistence specification.

## 2. Independently reviewable slices

| Slice | Existing phase | Deliverable | Acceptance evidence |
|---|---|---|---|
| P0 — Freeze and reconcile | N0 | This versioned spec pack, full imported references, manifest, current behavior overrides | Every copied file matches its recorded hash; source working-tree status is recorded; source web files unchanged by this task |
| P1 — Visual foundation | N1 | Shared green palette, type, panels, controls, navigation, safe areas and accessibility settings | Matched save room/Office/table/dialog images at narrow phone, tablet and Mac sizes; no starter-theme text leakage |
| P2 — Real match packaging spike | N2 | Candidate shell runs an actual captured report, sprites, stadium, goals, penalty, sound and lifecycle | Same fixture/action clips on physical iPhone and iPad, plus Mac; measured frame pacing, background/return, VoiceOver and keyboard behavior; choose shell from evidence |
| P3 — Career and command safety | N3–N4 | Server-verified Apple session, autoactive new account/500 once, private save library, state refresh, version conflicts, dashboard/world/history | New Apple signup needs no approval, has500credits and one grant; first ordinary load499/free refresh unchanged; existing career opens correctly, uncertain write cannot repeat, refresh does not debit credit, interruption resumes correctly |
| P4 — Team and tactical parity | N5 | XI/bench, formations, tap/drag paths, advice, dossiers, individual tactics and drafts | All formation IDs retained; no duplicate player; both tap orders; correct eligibility and bench warnings; identical submitted selection/tactics |
| P5 — Market and money | N5 | Listed/free agents/scouting/shortlist, offers, personal terms, contracts, finance and spending forecasts | Current restrictions and reservations match; six-target cap; repeated-tap protection; renew/rebid/cancel/release; balances and saved state agree with web |
| P6 — Living career | N5 | Club Decisions, board/job preferences/recovery, youth plans/trials, stadium and close season | No implicit acceptance; progress counted by correct clocks; summer training saves before next action; no friendly before training; board/history consistent |
| P7 — Full matchday parity | N6 | Preview, teamsheets, default Retro renderer, filters/cameras, interruption panels, report summaries | Same report IDs/events/score, action timings and kits; live commands documented as batch/replay semantics; routine compact summary; special finals preserved |
| P8 — Saves and Apple commerce | N7 | Load credit handling, account controls, native purchases, verified entitlement recovery | Appropriate store test environment proves pending/cancel/interrupted purchase recovery, account association, receipt verification, no duplicate grants and correct restore behavior per product type |
| P9 — Complete season and release | N8–N9 | Season rollover, history/movement, accessibility, support/privacy/store artifacts | End-to-end season and new-club continuation on supported devices; purchase and lifecycle gates pass; signed release and store work separately reviewed |

P2 deliberately tests the actual retro highlight engine early. A text-only shell spike or a static pitch cannot prove the required look, feel or performance. Continue delivery one slice at a time; a completed document must not be marked as a completed app phase.

## 3. Functional parity checklist

Use identical seed, engine version and initial career snapshot when comparing game outcomes. Rendering comparisons use the same immutable report and action IDs. At minimum verify:

- New/Quick Start, Apple-only signup/sign-in, automatic activation and once-only500-credit grant, private load/delete, manual save/autosave and ordinary-load versus free-refresh credit behavior.
- Continue priority, employed job inbox versus unemployed recovery, pending contract/offer persistence, combined explicit renewals and academy decisions.
- Every formation/role, individual instruction inheritance, assistant explanation, five-player bench, missing-slot feedback, both tap orders and pointer drag swaps.
- Instant versus watched result equivalence; no accidental playback skip; live navigation locking; correct injury interruption and exhausted-substitution path.
- Score from accepted goals; extra time/shootout distinct; old reports without new frames readable; identity mapping stable through substitutions.
- Ordinary Full Text and Instant Result use the compact result with newspaper expanded; one Continue settles weekly accounts exactly once; assistant/Finance detail remains reachable.
- Other-club final Watch/Simulate, final replay persistence, tie/group/cup roundup, idempotent honours, league matchday completion before ranking/board review.
- Under-18 recruitment/listing protection, free-agent under-28 eligibility boundary, reputation/rival refusal, 175% bid ceiling, accepted bid then contract, rebid/cancel fund release.
- Persistent six-player shortlist, estimated versus known terms, one-player forecast limits, cash/budget/reservations and wage payroll/ceiling agreement.
- Incoming rejection cooldown measured by managed matches across buyers, significantly improved-offer exception and legacy rejection-record compatibility.
- Main/reserve and total limits, signing-to-reserves behavior, youth registration/trial limits, contract expiry/release, prospect minutes and four-competitive-match reviews.
- Overdraft interest, embargo/forced sale with youth protection, chairman support, budget reallocations and overspending board evidence without duplicate ledger changes.
- Job changes/dismissal/recovery drafts, manager history, retirement announcements, varied preseason fitness and historical season roster fallback.
- Complete league/cup/play-off/European settlement, movement destinations, season development/ageing and calendar preparation once; summer training week labels and saved-state refresh.

The captured source tests are regression examples, not a complete test suite copied into a runnable Apple project. Use current upstream tests and meaningful new platform checks when implementation begins. This documentation-only update does not run or claim them.

## 4. Visual and match evidence checklist

Follow the visual specification's full gallery and motion cases. Confirm all three stadium sizes, day/night, whole/follow camera, Retro/Classic, available kit patterns and clash fallback. Review smallest supported phone in both orientations, iPad and Mac. Capture regular and large text, reduced motion, colour-independent labels, VoiceOver focus order, keyboard navigation and touch interactions.

For goal/penalty/save sequences, compare setup, ball travel, reveal, score change, reaction, next action and fixed-duration timing. Record goal style determinism and goalkeeper states. Verify phone controls remain visible while commentary scrolls and Return to Match is always reachable. Measure frame pacing over a representative full match, not just one animation.

Deliver static comparisons and short clips alongside device/OS, viewport, report ID, action ID, settings and known differences. Review exact colours and gameplay labels separately from font rasterization. Document each necessary native adaptation; do not conceal large differences behind a screenshot-diff threshold.

## 5. Recovery and unknown outcomes

Interrupt before/after match submission, during action animation, goal cutaway, substitution panel, account settlement, transfer completion, training advance, save/load debit and purchase confirmation. Include app background, incoming audio interruption, screen lock, process termination, offline connection and stale career version.

Expected behavior: at most one committed result/ledger entry/debit/entitlement; explicit uncertainty until refreshed; replay returns to a coherent cursor without duplicated reveals; required decisions remain actionable; no command silently reruns. Client replay progress and authoritative career version are separate records. Restore sound and playback only according to safe lifecycle behavior and player preferences.

## 6. Definition of done per slice

Record delivered behavior, changed product/manual content, relevant automated checks, matched visual evidence, physical device/OS evidence when applicable, and unresolved limitations. Use the feature's actual consumer path rather than an implementation-mirroring test. Do not mark passing automated checks as proof of visual or touch parity. Update the Apple-facing manual when controls or commerce change; keep the imported reference manual untouched.

Before beta, close every feature-coverage row or document an explicitly accepted product change. Revisit current platform/store requirements and framework dependencies at the related phase. Before release, verify the complete career loop, single-settlement recovery, purchases, privacy/account actions and all supported input/accessibility modes.

## 7. Refresh procedure

When more web work is selected for adoption, compare its current manual, product rules, CSS/renderer, services, API and tests against this baseline. Capture a new dated snapshot with HEAD, branch, local diff and per-file hashes. Update authored overrides and acceptance rows, retaining older snapshots for traceability. Do not silently replace the baseline with whichever web revision happens to be on disk during app implementation.
