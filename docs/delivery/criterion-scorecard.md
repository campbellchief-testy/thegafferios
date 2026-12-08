> **HISTORICAL HYBRID v1 SCORECARD.** DEC-014 selects an on-device Swift engine. The frozen rows/counts below assess the earlier external-PHP prototype, not current local-native completion. Do not use its percentages as the new app completion figure. Original bytes are preserved in [the baseline archive](history/hybrid-v1/README.md); revised local criteria require new evidence reassessment.

# Criterion progress scorecard

Independent classification review PASS. Evidence frozen at `6f17603b622795fa49a9436fa78bd992aad8ca92` on 8 December 2026. This report does not change the [61-task backlog](backlog.json), its 183 criteria, task statuses or release gates.

Complete means the **whole criterion**, not a test count or a task mention. Implementation Complete records code/integration coverage; verification Complete requires direct evidence for every stated behavior. Partial means a delivered or verified subset with explicit remaining work. Open means no applicable implementation/verification beyond reference or planning. Partial has **no half-credit**. Formal acceptance is separate and has not been granted by this scorecard.

| Measure | Complete | Partial | Open | Complete / 183 |
|---|---:|---:|---:|---:|
| Implementation criteria | 44 | 127 | 12 | 24.04% |
| Verification criteria | 9 | 100 | 74 | 4.92% |

The verified-criteria figure is **9/183 = 4.92%**, after independent classification review. It measures criteria fully supported by recorded evidence, **not overall engineering effort completed or release readiness**. Implementation coverage uses the same unweighted denominator; it cannot be averaged with verification. The tracker separately has 27/61 tasks started (44.3%), 34 planned and zero Accepted. Source-import coverage is 60/60 files; that does not close native feature or device requirements.

The controlled two-friendly simulator journey, real weekly ledger, rejected/new renewal, academy choice, saved Office and normal Keychain relaunch are verified bounded flows. Third backend HTTP and Foundation-native transport are verified; the current third watched-screen run is still excluded. Real Apple authorization, physical-device/accessibility/performance matrix, purchases, longer football/career paths and release/operations remain open. See the machine-readable [full scorecard](criterion-scorecard.json) for exact unchanged criterion text, SHA-256, evidence, definitions and counts.

Evidence below is limited to the stated subset on Partial/Open rows. In particular, copied UI source is implementation evidence, not an executed native boundary test. Older milestone narratives do not override newer bounded QA, and a bounded QA pass does not grant the full milestone.

| Criterion | Implementation | Verification | Direct scope / remaining gate |
|---|---|---|---|
| TASK-001-AC1 | Complete | Complete | Traceability source review complete; later product decisions remain explicitly superseding. [Evidence](qa-planning-review.md) |
| TASK-001-AC2 | Complete | Complete | Planning QA and Apple amendment review recorded; runtime QA is separate. [Evidence](qa-planning-review.md) |
| TASK-001-AC3 | Complete | Complete | No task or launch approval is inferred from implementation or bounded test evidence. [Evidence](qa-planning-review.md) |
| TASK-002-AC1 | Partial | Partial | Historical initial dirty-state/baseline sequence has not been independently re-audited for this scorecard. [Evidence](coordination.md) |
| TASK-002-AC2 | Complete | Partial | Named ownership and target guards are recorded; evidence does not audit confirmation/conflict prevention for every mutation. [Evidence](coordination.md) |
| TASK-002-AC3 | Partial | Partial | Clean builds exist; complete rollback reproduction remains outside this classification. [Evidence](coordination.md) |
| TASK-003-AC1 | Partial | Partial | Physical device/account availability and final OS promises remain open. [Evidence](milestones.md) |
| TASK-003-AC2 | Partial | Open | Full accessibility/orientation/width matrix has not passed. [Evidence](milestones.md) |
| TASK-003-AC3 | Partial | Partial | Budgets/procedures are proposed; minimum-device startup/memory/frame measurements remain open. [Evidence](milestones.md) |
| TASK-004-AC1 | Partial | Partial | Auth/load/friendly/weekly/decision contracts exist; the full player-command inventory is incomplete. [Evidence](../qa/api-contracts-003-review.md) |
| TASK-004-AC2 | Partial | Partial | Current connected subset agreed; all live-management replay contract examples are not closed. [Evidence](../qa/api-contracts-003-review.md) |
| TASK-004-AC3 | Complete | Complete | Isolated compatibility/gap packets preserve the original live checkout; no deployment implied. [Evidence](../qa/api-contracts-003-review.md) |
| TASK-005-AC1 | Complete | Complete | Synthetic, signed-provider and actual report/failure fixtures are pinned and sanitized. [Evidence](../qa/expanded-fixture-review.md) |
| TASK-005-AC2 | Partial | Partial | Full penalties/European/rollover/used-substitution catalogue is not verified. [Evidence](../qa/expanded-fixture-review.md) |
| TASK-005-AC3 | Partial | Partial | Disposable fixture reset is demonstrated; replay coverage for every required family remains incomplete. [Evidence](../qa/expanded-fixture-review.md) |
| TASK-006-AC1 | Complete | Partial | Source tokens/components are reused; all computed-token/native states not audited. [Evidence](../qa/first-foundation-review.md) |
| TASK-006-AC2 | Complete | Partial | Reusable compositions exist; all widths/states have not passed. [Evidence](../qa/first-foundation-review.md) |
| TASK-006-AC3 | Partial | Open | Complete matched reference/native image catalogue remains open. [Evidence](../qa/first-foundation-review.md) |
| TASK-007-AC1 | Partial | Partial | Native private boundaries and journals exist; full lifecycle/preferences/link coverage remains. [Evidence](../qa/native-bridge-review.md) |
| TASK-007-AC2 | Partial | Partial | Broader navigation/destructive commands remain gated. [Evidence](../qa/native-bridge-review.md) |
| TASK-007-AC3 | Partial | Partial | Focus correction and account fences are tested; full keyboard/orientation/focus-return matrix remains. [Evidence](../qa/native-bridge-review.md) |
| TASK-008-AC1 | Partial | Partial | Real retro is watched in the controlled simulator; every penalty/sound/fallback-shell case remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-008-AC2 | Partial | Open | No physical-device full-match/thermal/audio/accessibility matrix evidence. [Evidence](../qa/native-gui024-journey.md) |
| TASK-008-AC3 | Partial | Partial | Reproducible Debug builds exist; final purchase bridge/signing feasibility remains open. [Evidence](../qa/native-gui024-journey.md) |
| TASK-009-AC1 | Partial | Partial | Reuse shell works for a controlled journey; comparative device performance/accessibility is incomplete. [Evidence](decisions-and-risks.md) |
| TASK-009-AC2 | Partial | Open | Native reuse is implemented; final architecture/support gate not closed. [Evidence](decisions-and-risks.md) |
| TASK-009-AC3 | Partial | Partial | DEC-002/003 remaining physical/performance/distribution decisions are not closed. [Evidence](decisions-and-risks.md) |
| TASK-010-AC1 | Partial | Partial | Server identity/claims/atomic500 controlled-provider checks pass; live Apple and complete account-lifecycle scope remain. [Evidence](../qa/apple014b-vertical-review.md) |
| TASK-010-AC2 | Partial | Partial | Actual normal Keychain restore observed; revocation/deletion/remote secret lifecycle remains incomplete. [Evidence](../qa/apple014b-vertical-review.md) |
| TASK-010-AC3 | Complete | Partial | Compatibility and duplicate-grant tests exist; live-provider/reinstall/device-change matrix remains unverified. [Evidence](../qa/apple014b-vertical-review.md) |
| TASK-011-AC1 | Partial | Partial | Native AuthenticationServices code exists; actual live Apple supported-device signup remains unverified. [Evidence](../qa/apple014-ui-review.md) |
| TASK-011-AC2 | Partial | Partial | Deletion/export/remote revoke and complete link lifecycle are not delivered. [Evidence](../qa/apple014-ui-review.md) |
| TASK-011-AC3 | Partial | Partial | Normal actual Keychain restore passes; actual Apple authorizations and full account/cache transitions remain. [Evidence](../qa/apple014-ui-review.md) |
| TASK-012-AC1 | Open | Open | Minimum-client/maintenance/platform contract has not been delivered. [Evidence](../qa/api-contracts-003-review.md) |
| TASK-012-AC2 | Partial | Partial | Version conflicts reject in scoped operations; supported-version deployment compatibility remains. [Evidence](../qa/api-contracts-003-review.md) |
| TASK-012-AC3 | Partial | Partial | Scoped uncertainty UI exists; maintenance/update/feature-disable flows remain. [Evidence](../qa/api-contracts-003-review.md) |
| TASK-013-AC1 | Partial | Partial | Single-command admission covers connected families; transfer/training/commerce native writes remain gated. [Evidence](../qa/pending-match021-actual-independent-review.md) |
| TASK-013-AC2 | Partial | Partial | Actual headless lost-response/process proof passes; installed UI and all command families remain. [Evidence](../qa/pending-match021-actual-independent-review.md) |
| TASK-013-AC3 | Partial | Partial | Before-forward/rollback/stale probes pass for scoped families; broader command/retry matrix remains. [Evidence](../qa/pending-match021-actual-independent-review.md) |
| TASK-014-AC1 | Partial | Partial | Owned library/load exists; create/delete and full metadata/retry UI remain gated. [Evidence](../qa/apple014-signed-http-review.md) |
| TASK-014-AC2 | Complete | Partial | New-only500, ordinary499, free refresh and unlimited/zero-credit checks pass; every autosave/manual-save/training no-debit case is not directly evidenced. [Evidence](../qa/apple014-signed-http-review.md) |
| TASK-014-AC3 | Partial | Partial | Duplicate/unknown load recovery is proven; migrated/corrupt-newest saved-career recovery remains. [Evidence](../qa/apple014-signed-http-review.md) |
| TASK-015-AC1 | Partial | Open | Quick Start/Choose Club commands are not enabled natively. [Evidence](world-parity-evidence.json) |
| TASK-015-AC2 | Complete | Partial | Imported world/seed generation is reused; complete native career creation remains gated. [Evidence](world-parity-evidence.json) |
| TASK-015-AC3 | Complete | Complete | Captured80-playable/five16-club world and corrected current movement policy are explicitly verified. [Evidence](world-parity-evidence.json) |
| TASK-016-AC1 | Complete | Partial | Office code reused and controlled actual Office observed; all job/retirement inbox combinations remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-016-AC2 | Partial | Partial | Renewal/academy routing works; all higher-priority job/incoming/training cases remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-016-AC3 | Partial | Partial | Explicit timers/pending guards tested; all approach/saving/navigation combinations remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-017-AC1 | Complete | Partial | Exact qualitative vocabulary is reused; full accessible-copy secret scan remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-017-AC2 | Complete | Partial | Dossiers/filters implemented; complete native field/order coverage remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-017-AC3 | Complete | Partial | Deterministic assessment logic is reused; cross-platform elite/missing-name cases remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-018-AC1 | Complete | Partial | Actual selection/advice used; all shirt-first/player-first/Details/cancel paths remain. [Evidence](../qa/third-friendly020-client-independent-review.md) |
| TASK-018-AC2 | Complete | Partial | Distinct XI guard exists; full drag/keyboard/touch equivalence remains. [Evidence](../qa/third-friendly020-client-independent-review.md) |
| TASK-018-AC3 | Complete | Partial | Bench rules implemented; severe-mismatch/empty-bench and all availability cases remain. [Evidence](../qa/third-friendly020-client-independent-review.md) |
| TASK-019-AC1 | Complete | Partial | Formation and pair tables reused; all formation/suitability native cases remain. [Evidence](../qa/third-friendly020-native-independent-review.md) |
| TASK-019-AC2 | Complete | Partial | Seven tactics/personal intent is hashed and tested; complete UI submission combinations remain. [Evidence](../qa/third-friendly020-native-independent-review.md) |
| TASK-019-AC3 | Partial | Partial | Authoritative engine reused; all listed coherence samples remain unverified on native path. [Evidence](../qa/third-friendly020-native-independent-review.md) |
| TASK-020-AC1 | Partial | Partial | Assistant is actually used; full eligibility/cover boundary matrix remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-020-AC2 | Complete | Partial | Advice panel exists; all warnings/alternatives native cases remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-020-AC3 | Partial | Partial | Native durable Save Draft/account-switch behavior remains gated. [Evidence](../qa/native-gui024-journey.md) |
| TASK-021-AC1 | Partial | Partial | Friendly server generation precedes replay; all Full Text/Instant families and deterministic equality remain. [Evidence](../qa/third-friendly020-native-wire-independent-review.md) |
| TASK-021-AC2 | Partial | Partial | Full/compact identities/frames verified for scoped friendlies; complete schema/score/shootout matrix remains. [Evidence](../qa/third-friendly020-native-wire-independent-review.md) |
| TASK-021-AC3 | Partial | Partial | Readable compact fallback exists; all legacy-report malformed/unowned fixture variants remain. [Evidence](../qa/third-friendly020-native-wire-independent-review.md) |
| TASK-022-AC1 | Complete | Partial | Real pitch/stadium is watched; all sizes/day/night/reference geometry remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-022-AC2 | Complete | Partial | Whole/follow reused; all framing/camera-result invariance cases remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-022-AC3 | Partial | Partial | Mobile code exists; complete matched phone/native camera matrix remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-023-AC1 | Complete | Partial | Retro/Classic source reused; exact dimensions across matched captures remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-023-AC2 | Complete | Partial | Kit resolver/report reuse exists; all patterns/clashes/renames remain unverified natively. [Evidence](../qa/full-game-port-review.md) |
| TASK-023-AC3 | Complete | Partial | Stable figures/labels reused; complete accessible identity context matrix remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-024-AC1 | Complete | Partial | Interpolation/identity code reused; all substitution/legacy/reveal cases remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-024-AC2 | Complete | Partial | Captured sprite timing constants reused; native phase timing not measured. [Evidence](../qa/full-game-port-review.md) |
| TASK-024-AC3 | Complete | Partial | Scheduling constants reused; one-frame tolerance has not been measured. [Evidence](../qa/full-game-port-review.md) |
| TASK-025-AC1 | Complete | Partial | Watched goals exist; pause/filter/resume once-only matrix remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-025-AC2 | Complete | Partial | Cutaway code retained; all deterministic celebration types/kits not compared. [Evidence](../qa/full-game-port-review.md) |
| TASK-025-AC3 | Complete | Partial | Participant/reduced-motion logic retained; full keeper/group variants remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-026-AC1 | Complete | Partial | Penalty geometry source retained; exact native staging not measured. [Evidence](../qa/full-game-port-review.md) |
| TASK-026-AC2 | Complete | Partial | Penalty variants source retained; all miss/reduced-timing native fixtures remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-026-AC3 | Partial | Partial | Shootout source exists; attributable native competitive settlement remains gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-027-AC1 | Complete | Partial | Actual preview/teamsheet/Start used; Full Text/Instant permutations remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-027-AC2 | Complete | Partial | Playback controls retained/watched subset; every filter/style/text path remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-027-AC3 | Complete | Partial | Native mobile gameplay watched; all scroll/panel/semantic accessibility cases remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-028-AC1 | Partial | Partial | Replay-management source retained; full native attributable tactical/substitution contract not integrated. [Evidence](../qa/native-gui024-journey.md) |
| TASK-028-AC2 | Partial | Partial | Actual managed injury handling observed; opponent/three-used/fourth-reject matrix remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-028-AC3 | Partial | Partial | Source guards retained; interruption/pre-panel state/three-event coverage remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-029-AC1 | Partial | Open | No native three-match audio/interruption/route-change proof. [Evidence](../qa/pending-match021-actual-independent-review.md) |
| TASK-029-AC2 | Partial | Partial | Completed restore and headless pending-write faults pass; full replay cursor/audio/panel lifecycle remains. [Evidence](../qa/pending-match021-actual-independent-review.md) |
| TASK-029-AC3 | Partial | Partial | Preferences source exists; complete durable preference/accessibility behavior remains. [Evidence](../qa/pending-match021-actual-independent-review.md) |
| TASK-030-AC1 | Partial | Partial | Real full/compact results exist; Full Text/Instant/all optional panels remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-030-AC2 | Complete | Complete | Actual weekly settlement and explicit rejected/new renewal plus academy choices reach saved Office; duplicate/effect guards separately verified. [Evidence](../qa/native-gui024-journey.md) |
| TASK-030-AC3 | Partial | Partial | Broader final/neutral/season routing and timer cases remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-031-AC1 | Partial | Partial | Controlled happy path is verified; all TEST-001–030/unknown-outcome installed variants remain. [Evidence](../qa/native-gui024-independent-review.md) |
| TASK-031-AC2 | Partial | Open | Full physical iPhone/iPad/Mac/accessibility/interruption matrix remains open. [Evidence](../qa/native-gui024-independent-review.md) |
| TASK-031-AC3 | Partial | Partial | Bounded QA verdicts exist; full journey gate recommendation/acceptance remains open. [Evidence](../qa/native-gui024-independent-review.md) |
| TASK-032-AC1 | Partial | Partial | Some actual youth signing exists; exact25/35 capacity boundary matrix remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-032-AC2 | Partial | Open | Reserve eligibility code reused; full-main promotion and assistant cases remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-032-AC3 | Partial | Open | Club-change registration transition not enabled/proven. [Evidence](../qa/native-gui024-journey.md) |
| TASK-033-AC1 | Partial | Open | Friendly calendar subset works; fourth/league/cup paths not fully delivered. [Evidence](../qa/third-friendly020-http-independent-review.md) |
| TASK-033-AC2 | Partial | Open | Friendly server checks exist; competitive other-fixture/table update native path remains. [Evidence](../qa/third-friendly020-http-independent-review.md) |
| TASK-033-AC3 | Complete | Partial | Table source retained; server/board/native ranking/navigation equivalence remains. [Evidence](../qa/third-friendly020-http-independent-review.md) |
| TASK-034-AC1 | Partial | Partial | Cup renderer/rules retained; native attributable cup progression remains gated. [Evidence](../qa/evidence/bug002-fixed-candidate.json) |
| TASK-034-AC2 | Complete | Complete | Current movement regression verifies target16 sizes, unique membership and Euro/nonleague adjustments. [Evidence](../qa/evidence/bug002-fixed-candidate.json) |
| TASK-034-AC3 | Partial | Partial | Native finals/honours settlement/watch-simulate once-only path remains gated. [Evidence](../qa/evidence/bug002-fixed-candidate.json) |
| TASK-035-AC1 | Partial | Open | Labels/source client retained; no native qualification/draw proof. [Evidence](../qa/full-game-port-review.md) |
| TASK-035-AC2 | Partial | Open | Tie/group presentation retained; no actual native competitive tie matrix. [Evidence](../qa/full-game-port-review.md) |
| TASK-035-AC3 | Partial | Open | Scheduler source retained; full-season competition-completion native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-036-AC1 | Partial | Open | Scouting UI retained; native actions/funds integration not complete. [Evidence](../qa/full-game-port-review.md) |
| TASK-036-AC2 | Partial | Open | Transfer/list age and rivalry boundary native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-036-AC3 | Partial | Open | Free-agent27/28 boundaries and final submit revalidation remain unverified. [Evidence](../qa/full-game-port-review.md) |
| TASK-037-AC1 | Partial | Open | Bid UI retained; native purchase/bid command gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-037-AC2 | Partial | Open | Reservation/personal terms native transaction path gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-037-AC3 | Partial | Open | Attributable transfer replay/rollback/lost-response native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-038-AC1 | Partial | Open | Terms UI retained; native command/funds integration gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-038-AC2 | Partial | Open | Demand/refusal/agent boundary native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-038-AC3 | Partial | Open | Cancel/sign/cleanup atomic native transaction proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-039-AC1 | Partial | Partial | Pending offers survive browser stages; native sale/progression combinations remain. [Evidence](../qa/third-friendly020-client-independent-review.md) |
| TASK-039-AC2 | Partial | Open | Five-match/improved-offer/legacy cooldown native proof remains. [Evidence](../qa/third-friendly020-client-independent-review.md) |
| TASK-039-AC3 | Partial | Open | Native sale and market-cleanup command proof remains. [Evidence](../qa/third-friendly020-client-independent-review.md) |
| TASK-040-AC1 | Partial | Open | Shortlist client retained; native write/reload limit proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-040-AC2 | Partial | Open | Comparison UI retained; native full financial examples remain. [Evidence](../qa/full-game-port-review.md) |
| TASK-040-AC3 | Partial | Open | Forecast source retained; complete native cash/budget/compensation proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-041-AC1 | Partial | Partial | Actual countdown/expiry subset exists; full contracts table/midseason native proof remains. [Evidence](../qa/club-decisions-review.md) |
| TASK-041-AC2 | Complete | Complete | Actual explicit expired renewal/release and combined academy choices are integrated and verified, including rejection. [Evidence](../qa/club-decisions-review.md) |
| TASK-041-AC3 | Partial | Open | Paid release/insufficient-funds native compensation path remains gated. [Evidence](../qa/club-decisions-review.md) |
| TASK-042-AC1 | Partial | Partial | Finance components and weekly subset integrated; all market/talk commitment views remain. [Evidence](../qa/weekly-accounts-review.md) |
| TASK-042-AC2 | Partial | Partial | Actual renewal fee verified; transfer-budget/free-agent/full cash-limit matrix remains. [Evidence](../qa/weekly-accounts-review.md) |
| TASK-042-AC3 | Complete | Partial | Weekly balanced ledger/once-only effects verified; full wage ceiling/payroll/variance UI matrix remains. [Evidence](../qa/weekly-accounts-review.md) |
| TASK-043-AC1 | Partial | Open | Allocation native transaction path gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-043-AC2 | Partial | Open | Exact shortfall funding boundary native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-043-AC3 | Partial | Open | Overspend/listing/forced-sale seasonal native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-044-AC1 | Partial | Open | World opening state reused; migrated revaluation native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-044-AC2 | Partial | Open | Overdraft/monthly interest boundary native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-044-AC3 | Partial | Open | Embargo forced-sale/under18 native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-045-AC1 | Partial | Partial | Actual chairman/board subset seen; scheduled review/support detail matrix remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-045-AC2 | Partial | Open | Native dismissal/club-change persistence proof remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-045-AC3 | Partial | Open | Support interval/contribution native proof remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-046-AC1 | Partial | Open | Job/manager UI retained; native job command path remains gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-046-AC2 | Partial | Open | Preferences/unemployment native recovery priority proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-046-AC3 | Partial | Open | Cross-season/club reputation-history native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-047-AC1 | Partial | Open | Appointment recovery client retained; native apply/draft flow remains gated. [Evidence](../qa/native-decision018-client-review.md) |
| TASK-047-AC2 | Partial | Open | Stale appointment/changed-squad/native former-club protection remains. [Evidence](../qa/native-decision018-client-review.md) |
| TASK-047-AC3 | Complete | Partial | Combined choices, pending/reopen subset and timer guards pass; every offer/release/sign/retain installed-UI variant is not verified. [Evidence](../qa/native-decision018-client-review.md) |
| TASK-048-AC1 | Partial | Open | Native trial invitation and all age/count/term boundaries remain gated. [Evidence](../qa/native-gui024-journey.md) |
| TASK-048-AC2 | Partial | Partial | Actual retained/released/signed youth subset verified; all registration limits/dossier privacy remain. [Evidence](../qa/native-gui024-journey.md) |
| TASK-048-AC3 | Partial | Open | Development cap/reserve selection/youth capacity native proof remains. [Evidence](../qa/native-gui024-journey.md) |
| TASK-049-AC1 | Partial | Open | Prospect command and competitive-minute native path gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-049-AC2 | Partial | Open | Four-match review/edit/season progress native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-049-AC3 | Partial | Open | Plan transfer/club-change/season history native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-050-AC1 | Partial | Open | Full development/retirement native season flow gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-050-AC2 | Partial | Open | Summer-training native command/free-refresh proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-050-AC3 | Partial | Open | Retirement announcements/new-season fitness assessment native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-051-AC1 | Partial | Open | Infrastructure request native command path gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-051-AC2 | Partial | Open | Construction clock/home-opening native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-051-AC3 | Partial | Open | Project persistence/reservations/idempotency native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-052-AC1 | Partial | Open | Season settlement native command path gated. [Evidence](../qa/full-game-port-review.md) |
| TASK-052-AC2 | Partial | Open | Season review/roster fallback native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-052-AC3 | Partial | Open | Next summer/contract/plans/history migration native proof remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-053-AC1 | Open | Open | Apple store product/territory/distribution/account policy not frozen. [Evidence](decisions-and-risks.md) |
| TASK-053-AC2 | Open | Open | No configured Apple catalogue/localized prices. [Evidence](decisions-and-risks.md) |
| TASK-053-AC3 | Open | Open | No approved product restore/refund/web compatibility implementation. [Evidence](decisions-and-risks.md) |
| TASK-054-AC1 | Open | Open | No native StoreKit/server verified transaction delivery. [Evidence](decisions-and-risks.md) |
| TASK-054-AC2 | Open | Open | No Apple transaction restore/refund/revoke lifecycle. [Evidence](decisions-and-risks.md) |
| TASK-054-AC3 | Open | Open | No actual StoreKit environment/product receipt matrix. [Evidence](decisions-and-risks.md) |
| TASK-055-AC1 | Partial | Partial | Registration500/wallet works; StoreKit terms/pending/catalogue unavailable. [Evidence](../qa/apple014-signed-http-review.md) |
| TASK-055-AC2 | Partial | Open | Chairman native install flow not enabled. [Evidence](../qa/apple014-signed-http-review.md) |
| TASK-055-AC3 | Partial | Open | Chairman native atomic reusable install proof remains. [Evidence](../qa/apple014-signed-http-review.md) |
| TASK-056-AC1 | Partial | Partial | Copied manual/search exists; full Apple-specific lifecycle/store adaptation remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-056-AC2 | Partial | Partial | Guidance not fully aligned to unimplemented Apple purchase/deletion paths. [Evidence](../qa/full-game-port-review.md) |
| TASK-056-AC3 | Partial | Partial | Focus/search correction tested; full text/reduced/audio/style preference matrix remains. [Evidence](../qa/full-game-port-review.md) |
| TASK-057-AC1 | Partial | Partial | Only bounded views tested; full platform/accessibility/gallery matrix remains. [Evidence](../qa/native-gui024-independent-review.md) |
| TASK-057-AC2 | Partial | Partial | No complete geometry/timing/30fps/thermal three-match measurements. [Evidence](../qa/native-gui024-independent-review.md) |
| TASK-057-AC3 | Partial | Partial | Specific defects retested; complete inaccessible/clipped-action audit remains. [Evidence](../qa/native-gui024-independent-review.md) |
| TASK-058-AC1 | Partial | Open | No delivered20/50/100/200-season native measured proof. [Evidence](milestones.md) |
| TASK-058-AC2 | Partial | Open | No inherited three20-season native launch-gate proof. [Evidence](milestones.md) |
| TASK-058-AC3 | Partial | Open | Receipt corruption tests are not old-save/newest-corrupt migration proof. [Evidence](milestones.md) |
| TASK-059-AC1 | Partial | Partial | Security boundaries reviewed; old dependency advisories/privacy/lifecycle gaps remain. [Evidence](../qa/apple014b-vertical-review.md) |
| TASK-059-AC2 | Partial | Open | No complete backup restore/signing/outage/rollback operations drill. [Evidence](../qa/apple014b-vertical-review.md) |
| TASK-059-AC3 | Partial | Partial | Scoped original web compatibility/ownership checks pass; complete admin/invite audit regression remains. [Evidence](../qa/apple014b-vertical-review.md) |
| TASK-060-AC1 | Open | Open | No TestFlight/Mac beta/full-season/new-club candidate acceptance. [Evidence](milestones.md) |
| TASK-060-AC2 | Open | Open | No release submission/signing/products/privacy package. [Evidence](milestones.md) |
| TASK-060-AC3 | Partial | Partial | Bounded QA recommendations exist; full integrated release recommendation remains. [Evidence](milestones.md) |
| TASK-061-AC1 | Open | Open | No exact build launch/submission authorization granted. [Evidence](milestones.md) |
| TASK-061-AC2 | Open | Open | No release/cohort monitoring or expansion drill executed. [Evidence](milestones.md) |
| TASK-061-AC3 | Open | Open | No launch artifact/version observation; release remains pending. [Evidence](milestones.md) |

No criteria or task IDs are added or removed. Existing named source/provider/device limitations are retained. The [independent classification review](../qa/criterion-scorecard-independent-review.md) accepted these counts after three substantive downgrades.
