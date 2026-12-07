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

The current audited iOS checkpoint is `3f8fc64d6e379ba0fc269b13ccb42d3e3587f255`. It includes the full read-only PlayerGame port, restricted native bridge, actual pinned Mac build/manual/replay subset, tested durable load journal and independent corrected receipt evidence. The backend capability/proof remain on isolated commits`b1845aa`/`f4dd432`; the user's web checkout and frozen source are not silently changed or deployed.

Journal90process/store checks and API00899realHTTP checks are bounded proofs, not an app load or whole game. NativeLoadFlow is integrated as b510475 with independent QA at3f8fc64 (89checks and Mac/iOS SDK typechecks). Its injected session port is not a production network adapter. The exact next integration scope is [NATIVE-LOAD-PORT-009](native-load-port-packet.md).

After the Mac restart, the user returned and resumed delivery. The old simulator-contention hold no longer globally pauses work. Root schedules heavy checks serially on the8GB Mac and one simulator/device at a time; GUI/device/safe-area/Keychain/privileged-frame/randomness and connected first-journey gates remain explicitly open until actually executed.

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

## Checkpoint006 integration handoff

The [dispatch queue](dispatch-queue.json) records the corrected receipt and journal commit identities. StandaloneLoadFlow and its QA record are committed; iOS has activated the typed private session port, followed by its actual controlled wire proof. Adapt only the deliberate load/resume user path afterwards; do not unlock all source-client commands. Backend may inspect the next exact match-intent contract read-only while current proof runs. Continue all ready scope without repeated blanket approval and preserve original acceptance criteria.
