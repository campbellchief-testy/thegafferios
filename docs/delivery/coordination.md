# Continuous delivery coordination and slice commits

**Standing instruction:** the product owner has authorized the team to keep developing the game through the agreed delivery slices. The delivery manager coordinates all M0–M9 work, queues the next ready bounded packet, and keeps implementation, verification, acceptance and launch authority distinct. Routine work within the agreed scope does not need repeated blanket approval.

## Work and commit cycle

1. Select the smallest ready packet from the existing backlog, recording requirement/task IDs, source baseline, dependencies, exact owning repository/worktree/branch, interface boundaries and test/evidence expectations.
2. The developer implements the packet, runs its relevant checks and commits **all intended slice changes**, including required tests, configuration and documentation. Generated replay fixtures that form part of the slice are committed with their generator/provenance. Credentials, caches, installed dependencies and disposable build output are not deliverables.
3. If agent access to Git metadata prevents a commit, immediately provide the coordinator the changed-file manifest, intended commit message, checks and limitations. The coordinator makes and verifies that commit in the correct isolated branch. Do not leave a delivered slice uncommitted merely because the child cannot write metadata.
4. QA independently checks the exact candidate revision and records actual executed methods, results, defects and environment limitations. QA evidence/documents are committed as their own bounded verification slice where ownership requires it.
5. Corrections are a follow-up commit linked to the defect; rerun the affected checks and actual required retest. A source fix and passing unit suite do not erase an outstanding browser/device retest.
6. Integrate reviewed slice commits into the designated delivery branch, preserving unrelated work and recording resulting commit. The delivery manager updates task/criterion status and immediately activates the next ready packet. A slice can be integrated for further verification without being marked fully Accepted.

Each commit uses a concrete subject and descriptive body stating the changed behavior, requirement/task IDs, validation and material limitations. Before every commit confirm the repository/worktree and intended diff. Verify commit creation and clean intended file state; distinguish a local commit from a remote push. The user's standing instruction requires commits; it does not itself require publishing or deployment.

## Current integrated status

The current audited iOS delivery checkpoint is `97c140829a090dc3e4a141d36322abf54cfbcb68` (after clean191build evidence at97c1408). It contains the full reused PlayerGame client and offline manual, guarded disconnected/read-only entry, exact web styling and retro renderer, fourteen report fixtures, typed transport, source provenance and independent scoped QA. The full client candidate passed 191 checks and its production build. Twelve reports are source-generated; two compatibility/presentation cases are explicitly derived. All career writes and commerce remain disabled pending their native identity and transaction gates.

The coordinator observed a real Xcode Beta Mac project build and native WebKit replay, and corrected browser focus behavior on the earlier foundation candidate. These observations do not validate the newer full client at runtime or substitute for iOS Simulator/device checks. The Mac is currently locked, so actual UI checks are deferred while code, contract and automated checks continue. CLI simulator/browser process restrictions are recorded separately from SDK compilation.

The original web checkout remains untouched. Its isolated backend delivery branch contains `67c6370` (division-size conservation fix) and `fab2691` (eight existing API operations, nullable types and keyed finance map). Independent targeted regression and contract checks passed. Neither change has been deployed; the world fix does not repair already malformed saves.

## Current readiness and next queue

The machine-readable [dispatch queue](dispatch-queue.json) records packet ownership and scope. Current assignments are:

| Packet | Owner | Next checkpoint and acceptance boundary |
|---|---|---|
| API-CSRF-004B | Backend + coordinator + QA | Probe committed isolated43a9b78 and independent source/evidence review integratedmain37b4352. Coordinator execution passed43checks against actual Laravel CSRF middleware: login/logout, stale tokens, restore, account isolation, expiry, revocation and suspension. This is local HTTP proof, not production TLS or native acceptance. |
| NATIVE-SESSION-004A | iOS + QA | Deliver and commit testable native session/cookie policy core, then the trusted WebKit bridge. Explicit origin/cookie configuration, session-only secure storage and confirmed identity are prerequisites. Keep all career mutations and commerce disabled. |
| API-INPUT-004 | Backend + QA | Committed isolated backend1dd1828 with56tests/757assertions and10compiler cases: corrected existing match input schema drift for friendly indexes, five-player bench and actual optional tactics. Use focused schema/compiler/controller checks without changing runtime routes. |
| Native connected reads and first journey | Delivery manager + all roles | Activate only after the actual native session/bridge handoff and identity gates; then implement bounded saved-career read/selection/match/report/settlement packets with durable unknown-write recovery. Do not unlock all source-client writes at once. |

The delivery manager coordinates the complete M0–M9 backlog, preserving dependency order and criterion-level evidence. It activates the next ready bounded packet after each committed handoff. Office/save/selection/report integration, markets/competitions/finances/living career, commerce and release verification remain in scope. Keep real weekly settlement and renewal/academy handlers in the first journey. A blocked environment affects its corresponding checks and does not stop independent ready work.

## Acceptance and escalation

Mark Planned/Ready/In progress/Ready for QA/QA verified/Accepted from actual evidence. Current partial implementation does not imply whole-task acceptance. Record criterion-level passes and open gates with environment owner. Only escalate a material promised-scope change, significant cost or genuine required user decision; resolve routine choices within the team's authority. Final submission/launch still requires the product owner's explicit release authorization under TASK-061.

## Integration checkpoint

Every completed slice is committed locally in its owning isolated branch and reviewed before integration. Root performs the exact scoped commit when child Git metadata access is denied. The integrated full-client and QA revisions are `db3f990` and `8183c43`; backend commits remain in their isolated web branch. No remote push, production deployment or store submission is implied. Subsequent packet records must retain exact candidate hashes and attributed execution rather than replacing earlier evidence with an unsupported broad pass.

## Next packet coordination checkpoint

[Next bounded packets](next-packets.md) define NATIVE-BRIDGE-005 and API-CAREER-PROOF-005 after the current nativepolicy/schema slices commit. Backend/iOS received these handoffs; they continue in isolated ownership without a new blanket approval. [Backlog statuses](backlog.md) now show exact partialexecution instead of obsolete initialplanning blockers; no criterion text or whole-task acceptance changed in this metadata update.
