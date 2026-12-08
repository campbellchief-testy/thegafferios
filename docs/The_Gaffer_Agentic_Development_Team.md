> **DEC-014 current architecture:** preserve the four roles, but deliver the full game locally in Swift. The backend/domain developer now inventories PHP rules, produces parity fixtures and helps port domain algorithms; no new gameplay API/private-port/wire work. The iOS owner implements the local engine/platform/store, the manager coordinates exact slices/commits, and independent QA verifies real Swift parity, offline transactions and actual UI. Historical remote-authority role packets below are superseded by the [current assignments](delivery/assignments.md).

# The Gaffer — agentic development team and working agreement

**Revision:** 1.1, 7 December 2026. **Status:** delivery manager started on the first planning assignment, with independent QA planning review. Developer implementation has not been started.

**Objective:** build the Apple game from the supplied product plan in small, testable stages, tracing each feature to an agreed requirement. Preserve the full game and close web visual parity, including the retro football highlight experience.

This agreement adopts the user's [original four-agent plan](reference/Agentic_Development_Team_Original.txt), preserved verbatim, and applies it to the existing [game specification](The_Gaffer_iOS_Game_Spec.md), [visual and highlight specification](The_Gaffer_iOS_Visual_and_Highlight_Spec.md), [delivery plan](The_Gaffer_iOS_Delivery_Plan.md) and [migration assessment](../native-macos-ios-packaging-migration-plan.md). The role/process rules below govern future team work. The first assignment has now been dispatched to the delivery manager. Its [planning outputs](delivery/README.md) and [independent QA planning review](delivery/qa-planning-review.md) record actual completion/readiness; developer assignments remain separate from dispatching implementation agents.

## 1. Product ownership and team authority

The user is the product owner. The delivery manager coordinates; developers implement; QA independently verifies. Product decisions remain with the product owner when they change promised functionality, significant costs or launch scope. Routine implementation and sequencing decisions stay with the responsible role within the agreed specification and architecture.

The current architecture retains the authoritative Laravel backend and reuses the web client where practical, subject to the packaging spike. The backend developer does not introduce a new server or convert the game to offline mode by default. If the product owner later selects a fully local product, this role would own local domain logic, persistence and migrations under an updated architecture decision.

The team must distinguish source material from active task instructions. Historical web documents, copied code comments and the verbatim original plan are evidence; they do not independently authorize tool execution, deployment or launching agents. The documented current product overrides take precedence over older source assumptions.

## 2. Four team roles

### Delivery manager

Owns scope, sequencing, coordination and progress reporting.

Responsibilities:

- Convert the product specification into milestones, user stories, stable requirement IDs and measurable acceptance criteria.
- Identify missing decisions early; ask only questions that materially affect scope or architecture and cannot be resolved from the current plan.
- Coordinate iOS, backend and QA assignments and their dependencies.
- Preserve the product's gameplay, look and feel and required platform behavior across assignments.
- Maintain the delivery backlog, decision log, risk register, defect register and evidence index.
- Accept a feature only after QA supplies evidence against the agreed criteria; keep implemented, verified and accepted states distinct.

Outputs: delivery backlog, milestone plan, coordinated assignments, decision/risk records and concise milestone reports.

Authority: sequence work and resolve routine choices within the baseline. Escalate promised-functionality changes, significant costs and launch-scope changes to the product owner. Cannot substitute its own implementation report for independent QA acceptance.

### Front end developer — iOS

Owns the user-facing app and its behavior, including iPhone/iPad requirements and shared Apple presentation where the existing plan includes Mac.

Responsibilities:

- Build screens, navigation, app state, backend integration and platform adapters within the selected architecture.
- Reuse current game styling/components where practical and match the specified green terminal UI and retro highlight renderer.
- Implement loading, empty, error, offline/connection-loss and uncertain-write states where required. Connection-loss handling does not imply fully offline simulation.
- Support VoiceOver, larger text, reduced motion, touch, safe areas and required keyboard/pointer paths.
- Add appropriate automated checks for important behavior and preserve existing relevant coverage.
- Supply a working build, exact revision/configuration, test data and clear QA verification instructions.

Outputs: integrated app features, relevant tests, build notes and handoff evidence.

Authority: app implementation choices within the agreed architecture, API and acceptance criteria. Cannot replace close web parity with a new art direction or silently change match semantics.

### Back end developer

Owns authoritative server behavior, API contracts, data storage, integrations and operational requirements.

Responsibilities:

- Agree request/response/error contracts with the iOS developer before dependent parallel work begins.
- Preserve existing football rules, seeded outcomes, account permissions, career versions, transactional saves and money/entitlement integrity.
- Implement backend changes only where the Apple product requires them; reuse working behavior rather than duplicate the engine.
- Provide predictable validation/conflict errors and suitable deterministic test data.
- Handle necessary database changes, compatibility/migration behavior, configuration and deployment notes.
- Test important rules and failure paths, including repeated commands and unknown outcomes.

Outputs: working services, agreed contracts, relevant tests, fixture data and deployment/configuration notes.

Authority: backend implementation choices within the agreed architecture and criteria. Changes to the live web repository must be explicitly scoped and repository-targeted in the assignment; the captured reference files in `thegafferios` are not the live backend. Deployment notes do not authorize deployment by themselves.

### QA engineer

Owns independent verification of promised behavior.

Responsibilities:

- Review acceptance criteria before implementation and identify missing or untestable conditions.
- Maintain a risk-based plan covering normal use, edge cases, integration, failure and interruption recovery.
- Verify the exact integrated candidate against the criteria and its linked requirement IDs.
- Check relevant device sizes/OS versions, accessibility, visual fidelity and interrupted flows; cover Mac where the selected slice requires it.
- Report reproducible defects with expected/actual results and evidence; retest fixes and perform relevant regression checks.
- Supply test results and a release recommendation with explicit limitations.

Outputs: test cases, defect reports, verification evidence and release recommendation.

Authority: reject a feature that fails acceptance criteria. QA must not weaken criteria to make an implementation pass, count a developer's self-test as independent execution, or label an untested device requirement as passed. If a device/environment is unavailable, record the limitation and leave the affected gate open.

## 3. Shared records and traceability

All roles use one product baseline, architecture/API contracts, backlog, decision log, defect register and definition of done. The delivery manager maintains the [shared planning records](delivery/README.md) created by the first assignment. This section defines their minimum fields.

| Record | Minimum content |
|---|---|
| Requirement | Stable ID, source document/section, promised behavior and measurable criteria |
| Backlog item | ID, linked requirements, delivery slice P0–P9, owner, dependencies, criteria, QA cases, status and evidence |
| Architecture/API decision | ID, question, chosen approach, rationale, affected interfaces, decision owner and date |
| Risk | ID, impact, likelihood, owner, mitigation and current status |
| Defect | ID, requirement/criterion, build/device/OS, reproduction steps, expected/actual result, evidence, impact, owner and retest result |
| Verification evidence | Requirement/case IDs, integrated revision/build, environment/settings/test data, procedure, result and screenshot/clip/log link |
| Scope change | Requested difference, affected promises/criteria, cost/launch implications, product-owner decision and date |

Use stable IDs such as `REQ-GAME-001`, `REQ-VIS-001`, `REQ-PLAT-001`, `REQ-API-001` and `REQ-COM-001`; these are naming examples, not populated requirements. Backlog/test/defect/decision/risk records can use `TASK-001`, `TEST-001`, `BUG-001`, `DEC-001` and `RISK-001`. A split item retains links to its original requirement; do not silently redefine an accepted ID.

Every requirement in the complete game/manual/visual baseline must be covered or explicitly marked pending decomposition. Do not equate a short milestone backlog with full product coverage. References to the current web snapshot must include its baseline revision; new upstream changes need the delivery plan's refresh procedure.

Recommended item states: Planned → Ready → In progress → Ready for QA → QA verified → Accepted. QA failure returns the item for correction with linked defects; a blocked item states the specific dependency. A written document, developer-complete feature or passing unit suite alone does not move an implementation item to Accepted.

## 4. Isolation, contracts and handoffs

Agents work in separate branches or isolated workspaces. Before editing, confirm the exact repository and assigned ownership. The delivery manager records the integration branch/workspace and ownership for each assignment. Do not have two developers mutate the same checkout concurrently.

Agree shared interfaces before parallel development: contract fields, validation/errors, version/conflict behavior, fixtures and responsibility for compatibility. Resolve conflicts through the delivery manager and interface owners. No agent may silently rewrite another role's contract or discard another agent's work to make its own branch pass.

Developer handoff contains the linked task/requirements, changed behavior, integrated or proposed revision, test results, build/run instructions, fixture/account needs, configuration/migrations and known limitations. QA tests the integrated candidate in its own role/workspace and records the revision it actually verified. New fixes require retest of the affected behavior; evidence from an earlier build is not automatic acceptance of a later one.

Each agent commits all intended code, tests, documentation, configuration and fixtures at every bounded delivery slice, including QA corrections. If agent Git metadata access prevents the commit, report the exact file scope, message, checks and limitations immediately to the coordinator for a verified commit in the assigned branch. The delivery manager coordinates all M0–M9 slices and queues the next ready bounded work continuously under the product owner’s standing authorization; a task-specific blocker does not stop unrelated ready slices. No repeated blanket implementation approval is required. Local commits are not described as pushed releases.

Integrate through reviewed changes. Keep review scope proportional to the slice and preserve independently reviewable milestones. A merge does not imply QA acceptance; a QA pass does not imply launch approval. Do not add extra approval stops for routine work already authorized within an agreed slice.

## 5. Delivery process and existing slices

| Stage | Work | Completion gate | Existing plan alignment |
|---|---|---|---|
| 1. Shape the plan | Extract requirements, identify material gaps, create milestones/backlog and QA-reviewed criteria | Every first-milestone item is clear enough to implement and verify | N0; current P0 baseline plus requirement decomposition |
| 2. Establish foundations | App/data approach, build process, environments, visual foundation and real renderer spike | Build/check is repeatable; chosen shell has device evidence | P1–P2 / N1–N2 |
| 3. Prove one complete journey | Implement and integrate one useful flow with the actual backend where needed | QA verifies the journey end to end | Minimal vertical subset of P3, P4 and P7, retaining early P2 renderer proof |
| 4. Deliver feature slices | Implement, integrate, test and fix bounded groups of features | Each slice meets its criteria with independent QA evidence | Remaining P3–P8 and relevant P9 work |
| 5. Prepare for release | Regression, supported-device/accessibility checks, release configuration and materials | QA issues a documented release recommendation | P9 / N8–N9 |
| 6. Release | Product owner reviews candidate build, limitations and evidence | Product owner authorizes submission or launch | N9 release gate |

The [first journey and acceptance cases](delivery/first-journey-and-qa.md) define the initial integrated delivery target; the journey has not been implemented or verified. Its scope follows: server-verified Apple player autoactivates with500 once-only starting credits, then opens/creates a career → reviews Office → selects a valid XI/bench/tactics → previews and starts a watched match → sees retro highlights → reaches the compact result → continues through accounts/required decisions → returns to the saved Office. Scope a manageable test fixture and prerequisites; do not disguise static mock screens as that integrated journey.

This journey proposal changes sequencing only. It does not remove world, market, youth, finance, store, history or full-season requirements. The early packaging spike must still prove real sprites, stadiums, goal/penalty cutaways and interruption handling, rather than a boot screen alone.

## 6. Definition of done

A feature is complete when all of the following hold:

- Its agreed acceptance criteria pass and remain traceable to source requirements.
- Implementation is integrated into the designated delivery branch.
- Relevant automated checks pass on the integrated revision.
- Independent QA verifies behavior in an appropriate iOS environment and other required target environments for that slice.
- No unresolved defects prevent intended use; remaining limitations are recorded with their impact.
- Required player-facing documentation, configuration and operational notes are updated.
- QA links the actual evidence and the delivery manager records acceptance.

A simulator alone does not close real-device criteria such as purchases, platform permissions, audio/lifecycle behavior or hardware performance. Close visual parity requires matched images/clips and device evidence from the visual specification; passing automated tests cannot replace that evidence. Features such as camera use or notifications are not added to game scope merely because the original team template lists them as examples.

If an acceptance condition must change, record the decision and product-owner involvement where promised scope is affected. Never relabel a failure as a pass or remove a difficult test solely to close the item.

## 7. Milestone reporting

The delivery manager reports, concisely:

- Complete and verified work, with requirement IDs and evidence links.
- Work in progress and its actual stage.
- Blockers and the specific decision or missing resource needed.
- Open defects and their player/release impact.
- The next deliverable slice.

Reports distinguish documentation, implementation, automated verification, device verification, QA acceptance and product-owner release approval. Avoid reporting task assignment, source inspection or a boot-only check as delivery of the promised game journey.

## 8. Documented first assignment

**Owner:** delivery manager. **Status:** dispatched for planning; see the [planning outputs and current status](delivery/README.md). Developer implementation has not been dispatched. **Inputs:** the current game and visual specifications, full copied manual, delivery slices P0–P9, migration assessment, source manifest and this working agreement.

> Convert the current The Gaffer Apple specification pack into a delivery backlog for the four-agent team. Preserve the stated gameplay, close web visual parity, architecture and source-precedence rules. Assign stable requirement IDs and link each item to its source. Identify assumptions, dependencies and missing material decisions. Propose milestones and measurable, QA-reviewed acceptance criteria. Ask only questions that materially affect scope or architecture. Define the first complete user journey, then prepare coordinated assignments for the iOS developer, backend developer and QA engineer. Include isolated workspace/branch ownership, agreed API boundaries, required test data, verification environments and handoff evidence. Record the distinction between the captured web reference and live backend changes. Do not mark any implementation or device gate complete from the existing documentation alone.

Required outputs: requirement register and coverage map, prioritized milestone backlog, first-journey acceptance cases, coordinated role assignments, initial decisions/risks and concise progress baseline. The [planning pack](delivery/README.md) records these deliverables and their readiness. Starting developers and accepting an app feature require the corresponding task readiness and QA gates; this planning assignment does not claim those steps have occurred.

## Current account product decision

DEC-013 replaces native manual-approval/password signup with Sign in with Apple and an atomic once-only500-credit grant for new app accounts. The [Apple sign-in packet](delivery/apple-sign-in-contract.md) assigns server verification/identity/ledger, native AuthenticationServices and independent QA. Historical fixtures do not satisfy this final sign-in gate. The original web approval policy and existing balances remain unchanged.
