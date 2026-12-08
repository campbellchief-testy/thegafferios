# Delivery backlog — The Gaffer Apple game

**Current product override DEC-013:** native Sign in with Apple only; verified new app accounts are active automatically and receive500 load-game credits once from an atomic server ledger grant. No manual approval or app password flow; existing blocked/deleted identities and balances are preserved. See [Apple sign-in contract and dispatch](apple-sign-in-contract.md). Historical password/approval evidence is reusable infrastructure, not final Apple sign-in acceptance.


**Revision:** 1.0, 7 December 2026. Continuous-delivery checkpoint; original criteria independently reviewed, current bounded execution evidence recorded. The [structured register](backlog.json) generates this readable view. [Milestones](milestones.md) define gates; [assignments](assignments.md) define initial dispatch scope. No implementation task is accepted.

Each task owns one stable requirement and one base QA case. Criteria are identified as `TASK-nnn.AC1` etc.; QA case `TEST-nnn` must exercise every criterion, with boundary variants recorded as subcases. QA may add cases without changing promises. Source values/tables expressly linked in a criterion are part of that criterion, not a generic instruction to “match web.”

Primary owner is responsible for delivery and coordinating the other role when an API/UI task spans both. For backend feature tasks, delivery means verify/reuse existing authoritative services and implement only a demonstrated Apple gap, not rebuild the working web engine. All live-backend mutation tasks need the scoped follow-on assignment and isolated branch described in assignments.md. Dates/effort are deliberately unset until environment and spike evidence exists.

## TASK-001 — Freeze traceability and review acceptance criteria

**Requirement:** REQ-PLAN-001 · **Milestone:** M0 · **Primary owner:** Delivery manager  
**Dependencies:** None  
**Status:** In progress · **QA case:** TEST-001<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§1–3,12; [The_Gaffer_Agentic_Development_Team.md](../The_Gaffer_Agentic_Development_Team.md) §§3,6,8

Acceptance criteria:

1. **AC1:** Every current game and visual section and every manual subsection appears in requirements.md with requirement/task IDs; historical conflicting or deferred content has an explicit disposition.
2. **AC2:** QA records a planning review against this exact backlog revision; unresolved criteria defects are linked and corrected before affected implementation starts.
3. **AC3:** Implementation, device verification, QA acceptance and launch approval remain separate statuses; no task is marked Accepted without its required evidence.

**Verification/handoff:** independent document/traceability review. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Planning criteria/source coverage independently reviewed and committed at27cd7e2;  current runtime tasks stay unaccepted. Manager maintains following slice status/evidence. Whole-task acceptance remains open. Evidence: [qa-planning-review.md](qa-planning-review.md).

## TASK-002 — Establish source baseline and isolated delivery workspaces

**Requirement:** REQ-PLAN-002 · **Milestone:** M0 · **Primary owner:** Delivery manager  
**Dependencies:** TASK-001  
**Status:** In progress · **QA case:** TEST-002<br>
**Sources:** [The_Gaffer_Agentic_Development_Team.md](../The_Gaffer_Agentic_Development_Team.md) §4; [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) P0; §7

Acceptance criteria:

1. **AC1:** Record the exact iOS repo baseline and manifest hash, current untracked/dirty files and agreed integration revision before creating any developer checkout; preserve all existing documents.
2. **AC2:** Record unique branch/workspace ownership for iOS, backend inspection and QA; confirm target repository before every mutation and prevent concurrent edits to one working tree.
3. **AC3:** A clean checkout of the agreed baseline contains the spec and source reference; reviewed integration and rollback instructions are reproducible. No branch or baseline commit is claimed to exist until actually created.

**Verification/handoff:** repository inventory and clean-checkout reproduction. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Planning baseline committed27cd7e2;  isolated iOS/backend/QA branches/workspaces exist, scoped commits integrated. Locked clean builds verified; complete rollback/reproduction closure not claimed. Whole-task acceptance remains open. Evidence: [coordination.md](coordination.md), [clean-full-client-build.json](../qa/evidence/clean-full-client-build.json).

## TASK-003 — Define support matrix, environments and measured budgets

**Requirement:** REQ-PLAT-001 · **Milestone:** M0 · **Primary owner:** Delivery manager  
**Dependencies:** TASK-001  
**Status:** In progress · **QA case:** TEST-003<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §1; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§5,12; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N0.1,N0.3,N8.1

Acceptance criteria:

1. **AC1:** Record minimum/current OS and physical iPhone/iPad/Mac coverage, owner/access for each device, staging and signing accounts, and a gap for each unavailable resource; no invented device availability.
2. **AC2:** QA approves a runnable matrix covering widths 320/375/390/430/768/1024/1440 CSS px, both phone orientations, large text, reduced motion, VoiceOver and Mac keyboard/pointer; layout widths do not imply an OS support promise.
3. **AC3:** Record measurement procedures and pass/fail budgets before the shell decision: stable 30fps minimum-device target, exact tokens, proposed 2-logical-pixel static geometry tolerance and one-frame fixed-event scheduling tolerance; benchmark startup/memory/payload/API without claiming old targets measured.

**Verification/handoff:** matrix/measurement-protocol review; later device runs. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** XcodeBeta SDKs/directcompile and one foundation Mac project/runtime smoke confirmed; supportmatrix/signing/iOS runtime/physical devices/budgets remain open. Whole-task acceptance remains open. Evidence: [coordinator-native-mac-smoke.json](../qa/evidence/coordinator-native-mac-smoke.json), [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-004 — Inventory and agree Apple API/authority contracts

**Requirement:** REQ-API-001 · **Milestone:** M0 · **Primary owner:** Backend developer  
**Dependencies:** TASK-001  
**Status:** In progress · **QA case:** TEST-004<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§2,7,11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N1.3,N3.3; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§9.2.4,9.12

Acceptance criteria:

1. **AC1:** For every player command/read model, record actual captured route, request/response schema, validation/authorization/conflict/maintenance/timeout behavior and whether idempotency/outcome lookup exists or needs a scoped change; do not substitute hypothetical routes from the old web spec.
2. **AC2:** iOS and backend owners agree contract examples for auth, library/load/refresh, career versions, match reports, post-match accounts and live-management replay updates before dependent implementation.
3. **AC3:** Identify live-web gaps with proposed files/tests/compatibility impact; this initial assignment is inspection/contracts only and does not mutate or deploy the live web repo.

**Verification/handoff:** contract inventory review against captured OpenAPI/routes/services. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** 35-operation / 44-source-hash inventory and eight omitted contracts delivered; isolatedfab2691 typed nullable/map correction verified26 cases / 184 assertions plus 7 compiler cases. Match input drift actively being corrected separately; nativebridge/completecontract gates open. Follow-on actual MatchInput contract correction committed isolated backend 1dd1828: coordinator ran 56 tests / 757 assertions and 10 compiler cases; existing runtime paths unchanged. Native match submission remains unverified. Whole-task acceptance remains open. Evidence: [README.md](../contracts/README.md), [api-contracts-003-review.md](../qa/api-contracts-003-review.md).

## TASK-005 — Prepare deterministic parity and failure fixtures

**Requirement:** REQ-API-002 · **Milestone:** M0 · **Primary owner:** Backend developer  
**Dependencies:** TASK-004  
**Status:** In progress · **QA case:** TEST-005<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§4–11; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §12; [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) §§3–5

Acceptance criteria:

1. **AC1:** Provide versioned, non-production fixtures with source snapshot/seed/engine/report/action identities and expected score, ledger, career version and credit effects; no credentials or real user saves in evidence.
2. **AC2:** Fixture catalogue covers happy friendly, managed/opponent injury and used-up substitutions, each penalty miss type, goal celebration, old report, stale/unknown write, pending Club Decisions, transfer boundaries, European tie/groups and season rollover.
3. **AC3:** QA can reset and replay each fixture without altering the original web reference or sharing a mutable career between agents.

**Verification/handoff:** fixture-schema/assertion review and reproducible reset instructions. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** 14 reports (12 source-generated and 2 derived compatibility), deterministic regeneration/provenance independently reviewed. Real career/ledger/decision/failure fixtures remain pending. Whole-task acceptance remains open. Evidence: [expanded-fixture-review.md](../qa/expanded-fixture-review.md), [README.md](../contracts/README.md).

## TASK-006 — Implement green terminal primitives and screen states

**Requirement:** REQ-VIS-001 · **Milestone:** M1 · **Primary owner:** iOS developer  
**Dependencies:** TASK-002, TASK-003  
**Status:** In progress · **QA case:** TEST-006<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§1–4; [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §3

Acceptance criteria:

1. **AC1:** Computed game tokens equal all nine values in visual §2, with Courier New/monospace 15px/1.4 reference styling, square controls, numbered panel titles, gold Continue and visible gold focus; starter-theme black text never appears on green panels.
2. **AC2:** Save-room/Office/table/dossier/dialog examples match the specified composition at review widths; no clipped heading or page overflow, and loading/empty/error/pending/completed/stale states have labelled content.
3. **AC3:** Capture matched static reference/Apple images with identical content and logical viewport; document safe-area/font differences rather than masking missing elements.

**Verification/handoff:** component checks + matched images + keyboard/VoiceOver review. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Exact green source/foundation and full PlayerGame source port committed, 191 checks and build pass, narrow earlier-foundation browser subset observed. Full targetgallery/geometry/input matrix remains open. Whole-task acceptance remains open. Evidence: [first-foundation-review.md](../qa/first-foundation-review.md), [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-007 — Create portable navigation, storage and platform adapters

**Requirement:** REQ-PLAT-002 · **Milestone:** M1 · **Primary owner:** iOS developer  
**Dependencies:** TASK-002, TASK-004, TASK-006  
**Status:** In progress · **QA case:** TEST-007<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§1,3,11; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§5,11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N1.1,N1.2,N1.5

**Checkpoint025 bounded evidence:** [Actual pending-match process proof](../qa/pending-match021-http-proof.md) and [independent audit](../qa/pending-match021-actual-independent-review.md) pass6executables/3SIGKILL/same-intent receipt-gated recovery with499/no retry. Foundation/fresh authentication evidence does not close installed-app pending, Keychain-fault, device or full variant criteria.

Acceptance criteria:

1. **AC1:** Platform boundaries own credentials, ordinary preferences/cache, lifecycle, links and diagnostics; schema-versioned presentation state cannot become a source of scores, money or career authority.
2. **AC2:** All menu and modal routes restore safely; Back/Escape close/return without discarding accepted results, destructive actions have explicit confirmation, and all critical flows work without drag or hover.
3. **AC3:** Keyboard-open/orientation/safe-area tests keep Continue and modal actions reachable; dialogs restore focus; local cleanup removes user-specific data on account switch.

**Verification/handoff:** automated + integration; manual/device evidence where the criterion involves presentation or platform behavior. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Typed API transport with numeric-ID and explicit recovery lock corrected/verified; full source port is fail-closed/read-only. Native sessionbroker in progress, full lifecycle/route/securestorage behavior not accepted. Whole-task acceptance remains open. Evidence: [transport-review.md](../qa/transport-review.md), [full-game-port-review.md](../qa/full-game-port-review.md), [session-004-checkset.md](../qa/session-004-checkset.md).

## TASK-008 — Prove the real retro match in candidate Apple shells

**Requirement:** REQ-PLAT-003 · **Milestone:** M1 · **Primary owner:** iOS developer  
**Dependencies:** TASK-003, TASK-005, TASK-006, TASK-007  
**Status:** In progress · **QA case:** TEST-008<br>
**Sources:** [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) P2; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§6–12; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N2.1–N2.3

Acceptance criteria:

1. **AC1:** Run the same immutable report in a unified-shell candidate and fallback where required; show actual 22-player retro pitch, goal/net/celebration, each penalty outcome, sound, controls and reduced motion, not a boot-only or static mock.
2. **AC2:** Physical-device evidence records OS/build/settings, frame pacing across a full match and three consecutive matches, memory/thermal/audio/lifecycle behavior, VoiceOver and Mac keyboard/resize; unavailable hardware leaves its gate open.
3. **AC3:** From a clean checkout produce reproducible development builds and record secure-storage, purchase-bridge test feasibility, plugin ownership and signing constraints; no real purchase or release is implied.

**Verification/handoff:** candidate-build comparison + physical-device clips/metrics. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Actual renderer and minimal WebKit foundation Mac project built/ran by coordinator. Full source port built but its runtime/native checks are not inferred; iOS/device/candidatecomparison/purchase proof remain open. Whole-task acceptance remains open. Evidence: [coordinator-native-mac-smoke.json](../qa/evidence/coordinator-native-mac-smoke.json), [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-009 — Select shell and record architecture/remaining blockers

**Requirement:** REQ-PLAN-003 · **Milestone:** M1 · **Primary owner:** Delivery manager  
**Dependencies:** TASK-008  
**Status:** Planned · **QA case:** TEST-009<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §1; [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) P2; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N2.4

Acceptance criteria:

1. **AC1:** Publish a comparison using the recorded performance, lifecycle, accessibility, plugin/native-code burden and clean-build results, with explicit failures and missing evidence.
2. **AC2:** Select a reuse-first route only when its gates pass; a rewrite, dropped Apple target, changed promised game or material cost requires a product-owner decision rather than silent fallback.
3. **AC3:** Record chosen architecture, support matrix and remaining actions in DEC-002/DEC-003; current planning docs do not assert either decision is closed.

**Verification/handoff:** QA evidence review + decision record. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-010 — Implement verified Apple accounts, automatic activation and secure sessions

**Requirement:** REQ-API-003 · **Milestone:** M2 · **Primary owner:** Backend developer  
**Dependencies:** TASK-004, TASK-009  
**Status:** In progress · **QA case:** TEST-010<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N3.1,N8.2

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

Acceptance criteria:

1. **AC1:** Native registration/sign-in uses server-verified Sign in with Apple: validate trusted signature/key/algorithm, issuer, configured audience, time, one-use challenge/state/nonce and authorization code; bind a unique verified issuer/subject, never email. A genuinely new eligible app identity is active immediately without manual approval, with account/wallet and one authoritative +500 registration ledger grant committed atomically; no session before commit. Missing name/email or private relay is supported without fabricated profile/password. Existing banned/suspended/rejected/deleted identities cannot be reactivated/recreated; owner isolation covers careers, snapshots, wallet, orders and entitlements.
2. **AC2:** Reuse an agreed private native app-session/CSRF contract after Apple exchange; Keychain-backed app credentials and server-only Apple signing/refresh secrets never enter JS/logs/ordinary storage. Restore validates app identity and Apple credential state; expiry, suspension, revocation, deletion and account switch invalidate access and stale replies without clearing unresolved domain journals. Invalid/cancelled/unknown Apple authorization never fabricates login or automatically repeats an exchange.
3. **AC3:** Original web password/approval/CSRF behavior remains compatible. Duplicate/concurrent callback or fresh sign-in/reinstall/device change yields one account and one500 grant; grant/identity failure rolls back, existing balances are unchanged and no retroactive grant occurs. Tests cover replay/code reuse, wrong claims/nonce, email collision/no auto-link, unavailable verification, session rotation/revocation and500→499 ordinary-load/free-refresh invariants. Backend changes require a named isolated scope; controlled password/stub proofs are not actual Apple/provider/Keychain acceptance.

**Verification/handoff:** API/security tests + native Keychain/device verification. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Existing cookie/CSRF/native broker contract selected for bounded implementation; actual controlledLaravelHTTP43 checks passed and independently source/evidence reviewed. Native cookie/Keychain/bridge/production TLS/device-sessionmanagement remain open. Whole-task acceptance remains open. Evidence: [session-004-http-review.md](../qa/session-004-http-review.md), [session-004-checkset.md](../qa/session-004-checkset.md).

## TASK-011 — Deliver native Sign in with Apple and account lifecycle

**Requirement:** REQ-PLAT-004 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-007, TASK-010  
**Status:** In progress · **QA case:** TEST-011<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N3.2,N7.1

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

Acceptance criteria:

1. **AC1:** The shipped app uses native AuthenticationServices Sign in with Apple with supported system button/presentation on iPhone/iPad/Mac; no app email/password signup, invitation, approval wait, email-verification or password-reset detour. A new server-verified eligible account reaches its owned library immediately with fresh authoritative500-credit wallet; returning account keeps its balance. Nonce/state are native-bound, cancellation before exchange creates no account/session/credits; failed/replayed authorization creates no grant, late callbacks cannot hydrate a different account and an unknown dispatched exchange stays explicitly unresolved and codes/tokens never enter WebKit.
2. **AC2:** Restore, sign-out, Apple credential revoked/notFound/account-change, in-app account deletion initiation/confirmation/status, privacy/data-export access and supported incoming links have explicit safe outcomes. Server Apple token revocation and app-session invalidation are verified; deletion is not stalled indefinitely by a remote revoke failure, deleted subjects cannot silently resurrect or repeat the grant. Unknown/malicious/expired/replayed links cannot execute a command; any retained browser fallback is account-safe.
3. **AC3:** Actual current-target Keychain/process-relaunch and native Apple authorization evidence verifies account/epoch transitions, no prior career/entitlement cache or stale callback hydration, no secret-bearing link/token logging, and correct handling of relay/absent email/name without email-based linking. Original web flows stay intact; historical password fixture or policy mocks do not close the Apple/device/Keychain gates.

**Verification/handoff:** integration link/account matrix + device routing checks. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-012 — Handle versions, maintenance and API compatibility

**Requirement:** REQ-API-004 · **Milestone:** M2 · **Primary owner:** Backend developer  
**Dependencies:** TASK-004, TASK-009  
**Status:** Planned · **QA case:** TEST-012<br>
**Sources:** [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N1.3,N3.3; [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§2,11

Acceptance criteria:

1. **AC1:** Native requests identify platform/client version under an agreed contract; minimum/recommended-version, maintenance and feature-disabled responses have deterministic test fixtures.
2. **AC2:** Stale expected career versions reject without partial mutation and return enough safe information for refresh; older supported app contracts remain compatible across a test deployment.
3. **AC3:** iOS displays actionable maintenance/update/conflict states without losing accepted results or retrying an unconfirmed mutation.

**Verification/handoff:** contract/compatibility integration matrix. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-013 — Enforce single-command and unknown-outcome recovery

**Requirement:** REQ-API-005 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-007, TASK-010, TASK-012  
**Status:** In progress · **QA case:** TEST-013<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§3,5,11; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §11; [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) §5

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

**Checkpoint025 bounded evidence:** [Actual pending-match process proof](../qa/pending-match021-http-proof.md) and [independent audit](../qa/pending-match021-actual-independent-review.md) pass6executables/3SIGKILL/same-intent receipt-gated recovery with499/no retry. Foundation/fresh authentication evidence does not close installed-app pending, Keychain-fault, device or full variant criteria.

**Checkpoint026 bounded evidence:** Third [HTTP](../qa/third-friendly020-http-independent-review.md), [native actual-fixture](../qa/third-friendly020-native-independent-review.md) and [client browser/fixture](../qa/third-friendly020-client-independent-review.md) independent QA are committed on609d5fb. Real third-native network and watched UI are distinct next gates; no whole-task/device/provider acceptance.

Acceptance criteria:

1. **AC1:** Repeated taps and retries cannot duplicate match settlement, transfer/contract/finance/training changes, debit or entitlement; controls show operation-specific pending/completed feedback.
2. **AC2:** Inject a lost response after server commit: further mutations block, Refresh Saved Career reads the authoritative saved version without resubmitting the prior action or consuming a load credit, and the UI reconciles the actual result.
3. **AC3:** Inject failure before commit and stale conflict: no partial squad/ledger/version advance; a deliberate retry is permitted only after outcome reconciliation. Cancelled/timeout requests never imply rollback of a server commit.

**Verification/handoff:** fault-injection API + app integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** 43 transport fault tests (89 combined attransportcommit) verify explicit recoverylock; freeGET alone doesnot acknowledge unknown command. All careerwrites remain disabled; realledger/command/processdeath reconciliation not proved. Whole-task acceptance remains open. Evidence: [transport-review.md](../qa/transport-review.md), [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-014 — Deliver private save library and credit-correct saves

**Requirement:** REQ-COM-001 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-010, TASK-013  
**Status:** In progress · **QA case:** TEST-014<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Starting and Saving; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §16.1 (current precedence applies)

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

Acceptance criteria:

1. **AC1:** List/create/load/delete only owned careers; deletion needs in-app confirmation and never exposes another account's identifiers; last saved/play time and failure/retry states are visible.
2. **AC2:** New eligible Apple app registration receives500 load-game credits once through the server account/wallet/grant transaction; no purchase is needed to begin, existing balances are not reset and no implicit retroactive grant applies. Fresh new wallet is500; first successful ordinary limited load is499, unless unlimited applies. Zero-credit/unlimited cases follow current services; autosave/manual save/free saved-state refresh/training do not consume load credits.
3. **AC3:** Duplicate/concurrent registration callbacks, returning sign-in/reinstall/device change and failed grant cannot multiply or partially commit the500 allocation. Failed/duplicate/unknown loads do not double-debit; use attributable operation receipts rather than balance inference. Corrupted/newest or migrated-save fixtures retain supported recovery and schema/data version rather than overwriting a good save.

**Verification/handoff:** ledger assertions + save/recovery integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-015 — Create careers using the complete current football world

**Requirement:** REQ-GAME-001 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-005, TASK-014  
**Status:** Planned · **QA case:** TEST-015<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §4; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Starting a career; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§3,16.4

Acceptance criteria:

1. **AC1:** Quick Start deterministically chooses a Premier club; Choose Club exposes only playable England/Europe divisions including Euro Super League, with names and reputation, not internal IDs.
2. **AC2:** New state starts Season 1 Week 1 with current imported identities, squads, seed/data versions, managers/chairmen, club strips, opening budgets and four friendlies; no independent iOS world generation changes these values.
3. **AC3:** Initial world has exactly16 clubs in each of Premier League, Championship, League One, League Two and Euro Super League (80 playable), matching captured next-world-v1.json/WorldFactory. Current SeasonMovement/SeasonEngine, not historical20/24 counts, control movement; non-playable countries do not become new leagues and world resources remain checksum/version bound.

**Verification/handoff:** fixed-seed API/read-model fixtures + creation journey. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-016 — Deliver Office and exact Continue routing

**Requirement:** REQ-GAME-002 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-013, TASK-015  
**Status:** Planned · **QA case:** TEST-016<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§3,5; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) The Manager's Office

Acceptance criteria:

1. **AC1:** Office shows next fixture/action, tactical/formation/team-value summary, unit labels, cash/available transfers/overdraft and job/retirement inbox context.
2. **AC2:** With competing fixture queues, Continue prioritizes explicit job offer, unemployed approach, unemployed week, incoming transfers, combined renewals/academy reviews, personal talks, summer training then fixture; each fixture case names destination before acting.
3. **AC3:** Employed unsolicited approaches do not interrupt Continue; no decision timer silently accepts offers/renewals/trialist choices, and navigation cannot issue conflicting commands while saving.

**Verification/handoff:** table-driven routing cases + integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-017 — Deliver squad dossiers and protected qualitative knowledge

**Requirement:** REQ-GAME-003 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-015, TASK-006  
**Status:** Planned · **QA case:** TEST-017<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §6; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Players and Ratings; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§6.3–6.4,16.3,16.5,16.7

Acceptance criteria:

1. **AC1:** Ability/skill words use exactly None/Terrible/Bad/Not bad/Good/Very good/Excellent/Superb/Supremo/Ace; suitability uses Natural/Accomplished/Competent/Makeshift/Unsuitable; no raw ratings/potential/IDs/protected flags appear in visible or accessible copy.
2. **AC2:** Squad/dossier shows position, age, transfer value, fitness/injury/suspension, confidence/form, contract and full named skill bars, including specialist penalty/free-kick/keeper skills; broad/exact filters and canonical position/name ordering work.
3. **AC3:** Reopening a profile does not reroll assessment; current confidence and elite valuation fixtures yield the same saved assessment/value across web and Apple, and missing display names use public fallback wording rather than Club {id}.

**Verification/handoff:** read-model/snapshot assertions + dossier accessibility. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-018 — Deliver exact-slot XI/bench selection on touch and pointer

**Requirement:** REQ-GAME-004 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-017, TASK-007  
**Status:** Planned · **QA case:** TEST-018<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §6; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§4–5; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Building the eleven

Acceptance criteria:

1. **AC1:** Player-then-shirt and shirt-then-player produce the same assignment; selection guide/fit text and Cancel Selection reflect state; bench assignment remains player-first; opening Details alone never changes XI.
2. **AC2:** Pointer drag swaps exact shirt/bench slots; non-drag keyboard/touch alternatives give the same result; starter and bench never duplicate; eleven distinct available starters/GK constraints block invalid kick-off with named cause.
3. **AC3:** Five bench places exist; empty bench/severe non-GK mismatches yield advice rather than blocking an otherwise valid XI; injured/suspended/reserve players are excluded and assigned role labels remain visible.

**Verification/handoff:** interaction matrix + lineup validation fixtures. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-019 — Preserve formations, seven tactics and deterministic coherence

**Requirement:** REQ-GAME-005 · **Milestone:** M2 · **Primary owner:** Backend developer  
**Dependencies:** TASK-004, TASK-018  
**Status:** Planned · **QA case:** TEST-019<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§6–7; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Formations and tactics; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §5.4

Acceptance criteria:

1. **AC1:** Every captured FormationName ID/slot is retained, including all CF/DM/AM/diamond/winger and back-five variants; paired ST/CF and CM↔AM/DM suitability follows source without changing natural position.
2. **AC2:** Team instructions preserve all seven paired keys and personal inherit/override values; confirmed submission matches UI and does not expose hidden numeric modifiers.
3. **AC3:** Identical seed/input reproduces the tactical profile/result; passive 3-4-3 versus supported sample, lone-CF long service, incompatible line/press/offside and back-five cases retain current deterministic coherence effects; no independent iOS simulation.

**Verification/handoff:** shared fixed-seed domain tests + submitted-contract comparison. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-020 — Deliver assistant selection explanations and durable drafts

**Requirement:** REQ-GAME-006 · **Milestone:** M2 · **Primary owner:** iOS developer  
**Dependencies:** TASK-018, TASK-019  
**Status:** Planned · **QA case:** TEST-020<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §6; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Assistant Team Advice; Formations and tactics

Acceptance criteria:

1. **AC1:** Assistant selects eleven unique eligible starters plus balanced five-player cover including keeper where available, weighing actual current fitness/role/skill logic; player can edit any choice.
2. **AC2:** Why the Assistant Chose This XI shows role/fitness/skill with strongest alternatives and warnings for readiness/confidence/overconfidence; advice is not presented as guaranteed truth.
3. **AC3:** Save Draft restores formation, XI/bench as supported, seven instructions and personal overrides on the intended career/device; account/career switch cannot leak another draft.

**Verification/handoff:** assistant fixtures + save/reopen interaction. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-021 — Integrate authoritative match submission and report contract

**Requirement:** REQ-API-006 · **Milestone:** M2 · **Primary owner:** Backend developer  
**Dependencies:** TASK-013, TASK-019  
**Status:** In progress · **QA case:** TEST-021<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §7; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N6.1; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) The match viewer

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

**Checkpoint025 bounded evidence:** [Actual pending-match process proof](../qa/pending-match021-http-proof.md) and [independent audit](../qa/pending-match021-actual-independent-review.md) pass6executables/3SIGKILL/same-intent receipt-gated recovery with499/no retry. Foundation/fresh authentication evidence does not close installed-app pending, Keychain-fault, device or full variant criteria.

**Checkpoint026 bounded evidence:** Third [HTTP](../qa/third-friendly020-http-independent-review.md), [native actual-fixture](../qa/third-friendly020-native-independent-review.md) and [client browser/fixture](../qa/third-friendly020-client-independent-review.md) independent QA are committed on609d5fb. Real third-native network and watched UI are distinct next gates; no whole-task/device/provider acceptance.

Acceptance criteria:

1. **AC1:** Same seed/version/pre-match command yields the same result and final seed for Full Text and Instant; outcome is committed before replay and cannot be supplied by client.
2. **AC2:** Report/event/frame schema retains stable action/player identities, packed/unpacked frames, resolved kits/stadium, timeline/statistics, ordinary score and separate shootout score; accepted goal events reconcile to ordinary score.
3. **AC3:** Old reports without newer frame/identity fields use readable deterministic fallback; malformed/unowned/stale fixture commands fail without settlement. Contract fixtures include both new/old versions.

**Verification/handoff:** API/golden report and authority tests. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Actualengine/report/publicprojection exercised by14fixtures; real PlayMatchInput schema drift currently isolatedfix. No native submission or real saved-career / credit / settlement equivalence acceptance. Follow-on actual MatchInput contract correction committed isolated backend 1dd1828: coordinator ran 56 tests / 757 assertions and 10 compiler cases; existing runtime paths unchanged. Native match submission remains unverified. Whole-task acceptance remains open. Evidence: [expanded-fixture-review.md](../qa/expanded-fixture-review.md), [native-gaps.md](../contracts/native-gaps.md).

## TASK-022 — Deliver pitch, stadium variants and whole/follow cameras

**Requirement:** REQ-VIS-002 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-008, TASK-021  
**Status:** In progress · **QA case:** TEST-022<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §6; [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §7

Acceptance criteria:

1. **AC1:** Day/night small/medium/large stadiums use report capacity/variant and stable 1–3 fallback; gold frame, stands/crowds/roofs/aisles/lights, markings/nets and specified turf colours/insets match visual §6.
2. **AC2:** Whole camera defaults on; Follow uses 1.35 scale/current translation without losing action/ball readability; 22 players are represented whenever framing permits and no camera command changes result.
3. **AC3:** Phone height/safe-area overrides avoid a forced 510px overflow; matched images show each stadium/day/night/camera case and document necessary native geometry differences.

**Verification/handoff:** matched gallery + device orientation/resize. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Copiedreal renderer and14fixtures prepare all stadiums/day/night/variants, plus attributed earlierMacreplay smoke; full newclient camera/layout/devicegallery remains open. Whole-task acceptance remains open. Evidence: [expanded-fixture-review.md](../qa/expanded-fixture-review.md), [coordinator-native-mac-smoke.json](../qa/evidence/coordinator-native-mac-smoke.json).

## TASK-023 — Deliver retro footballers, curated kits and Classic option

**Requirement:** REQ-VIS-003 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-022  
**Status:** In progress · **QA case:** TEST-023<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §7

Acceptance criteria:

1. **AC1:** Retro is default and Classic preference remains available; reference 30×38 wrapper, 20×29 figure, seven-pixel head, block limbs/boots/shadow, facing/depth/anchor and <=520px 0.78 scale remain recognizable in matched captures.
2. **AC2:** Kits follow captured ClubColourResolver/report data for home/away/third/goalkeeper/shorts and all eleven patterns; away clash/fallback and renamed-club source identity are preserved without client re-resolution.
3. **AC3:** Active/receiving rings differ; deterministic skin/hair/variant and current role/surname labeling remain stable through the same report; accessible player context stays readable.

**Verification/handoff:** kit/data assertions + sprite gallery. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Originalsprites/styles and explicitclash fixtures preserved and checked; complete patterns/identity / gallery / native input criteria remain open. Whole-task acceptance remains open. Evidence: [expanded-fixture-review.md](../qa/expanded-fixture-review.md), [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-024 — Deliver frame identity, movement and exact action pacing

**Requirement:** REQ-VIS-004 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-021, TASK-023  
**Status:** In progress · **QA case:** TEST-024<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§8–9 (all timing tables); [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §7

Acceptance criteria:

1. **AC1:** Packed/unpacked frame interpolation and legacy fallback keep ball flight/height and player identities coherent; a substituted outgoing player is never forced onto incoming frames and outcome reveal does not precede its action.
2. **AC2:** Sprite cycles equal visual §8 table (run 240ms, ready 360, kick 300, tackle 320, celebrate 380, keeper dive 360/catch 420/beaten 520/celebrate 360) with stated stepped phases.
3. **AC3:** Action timing equals ordered visual §9 table: scoring/open-play penalty 4200ms or 2000 reduced, movement-wait 3200/2000, other critical 2000, routine 2000/speed or 120 reduced/Max. Fixed highlights are independent of speed; reveal scheduling meets agreed one-frame tolerance.

**Verification/handoff:** clock-controlled playback tests + captured motion/timing. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Capturedrenderer regression/source / frame checks run and code reused; exact observed timing/clips/identity behavior across native targets remain unaccepted. Whole-task acceptance remains open. Evidence: [first-foundation-review.md](../qa/first-foundation-review.md), [expanded-fixture-review.md](../qa/expanded-fixture-review.md).

## TASK-025 — Deliver goal announcement, net ripple and celebrations

**Requirement:** REQ-VIS-005 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-024  
**Status:** In progress · **QA case:** TEST-025<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §9 goals; §12

Acceptance criteria:

1. **AC1:** Goal sequence shows build-up/shot before accepted-score reveal, retro GOAL announcement, net reaction and cutaway before restart/period end; score increments exactly once through pause/filter/resume.
2. **AC2:** Cutaway uses matching scorer/teammate kits and close stand/crowd/lights; action ID deterministically selects knee-slide/jump-turn/arms-up-run/pile-on and direction.
3. **AC3:** Correct scorer leads up to five outfield participants where available; keeper is excluded from outfield grouping; reduced motion retains labelled result without flashes/decorative motion.

**Verification/handoff:** goal fixtures + deterministic selection tests + clips. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Real goal/celebration events and source components retained in replay fixtures; exact sequence/reveal/clip/native accessibility criteria not all executed. Whole-task acceptance remains open. Evidence: [expanded-fixture-review.md](../qa/expanded-fixture-review.md), [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-026 — Deliver penalties and separate shootout resolution

**Requirement:** REQ-VIS-006 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-024  
**Status:** In progress · **QA case:** TEST-026<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §9 penalties; [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §7

Acceptance criteria:

1. **AC1:** Front-goal cutaway retains spot/net/taker/keeper/lifted ball; run-up ends .40, flight spans .40–.68 and keeper dive starts .46 over .20 progress, matching captured source staging.
2. **AC2:** Scored/saved/wide/over/crossbar fixtures show distinct ball/keeper/result reveal and correct label, with no early final-score leak; normal and reduced timings follow TASK-024.
3. **AC3:** Shootout kicks and tie resolution display separately from normal/extra-time goals; replay, speed or resume cannot append a kick twice.

**Verification/handoff:** all penalty outcome fixtures + clips/score assertions. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Real penalty variants/shootout fixtures and score invariants independently checked; actual full client/native cutaway/timing evidence remains open. Whole-task acceptance remains open. Evidence: [expanded-fixture-review.md](../qa/expanded-fixture-review.md).

## TASK-027 — Deliver preview, teamsheets and complete playback controls

**Requirement:** REQ-GAME-007 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-016, TASK-020, TASK-024  
**Status:** In progress · **QA case:** TEST-027<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §5; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§9–10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Match preview; The match viewer

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

**Checkpoint026 bounded evidence:** Third [HTTP](../qa/third-friendly020-http-independent-review.md), [native actual-fixture](../qa/third-friendly020-native-independent-review.md) and [client browser/fixture](../qa/third-friendly020-client-independent-review.md) independent QA are committed on609d5fb. Real third-native network and watched UI are distinct next gates; no whole-task/device/provider acceptance.

Acceptance criteria:

1. **AC1:** Preview newspaper shows teams/form/expectation/fractional odds as assessment; Full Text displays confirmed XI/roles/qualitative ratings and competition/stage before explicit Start Match; Instant skips replay only by choice.
2. **AC2:** Play/Pause, 2×, 3×, Max(16), All/Promising/Major/Critical, Whole/Follow, Retro/Classic and text-only paths preserve event order/result and required decisions; no 0.5×/4× control is added solely from old spec.
3. **AC3:** Score/minute/controls stay in mobile bottom strip while scrolling, Return to Match appears for panels, club navigation stays locked, commentary/semantic text remains complete without announcing each frame.

**Verification/handoff:** playback/control matrix + VoiceOver/touch checks. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Full source pre-match/viewer/control code ported behind read-only boundary; actual confirmed-career/teamsheet/start/native control path remains unverified. Whole-task acceptance remains open. Evidence: [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-028 — Deliver batch-semantic live changes and injury decisions

**Requirement:** REQ-GAME-008 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-019, TASK-021, TASK-027  
**Status:** Planned · **QA case:** TEST-028<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §7; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §11; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) The match viewer; Substitutions

Acceptance criteria:

1. **AC1:** Opening tactics/substitutions pauses; formation, all seven tactics and active-role swaps update replay/managed saved state using current contract, with honest text that neither generated past nor future result is rerolled.
2. **AC2:** Managed injury pauses and identifies outgoing injured player; opponent injury stays commentary-only; after three changes notify and expose tactical reorganization; fourth substitution is rejected and only named bench players enter.
3. **AC3:** Match has at most three injury events; interrupted managed decision remains pending after return; close/resume respects pre-panel playback state without duplicate command/reveal.

**Verification/handoff:** managed/opponent/exhausted-sub fixtures + fault interruption. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-029 — Deliver sound, lifecycle checkpoints and preferences

**Requirement:** REQ-PLAT-005 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-013, TASK-025, TASK-026, TASK-028  
**Status:** Planned · **QA case:** TEST-029<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§10–11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N6.1,N6.3–N6.4

Acceptance criteria:

1. **AC1:** Effects/Crowd/Music start off and toggle independently, using source-original synth/crowd/chiptune behavior; mute/background/audio interruption/route change stop sound without overlapping contexts across three matches.
2. **AC2:** Background/lock/process-death recovery retains coherent report/cursor/reveal/progress/panel as supported by agreed checkpoint contract and reconciles unknown writes before further mutations; no resubmit/duplicate goal/ledger settlement.
3. **AC3:** Persist deliberately documented preferences for speed/camera/filter/text-only/style/audio/large text/reduced motion; reduced mode removes sprite/crowd/camera decorative motion and rapid flashing while preserving readable event results.

**Verification/handoff:** physical-device interruption/audio suite + checkpoint assertions. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-030 — Deliver compact full-time summaries and safe Continue

**Requirement:** REQ-GAME-009 · **Milestone:** M3 · **Primary owner:** iOS developer  
**Dependencies:** TASK-013, TASK-021, TASK-027, TASK-028  
**Status:** In progress · **QA case:** TEST-030<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §5; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§4,10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Full time

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

**Checkpoint026 bounded evidence:** Third [HTTP](../qa/third-friendly020-http-independent-review.md), [native actual-fixture](../qa/third-friendly020-native-independent-review.md) and [client browser/fixture](../qa/third-friendly020-client-independent-review.md) independent QA are committed on609d5fb. Real third-native network and watched UI are distinct next gates; no whole-task/device/provider acceptance.

Acceptance criteria:

1. **AC1:** Routine Full Text and Instant show Full Time/Instant Result respectively with newspaper expanded and statistics/ratings/assistant/relevant standings optional; pale text/gold score remain readable.
2. **AC2:** One Continue performs real weekly account settlement exactly once. For the first journey, reuse/integrate actual expired-contract renewal/release and academy offer/release/retain handlers on the combined Club Decisions screen, preserve pending/rejected cases, and require explicit resolution before Office; a route or placeholder is insufficient. Later TASK-041/TASK-047 extend full contracts/appointments coverage.
3. **AC3:** Assistant stays in Report and transfers in Finance. Season1/Week1 stays on first-friendly reports, Office advances afterward. Final/neutral/season branches retain separate guided flow and eligible15-second timer without autoaccepting decisions or skipping watched playback.

**Verification/handoff:** routine/final/season branch + duplicate-Continue integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-031 — Verify the first complete saved-career journey

**Requirement:** REQ-PLAN-004 · **Milestone:** M3 · **Primary owner:** QA engineer  
**Dependencies:** TASK-011, TASK-014, TASK-015, TASK-016, TASK-017, TASK-018, TASK-020, TASK-021, TASK-022, TASK-023, TASK-024, TASK-025, TASK-026, TASK-027, TASK-028, TASK-029, TASK-030  
**Status:** In progress · **QA case:** TEST-031<br>
**Sources:** [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) P3/P4/P7; §§3–5; [The_Gaffer_Agentic_Development_Team.md](../The_Gaffer_Agentic_Development_Team.md) §§5–6

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

**Checkpoint025 bounded evidence:** [Actual pending-match process proof](../qa/pending-match021-http-proof.md) and [independent audit](../qa/pending-match021-actual-independent-review.md) pass6executables/3SIGKILL/same-intent receipt-gated recovery with499/no retry. Foundation/fresh authentication evidence does not close installed-app pending, Keychain-fault, device or full variant criteria.

**Checkpoint026 bounded evidence:** Third [HTTP](../qa/third-friendly020-http-independent-review.md), [native actual-fixture](../qa/third-friendly020-native-independent-review.md) and [client browser/fixture](../qa/third-friendly020-client-independent-review.md) independent QA are committed on609d5fb. Real third-native network and watched UI are distinct next gates; no whole-task/device/provider acceptance.

Acceptance criteria:

1. **AC1:** Execute JOURNEY-001 happy path and its required decision/unknown-outcome variants from first-journey-and-qa.md against the exact integrated revision; record each TEST-001–TEST-030 criterion result relevant to the journey.
2. **AC2:** Complete on the agreed iPhone/iPad/Mac matrix with matched imagery/motion, VoiceOver/keyboard alternatives and real device interruption evidence; no mocked app/API substitute counts as integrated closure.
3. **AC3:** QA issues pass/fail/blocked with defect/evidence IDs; delivery manager can accept the milestone only after all blocking criteria pass. Current planning review is not this runtime acceptance.

**Verification/handoff:** independent end-to-end/device verification. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-032 — Deliver main/reserve registration and capacity transitions

**Requirement:** REQ-GAME-010 · **Milestone:** M4 · **Primary owner:** iOS developer  
**Dependencies:** TASK-017, TASK-018, TASK-031  
**Status:** Planned · **QA case:** TEST-032<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §6; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Main and reserve squads

Acceptance criteria:

1. **AC1:** 25 main and 35 total contracted limits hold at boundary; a signing at main=25 joins reserves, total=35 blocks another contracted signing, and trialists do not consume contracted slots until signed.
2. **AC2:** Reserve players are unavailable to manual XI/bench, saved selections and assistant; promoting to a full main squad is handled explicitly without exceeding capacity.
3. **AC3:** Leaving/dismissal restores old-club reserves to normal AI main squad once; moving squads preserves contracts/player identity and refreshes selection eligibility.

**Verification/handoff:** capacity boundary API + app interaction. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-033 — Deliver calendar, friendly and authoritative league views

**Requirement:** REQ-GAME-011 · **Milestone:** M4 · **Primary owner:** iOS developer  
**Dependencies:** TASK-015, TASK-030  
**Status:** In progress · **QA case:** TEST-033<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §4; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) League football; Pre-season; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§3,16.10

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

**Checkpoint026 bounded evidence:** Third [HTTP](../qa/third-friendly020-http-independent-review.md), [native actual-fixture](../qa/third-friendly020-native-independent-review.md) and [client browser/fixture](../qa/third-friendly020-client-independent-review.md) independent QA are committed on609d5fb. Real third-native network and watched UI are distinct next gates; no whole-task/device/provider acceptance.

Acceptance criteria:

1. **AC1:** Chronological fixture view starts with four friendlies then actual managed fixtures; reserved cup slots state Bye/Draw pending/Eliminated as appropriate and do not list unrelated ties as club fixtures.
2. **AC2:** Friendly resolution changes readiness/form/confidence/injury as allowed but neither table nor unrelated league fixtures; competitive matchday resolves other league fixtures before authoritative table/board display.
3. **AC3:** Tables default to managed division, rank points/GD/GF/stable name exactly as server and remain identical in board/report views; fixture navigation never advances calendar.

**Verification/handoff:** calendar/table fixtures + integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-034 — Deliver domestic cups, playoffs and honours

**Requirement:** REQ-GAME-012 · **Milestone:** M4 · **Primary owner:** Backend developer  
**Dependencies:** TASK-021, TASK-033  
**Status:** In progress · **QA case:** TEST-034<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §4; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Cup football; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§3.1–3.2,16.10

Acceptance criteria:

1. **AC1:** FA/League Cup retain initial and progressive draws, named Quarter-finals/Semi-finals/Final, single ties/no replays, ET/penalties and neutral finals on source dates 15 May/1 March.
2. **AC2:** For a16-club-per-division fixture with no Euro exchange, source movement swaps bottom3 from each of Premier/Championship/LeagueOne with top2 plus 3rd–6th play-off winner from Championship/LeagueOne/LeagueTwo; LeagueTwo swaps bottom1 with one seeded English non-league club. Additional fixtures with English Euro promotion/relegation match current SeasonMovement count adjustments and retain target sizes/valid unique membership. Historical20/24 and different EFL movement counts are superseded by DEC-012.
3. **AC3:** Final win updates holder, club honours, manager trophies/reputation exactly once across reload and settlement; other-club finals allow Watch/Simulate, simulation advances directly and watched replay persists until Continue.

**Verification/handoff:** competition boundary/golden + final flow tests. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** DEC012 corrects captured16-club world; isolatedBUG002fix67c6370 independently passes23 cases / 2112 assertions and boundary probes. Othercup/playoff/actualseason/native criteria remain open; original web checkout unchanged. Whole-task acceptance remains open. Evidence: [defects.md](../qa/defects.md), [bug002-fixed-candidate.json](../qa/evidence/bug002-fixed-candidate.json).

## TASK-035 — Deliver European legs, groups, draws and progression

**Requirement:** REQ-GAME-013 · **Milestone:** M4 · **Primary owner:** Backend developer  
**Dependencies:** TASK-021, TASK-033  
**Status:** Planned · **QA case:** TEST-035<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §4; [EUROPEAN_COMPETITIONS_SPEC.md](../reference/web-2026-12-07/docs/euro/EUROPEAN_COMPETITIONS_SPEC.md) §§1–10 (implementation precedence); [EuropeanCompetitionScheduler.php](../reference/web-2026-12-07/web/backend/app/Domain/Football/EuropeanCompetitionScheduler.php) current schedule/qualification

Acceptance criteria:

1. **AC1:** European Cup/Cup Winners' Cup/UEFA Cup and Euro Super League show current public labels, source entrant/holder qualification and seed/season/round reproducible draws; legacy modern-renaming proposals do not leak into UI.
2. **AC2:** Leg scores/aggregate/away goals/ET/penalties and European Cup group standings/final resolve using captured scheduler/TwoLegTie behavior with concrete tie/group fixtures; unknown legacy details are not invented as new rules.
3. **AC3:** Current reserved dates/group/neutral final paths reconcile to scheduler including European Cup final 13 March; whole season does not settle until all required competition completion checks pass.

**Verification/handoff:** two-leg/group/qualification/schedule golden fixtures. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-036 — Deliver scouting, listed/free-agent filtering and eligibility

**Requirement:** REQ-GAME-014 · **Milestone:** M5 · **Primary owner:** iOS developer  
**Dependencies:** TASK-017, TASK-032  
**Status:** Planned · **QA case:** TEST-036<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §8; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Finding players; Bids and sales; Contract negotiations

Acceptance criteria:

1. **AC1:** Scouting/Listed/Free Agents share dossier identity, broad/exact filters and canonical position order; available transfer/wage funds and pending commitments appear before action.
2. **AC2:** Age 17 versus 18 transfer/list/incoming boundaries are enforced in UI and server; hard rival refusal and direct-competition restrictions are distinguished from negotiable reputation concerns and same-division-only cases.
3. **AC3:** Free agent age27 stronger-than-best refuses talks; equal-to-best at27 and age28 stronger cases do not trigger that restriction; financial/reputation tests still apply and preview conditions revalidate on submission.

**Verification/handoff:** boundary restriction API + app dossiers. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-037 — Deliver bids, reservations and acceptance-to-contract flow

**Requirement:** REQ-GAME-015 · **Milestone:** M5 · **Primary owner:** Backend developer  
**Dependencies:** TASK-013, TASK-036  
**Status:** Planned · **QA case:** TEST-037<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §8; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Bids and sales; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §5.6

Acceptance criteria:

1. **AC1:** Accessible bid slider offers chosen amount with numeric accessible output; exactly 175% valuation is allowed subject to normal rules and above cap rejected for both player and AI bids.
2. **AC2:** Accepted club bid reserves appropriate funds and opens personal terms without premature registration; rejected/pending/cancelled states preserve ownership and correct commitments.
3. **AC3:** Identical rejected commands cannot reroll outcomes; too little cash/budget, stale version and lost response cannot partially move squad/ledger or duplicate reservation.

**Verification/handoff:** money/bid API boundaries + integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-038 — Deliver personal terms, role advice, rebid and cancellation

**Requirement:** REQ-GAME-016 · **Milestone:** M5 · **Primary owner:** iOS developer  
**Dependencies:** TASK-037  
**Status:** Planned · **QA case:** TEST-038<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §8; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Contract negotiations; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §5.6

Acceptance criteria:

1. **AC1:** Wage/term/signing/agent-fee/role controls show all known costs before submit, use accessible sliders where current UI does, and suggest role from position coverage while allowing override.
2. **AC2:** Accept/refuse/rebid fixtures preserve reputation/division/age demands, higher reopened demands and exceptional-agent persuasion without exposing hidden multipliers; wage colour also has text.
3. **AC3:** Cancel pending/rejected talks removes negotiation/releases reservation atomically; success signs to eligible main/reserve squad and updates cash/fees/wages/history once; current-cycle confirmation cleanup retains pending talks.

**Verification/handoff:** negotiation API + accessibility/atomicity integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-039 — Deliver incoming inbox, cooldown and completed-offer cleanup

**Requirement:** REQ-GAME-017 · **Milestone:** M5 · **Primary owner:** iOS developer  
**Dependencies:** TASK-016, TASK-037  
**Status:** Planned · **QA case:** TEST-039<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§5,8; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Bids and sales

Acceptance criteria:

1. **AC1:** Incoming cards show age/position/remaining term; Keep offers open & return to office preserves pending offers and permits progression without a sale.
2. **AC2:** Reject player: similar bids across buyers remain suppressed before five managed matches; at least10% improved offer may bypass; after five eligible matches ordinary generation resumes, with legacy tick-record compatibility tested.
3. **AC3:** Accepted sale removes player/updates fee and ledger once; accepted/rejected confirmations disappear after two market cycles while pending offers never expire from this cleanup; screen visits alone change neither clock.

**Verification/handoff:** cooldown clock/boundary tests + inbox interaction. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-040 — Deliver persistent six-target shortlist and honest forecasts

**Requirement:** REQ-GAME-018 · **Milestone:** M5 · **Primary owner:** iOS developer  
**Dependencies:** TASK-036, TASK-038  
**Status:** Planned · **QA case:** TEST-040<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §8; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Finding players

Acceptance criteria:

1. **AC1:** Add/remove persists across career reload from all three search sources; sixth target succeeds and seventh is refused until removal, including unavailable-target cleanup.
2. **AC2:** Each comparison shows fit, assessed/unassessed fitness, upfront fees, weekly and full commitment, reservations and post-fee cash/transfer balances; estimates are visibly separate from known terms.
3. **AC3:** Forecast handles cash-limited and budget-limited cases one player at a time, includes free-agent compensation/cash rules, and never claims the six separate forecasts guarantee simultaneous affordability.

**Verification/handoff:** shortlist capacity/forecast fixtures + saved-state integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-041 — Deliver match-count contracts, renewals and releases

**Requirement:** REQ-GAME-019 · **Milestone:** M5 · **Primary owner:** iOS developer  
**Dependencies:** TASK-030, TASK-038  
**Status:** In progress · **QA case:** TEST-041<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §8; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Existing contracts

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

Acceptance criteria:

1. **AC1:** Contracts table has canonical order, age/value/wage/remaining games/role; every match advances countdown so expiry can occur midseason, not only at rollover.
2. **AC2:** Zero-game player routes to explicit renewal/release in Club Decisions; renewal may fail or change wage allowance, and combined academy review never bulk-accepts.
3. **AC3:** Release confirmation shows all remaining weekly-wage compensation plus remaining cash/budget; insufficient funds blocks, success moves player to free agents with one ledger/squad change.

**Verification/handoff:** contract-expiry/release money boundaries + decisions UI. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-042 — Deliver Spending Power and weekly ledger

**Requirement:** REQ-GAME-020 · **Milestone:** M6 · **Primary owner:** iOS developer  
**Dependencies:** TASK-013, TASK-040, TASK-041  
**Status:** In progress · **QA case:** TEST-042<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §9; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Club finances; Finding players

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

Acceptance criteria:

1. **AC1:** Cash, transfer allocation, reserved bids and available spending appear together in Market/talks/Finance; amounts use integer minor units with GBP formatting and limiting balance explicitly labelled.
2. **AC2:** Cash pays all upfront fees including free-agent compensation; ordinary transfers also debit transfer budget. Known cash-limited/budget-limited/reserved-fund renewal/signing examples show exact post-fee balances.
3. **AC3:** Weekly cashflow lists income/wages/operating/transaction effects/new balance and wage ceiling/payroll/signed variance; no duplicate income/fee after refresh or repeated Continue.

**Verification/handoff:** integer-money/ledger fixtures + screen reconciliation. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-043 — Deliver allocation transfer and seasonal wage-shortfall funding

**Requirement:** REQ-GAME-021 · **Milestone:** M6 · **Primary owner:** Backend developer  
**Dependencies:** TASK-042  
**Status:** Planned · **QA case:** TEST-043<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §9; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §16.11

Acceptance criteria:

1. **AC1:** Allocation changes use remaining-season weeks, cannot lower ceiling below payroll or move reserved transfers, and atomically reconcile exact cash/budget figures.
2. **AC2:** Exact payroll shortfall×remainingweeks funding raises ceiling to payroll and debits uncommitted transfer budget once; equal funds succeeds, one minor unit short fails without partial change.
3. **AC3:** Weekly overspend confidence loss reflects amount/patience, listing mitigates rather than erases it and stops when payroll fits; season reset/forced-sale path remains source-authoritative.

**Verification/handoff:** boundary finance/domain tests + integrated budget view. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-044 — Deliver opening revaluation, valuations, overdraft and embargo

**Requirement:** REQ-GAME-022 · **Milestone:** M6 · **Primary owner:** Backend developer  
**Dependencies:** TASK-042  
**Status:** Planned · **QA case:** TEST-044<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §9; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Age and value; Club finances

Acceptance criteria:

1. **AC1:** Opening budgets and elite valuation tiers follow source; legacy positive cash/budget revaluation applies once per migrated career, never repeatedly on load/refresh.
2. **AC2:** Reputation-linked overdraft and1.5% monthly interest use source checkpoint/rounding; below/at/above facility fixtures agree with displayed balance/limit.
3. **AC3:** Beyond facility embargo lists senior players and accepts corrective offers until balance recovers; under18s are never listed/sold through intervention and repeated recovery cannot duplicate fees or sales.

**Verification/handoff:** migration/valuation/interest/embargo golden fixtures. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-045 — Deliver chairman profile and board evidence

**Requirement:** REQ-GAME-023 · **Milestone:** M6 · **Primary owner:** iOS developer  
**Dependencies:** TASK-033, TASK-043, TASK-044  
**Status:** Planned · **QA case:** TEST-045<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §9; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) The chairman and board

Acceptance criteria:

1. **AC1:** Chairman has persistent distinct name/profile and board confidence is separate from player confidence; current objective/table/recent league points/support change and scheduled review date are visible.
2. **AC2:** Dismissal and causal explanation persist atomically with result and survive changing clubs; win/vote-of-confidence fixtures do not falsely guarantee safety or erase wider evidence.
3. **AC3:** Unstable-finance review uses source four-to-eight-week interval and profile-dependent support ledger; contribution is labelled possible support rather than guaranteed rescue.

**Verification/handoff:** board/review/dismissal fixtures + evidence UI. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-046 — Deliver manager jobs, preferences and reputation

**Requirement:** REQ-GAME-024 · **Milestone:** M7 · **Primary owner:** iOS developer  
**Dependencies:** TASK-016, TASK-032, TASK-045  
**Status:** Planned · **QA case:** TEST-046<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §9; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Manager career; Season completion

Acceptance criteria:

1. **AC1:** Persistent AI managers enter unemployed pool/replacement jobs at appropriate club level; human can apply even at occupied playable club and explicitly accept/decline actual offer.
2. **AC2:** Considering Moves This Season suppresses new employed approaches until next season without deleting old messages; unemployment reopens recovery and Continue priorities remain correct.
3. **AC3:** Results/transfers/development/infrastructure reputation and dismissal/jobs/history persist across seasons and clubs; use current job flow, not mandatory old interview stages unless implementation inventory confirms them.

**Verification/handoff:** job/club-change/reputation fixtures + app journey. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-047 — Deliver appointment recovery plans and combined Club Decisions

**Requirement:** REQ-GAME-025 · **Milestone:** M7 · **Primary owner:** iOS developer  
**Dependencies:** TASK-020, TASK-041, TASK-046  
**Status:** In progress · **QA case:** TEST-047<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§5,9–10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Continue; Manager career

**Checkpoint024 bounded evidence:** [Actual native two-cycle GUI and completed-outcome restart](../qa/native-gui024-journey.md) passed on controlled source7db183c; existing paid load recovered free, final Office0/0/499/head10. Synthetic Apple; full task/device/pending-fault/provider/wider-family gates remain open.

Acceptance criteria:

1. **AC1:** Appointment offers Stabilise First/Take the Initiative with formation/instructions/core/fitness-fit warnings; applying saves draft and clears personal overrides, with review before match.
2. **AC2:** Briefing remains accessible during appointment season and adapts to changed squad without promising wins; stale job/club decisions cannot modify former club.
3. **AC3:** Renewals and academy reviews appear together; each offer/release/sign/retain is explicit, queues survive reopen and Continue/timers cannot auto-accept or skip a pending choice.

**Verification/handoff:** appointment/decision-queue interaction + saved-state tests. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-048 — Deliver youth trials, registration and development limits

**Requirement:** REQ-GAME-026 · **Milestone:** M7 · **Primary owner:** iOS developer  
**Dependencies:** TASK-032, TASK-047  
**Status:** Planned · **QA case:** TEST-048<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Youth and stadium

Acceptance criteria:

1. **AC1:** Invite ages14–17 only, up to10 simultaneous trialists, chosen position and one-to-four-match term; boundary cases13/18,11th trialist,0/5 length reject appropriately.
2. **AC2:** At most10 contracted under18s, trialists do not occupy25/35 until signing, and after-match/finance review explicitly retain/release/offer; dossier shows skill bars without overall/potential.
3. **AC3:** Under18 involvement boosts development within hidden potential and cannot exceed Very good before18; reserves stay unselected automatically and release frees youth capacity.

**Verification/handoff:** youth boundary/golden + review integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-049 — Deliver prospect plans and correct competitive-minute clock

**Requirement:** REQ-GAME-027 · **Milestone:** M7 · **Primary owner:** iOS developer  
**Dependencies:** TASK-048  
**Status:** Planned · **QA case:** TEST-049<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Youth and stadium

Acceptance criteria:

1. **AC1:** Owned players age23 or less can set role/minute target; age24 not eligible; minutes start at plan creation and include substitute/extra-time competitive minutes, excluding friendly minutes.
2. **AC2:** Review occurs every four competitive club matches; same-season edit retains earned progress and completed-season plan stays visible while player remains owned.
3. **AC3:** No plan grants automatic retraining or skill bonus; transfer/club-change/season transitions retain only applicable progress and labelled history.

**Verification/handoff:** minute-counter boundaries + plan persistence. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-050 — Deliver career curves, retirement and summer training

**Requirement:** REQ-GAME-028 · **Milestone:** M7 · **Primary owner:** Backend developer  
**Dependencies:** TASK-033, TASK-048  
**Status:** Planned · **QA case:** TEST-050<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §§4,10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Youth and stadium; Season completion

Acceptance criteria:

1. **AC1:** Source age/position/potential/involvement development/decline and later keeper peak remain seeded; retirements and AI replacements preserve population/position availability.
2. **AC2:** Summer training names weekN, saves before next command, shows saving/completion, free-refreshes state and cannot consume load credit; client/server block friendly while close-season/preseason-weeks.
3. **AC3:** After training week1 grouped retirement announcements and contract/wage flags identify retiring players; new-season fitness/confidence vary deterministically with assessment recalculated, rather than all returning fit or preserving prior extremes.

**Verification/handoff:** development/training clock + concurrency/migration tests. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-051 — Deliver stadium construction and infrastructure consequences

**Requirement:** REQ-GAME-029 · **Milestone:** M7 · **Primary owner:** iOS developer  
**Dependencies:** TASK-042, TASK-045  
**Status:** Planned · **QA case:** TEST-051<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §10; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §5.9; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Youth and stadium

Acceptance criteria:

1. **AC1:** Expansion requests use source1000-seat blocks, demand/finance/board/commitment validation and clear cost/time/temporary capacity effects before confirmation.
2. **AC2:** Construction progresses under current service clock (historical target10–15 home matches must be checked in inventory), opens at the appropriate home fixture and updates capacity/revenue/expectations once.
3. **AC3:** Infrastructure reputation/history, current project and remaining commitments survive reload; insufficient/reserved money prevents duplicate or unaffordable project.

**Verification/handoff:** request/construction/opening fixtures + ledger/history. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-052 — Deliver full-season settlement, movement and roster history

**Requirement:** REQ-GAME-030 · **Milestone:** M7 · **Primary owner:** Backend developer  
**Dependencies:** TASK-034, TASK-035, TASK-046, TASK-049, TASK-050, TASK-051  
**Status:** Planned · **QA case:** TEST-052<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §10; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Season completion; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§5.8,11.2

Acceptance criteria:

1. **AC1:** All required league/cup/European/playoff completion checks precede settlement; repeated final/refresh cannot duplicate movement, development/ageing, reset budgets/reputation or next calendar.
2. **AC2:** Review lists every promoted/relegated club and destination including current Euro rules; manager season roster shows position/age/skill/apps/goals/assists/average rating with older-stat fallback and Return to Season.
3. **AC3:** Contracts remain match-counted, retained rosters/development/plans/honours remain valid, and new season leads into saved summer training rather than early friendly. Historical bounded-history/counter policies are verified against current services, with mismatches resolved before closure.

**Verification/handoff:** complete-season golden + history/reload integration. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-053 — Define Apple product catalogue, account entitlement and policy

**Requirement:** REQ-COM-002 · **Milestone:** M8 · **Primary owner:** Delivery manager  
**Dependencies:** TASK-004, TASK-009, TASK-014  
**Status:** Planned · **QA case:** TEST-053<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N7.3; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Store and Account

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

Acceptance criteria:

1. **AC1:** Confirm store territories, product types/IDs, current policy and account association before implementation; record iOS/Mac universal entitlement and Mac distribution decisions with actual costs/limitations. Associate entitlements with the verified app account, not Apple relay/email; distinguish the free once-only500 registration grant from paid products and retain existing balances.
2. **AC2:** Catalogue preserves50/100 load packs, unlimited loads and reusable chairman unlock identity/cash semantics, with actual store-localized prices/terms rather than hardcoded old Stripe prices.
3. **AC3:** Classify restore behavior per consumable/permanent product, account-switch/refund/revoke rules and compatibility with web entitlements; no client callback alone grants goods and no web Stripe redirect is embedded as the native purchase path.

**Verification/handoff:** owned product/policy/contract decision review. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-054 — Deliver verified Apple transactions and durable entitlement ledger

**Requirement:** REQ-COM-003 · **Milestone:** M8 · **Primary owner:** Backend developer  
**Dependencies:** TASK-010, TASK-013, TASK-053  
**Status:** Planned · **QA case:** TEST-054<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N7.3; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§9.10–9.11 (Apple adapter replaces Stripe)

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

Acceptance criteria:

1. **AC1:** Native purchase pending/cancel/failure/completion and interrupted delivery are verified by server transaction contract before one durable ledger/entitlement grant; duplicate/replayed/out-of-order notifications cannot double-grant.
2. **AC2:** Refund/revoke/reconcile and correct product-type restore behavior preserve auditable history and account association across restart/account switch; consumable credits are not promised automatic store restoration. Store restore, refund or a returning Apple sign-in must never repeat the500 registration grant or relink another account by email.
3. **AC3:** Store test and production environments remain separated; configured actual product/receipt fixtures test wrong product/account/environment and no secret/receipt leaks to diagnostics.

**Verification/handoff:** store test environment + transaction/ledger fault matrix. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-055 — Deliver storefront, load entitlements and chairman installation

**Requirement:** REQ-COM-004 · **Milestone:** M8 · **Primary owner:** iOS developer  
**Dependencies:** TASK-053, TASK-054  
**Status:** Planned · **QA case:** TEST-055<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) Chairman options; Save-credit packages; Payments; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §9.10

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

Acceptance criteria:

1. **AC1:** Native store displays actual current terms/price, loading/unavailable/pending/cancel/recovery outcomes and wallet refresh;50/100 pack and unlimited behavior reconcile to ledger/load semantics. New eligible Apple players begin with500 credits without purchase; show fresh authoritative wallet and do not present the registration grant as a store purchase or top up existing balances.
2. **AC2:** Chairman unlock is explicitly installed into a chosen eligible career; identity/injection/optional paid nature shown first, no silent career selection or purchase-triggered cash application.
3. **AC3:** Installation changes chairman/cash/history atomically once per permitted tier/career rule; repeated install cannot farm cash, unlock is reusable across eligible careers and installation is blocked during match/settlement.

**Verification/handoff:** storefront/purchase/installation integrated cases. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-056 — Publish searchable Apple manual and complete preferences

**Requirement:** REQ-GAME-031 · **Milestone:** M8 · **Primary owner:** iOS developer  
**Dependencies:** TASK-030, TASK-035, TASK-041, TASK-047, TASK-052, TASK-055  
**Status:** In progress · **QA case:** TEST-056<br>
**Sources:** [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §11; [The_Gaffer_User_Manual.md](../reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md) entire manual; [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §§5,10–11

**Current override:** [DEC-013 Apple-only sign-in/500 grant](apple-sign-in-contract.md); older task fingerprints identify historical criteria, not acceptance of this amendment.

Acceptance criteria:

1. **AC1:** Searchable manual covers every current imported section, adapts click/touch/keyboard/orientation/interruption/account/store wording and honestly states live controls' batch semantics; original copied manual stays byte-identical. Current Apple account/help text states native Apple-only registration, automatic activation,500 starting credits once/no purchase needed, returning-account balance preservation and actual revocation/deletion behavior; imported web approval/password guidance is explicitly platform-superseded.
2. **AC2:** Displayed guidance matches tested credits, compact results, Club Decisions, youth clocks, spending restrictions and Apple purchase path; no hidden multipliers/IDs/flags/admin secrets are published.
3. **AC3:** Large text/reduced motion/audio/style preferences and help remain reachable; search/clear/no-results and relevant text-only accessibility paths work.

**Verification/handoff:** manual coverage/content checks + accessibility interaction. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

**Bounded progress at checkpoint:** Complete captured manual copied and availableoffline with reference labels; final Apple session/commerce/control adaptations and actualfull client search/accessibility remain pending. Whole-task acceptance remains open. Evidence: [full-game-port-review.md](../qa/full-game-port-review.md).

## TASK-057 — Verify full-game accessibility, visual and performance matrix

**Requirement:** REQ-PLAT-006 · **Milestone:** M9 · **Primary owner:** QA engineer  
**Dependencies:** TASK-031, TASK-032, TASK-035, TASK-040, TASK-045, TASK-049, TASK-052, TASK-055, TASK-056  
**Status:** Planned · **QA case:** TEST-057<br>
**Sources:** [The_Gaffer_iOS_Visual_and_Highlight_Spec.md](../The_Gaffer_iOS_Visual_and_Highlight_Spec.md) §12; [The_Gaffer_iOS_Delivery_Plan.md](../The_Gaffer_iOS_Delivery_Plan.md) §§3–5; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N8.1

Acceptance criteria:

1. **AC1:** All visual gallery cases in visual§12 and full functional checklist in delivery§3 execute on the agreed matrix, including smallest phone both orientations, iPad/Mac, keyboard/pointer/VoiceOver, large text and reduced motion.
2. **AC2:** Exact token/state/kit/score parity and agreed geometry/timing budgets pass documented comparisons; full match and three consecutive matches meet measured minimum30fps target without progressive leak/thermal failure under agreed protocol.
3. **AC3:** No inaccessible critical action/clipped command/page overflow remains; defects are reproduced/retested against actual build and no missing hardware run is marked passed.

**Verification/handoff:** independent full matrix + galleries/clips/metrics. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-058 — Verify long-career, migration and corruption recovery

**Requirement:** REQ-API-007 · **Milestone:** M9 · **Primary owner:** QA engineer  
**Dependencies:** TASK-052, TASK-055  
**Status:** Planned · **QA case:** TEST-058<br>
**Sources:** [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§11.1–11.2,11.4; [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) §18; [The_Gaffer_iOS_Game_Spec.md](../The_Gaffer_iOS_Game_Spec.md) §12

Acceptance criteria:

1. **AC1:** Run fixed-seed long-career cases at20/50/100/200 seasons with bounded histories/save size/load time, no dead calendar/jobs/cups, money/population/role invariants and no wrapping counters.
2. **AC2:** At least three deterministic20-season runs meet inherited launch gate; any proposed exclusion/change to historical50/100/200 targets is recorded with rationale and product-owner decision where scope changes.
3. **AC3:** Old schema/partial/corrupted-newest fixtures preserve previous good state or explicit supported recovery; migration/reload never repeat financial revaluation, credit grant or season settlement.

**Verification/handoff:** long-run/property/golden + corruption injection. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-059 — Complete security, privacy and support operations

**Requirement:** REQ-PLAT-007 · **Milestone:** M9 · **Primary owner:** Backend developer  
**Dependencies:** TASK-011, TASK-012, TASK-054, TASK-057  
**Status:** Planned · **QA case:** TEST-059<br>
**Sources:** [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N8.2–N8.3,N7.1; [The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md](../reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md) §§9.13–9.14,11.4

Acceptance criteria:

1. **AC1:** Account/native-auth/commerce/plugin/dependency review has no unresolved critical/high findings; permissions/privacy declarations, data retention/deletion/export and redacted logs match actual behavior.
2. **AC2:** Documented backup restore into clean environment, API/store outage/unknown-write support, signing/certificate/reviewer accounts, feature kill/version rollback and diagnostic request IDs are exercised without exposing secrets.
3. **AC3:** Existing web admin approval/invite/suspension/audit and user ownership remain regression-safe; native admin UI is out of scope. No production migration or deployment is run merely to complete planning.

**Verification/handoff:** security/privacy review + operational drills in safe environment. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-060 — Run beta, regression and release recommendation

**Requirement:** REQ-PLAN-005 · **Milestone:** M9 · **Primary owner:** QA engineer  
**Dependencies:** TASK-057, TASK-058, TASK-059  
**Status:** Planned · **QA case:** TEST-060<br>
**Sources:** [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N8.4,N9.1; [The_Gaffer_Agentic_Development_Team.md](../The_Gaffer_Agentic_Development_Team.md) §§5–7

Acceptance criteria:

1. **AC1:** TestFlight/Mac beta candidates use versioned integrated builds and complete realistic full-season/new-club journeys; triage feedback and rerun affected regression after fixes without expanding scope during stabilization.
2. **AC2:** Release package has correct signing/entitlements/privacy/age rating/screenshots/review account/products/notes; direct-Mac notarization/update route is tested only if selected.
3. **AC3:** QA issues documented pass/fail/release-blocked recommendation naming unverified cases and remaining defect impact; no unresolved data-loss or intended-use blocker is accepted as closed.

**Verification/handoff:** beta/regression + release dossier review. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.

## TASK-061 — Coordinate product-owner-authorized staged release and rollback monitoring

**Requirement:** REQ-PLAN-006 · **Milestone:** M9 · **Primary owner:** Delivery manager  
**Dependencies:** TASK-060  
**Status:** Planned · **QA case:** TEST-061<br>
**Sources:** [native-macos-ios-packaging-migration-plan.md](../../native-macos-ios-packaging-migration-plan.md) N9.2–N9.3; [The_Gaffer_Agentic_Development_Team.md](../The_Gaffer_Agentic_Development_Team.md) §5 stage6

Acceptance criteria:

1. **AC1:** Product owner reviews exact build, known limitations, QA recommendation and evidence and explicitly authorizes submission/launch; no earlier planning/development acceptance substitutes for this decision.
2. **AC2:** Approved release follows chosen distribution/cohort rollout, with crash/auth/commands/purchases/support signals and rollback/feature-disable drill before expansion.
3. **AC3:** Record observed launch status and actual artifact/release versions; failed/withheld authorization leaves release pending rather than marked complete.

**Verification/handoff:** documented owner decision + release/rollback evidence. Evidence records the integrated revision, fixture/seed/report/action where applicable, environment, actual/expected result and links. Developer handoff alone is not QA pass.


## Source-parity amendment — DEC-012

TASK-015.AC3 and TASK-034.AC2 now preserve the actual captured five16-club divisions and current source movement. This corrects inherited20/24/EFL narrative assumptions without changing the archived reference. Independent follow-on criteria review is pending; neither world implementation nor runtime QA is claimed complete.

## Progress checkpoint discipline

This update changes statuses/progress/evidence only; the61stable requirement/task IDs,183acceptance criteria, source links and dependency graph are unchanged. Component/source/domain/HTTP checksets are not blanket passes for the full target/device/integration criteria. See registers.md and dispatch-queue.json for exact next packets.
