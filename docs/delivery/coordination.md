# Continuous delivery coordination and slice commits

**Current product override DEC-013:** native Sign in with Apple only; verified new app accounts are active automatically and receive500 load-game credits once from an atomic server ledger grant. No manual approval or app password flow; existing blocked/deleted identities and balances are preserved. See [Apple sign-in contract and dispatch](apple-sign-in-contract.md). Historical password/approval evidence is reusable infrastructure, not final Apple sign-in acceptance.


**Standing instruction:** the product owner has authorized the team to keep developing the game through the agreed delivery slices. The delivery manager coordinates all M0–M9 work, queues the next ready bounded packet, and keeps implementation, verification, acceptance and launch authority distinct. Routine work within the agreed scope does not need repeated blanket approval.

## Work and commit cycle

1. Select the smallest ready packet from the existing backlog, recording requirement/task IDs, source baseline, dependencies, exact owning repository/worktree/branch, interface boundaries and test/evidence expectations.
2. The developer implements the packet, runs its relevant checks and commits **all intended slice changes**, including required tests, configuration and documentation. Generated replay fixtures that form part of the slice are committed with their generator/provenance. Credentials, caches, installed dependencies and disposable build output are not deliverables.
3. If agent access to Git metadata prevents a commit, immediately provide the coordinator the changed-file manifest, intended commit message, checks and limitations. The coordinator makes and verifies that commit in the correct isolated branch. Do not leave a delivered slice uncommitted merely because the child cannot write metadata.
4. QA independently checks the exact candidate revision and records actual executed methods, results, defects and environment limitations. QA evidence/documents are committed as their own bounded verification slice where ownership requires it.
5. Corrections are a follow-up commit linked to the defect; rerun the affected checks and actual required retest. A source fix and passing unit suite do not erase an outstanding browser/device retest.
6. Integrate reviewed slice commits into the designated delivery branch, preserving unrelated work and recording resulting commit. The delivery manager updates task/criterion status and immediately activates the next ready packet. A slice can be integrated for further verification without being marked fully Accepted.

Each commit uses a concrete subject and descriptive body stating the changed behavior, requirement/task IDs, validation and material limitations. Before every commit confirm the repository/worktree and intended diff. Verify commit creation and clean intended file state; distinguish a local commit from a remote push. The user's standing instruction requires commits; it does not itself require publishing or deployment.

## Current integrated status — checkpoint023

Paired native C2/client C3 source and independent QA are committed at9faa741. C2 source06c71c4→9dcec54 and QA2feab33→5d467ba independently pass68 integration/103 legacy-CAS/150 goldens; C3 source062f893→2ef7b80 and QA1ec272e→9faa741 independently pass75 units/14 critical browser cases. Developer affected compatibility/build/SDK results remain attributed in the exact reviews: [native](../qa/next-friendly019c2-native-review.md), [client](../qa/next-friendly019c3-client-review.md).

Root's actual signed-native two-cycle proof final002 passed87 checks, exact full/compact second report, durable active pointer/history, weekly9 and explicit academy signing10, one500 grant/499 credits. Five-file proof82b6961→168efab and independent audit66b9c7c→804f7f5 are committed. [Observed proof](../qa/next-friendly019-native-wire-journey.md) and [independent audit](../qa/next-friendly019-native-wire-independent-review.md) preserve synthetic provider/memory credential/no pending-response fault/UI limits. Earlier001 passed its normal-shaped data; tightening the final queue oracle was a test improvement, not an observed runtime defect.

Current source9faa741 Xcode Beta Debug build succeeded and installed executablef08c959f.. plus21 bundled assets matched the build. Fresh controlled UI fixture18817/backend13be5b8 has no native account or career yet. Current-target screen verification is **BLOCKED: Mac locked, explicit unlock request pending**, with zero new-target screen actions. No second-cycle watched UI or Keychain acceptance follows from build/install/87 Foundation checks. The [build/install record](../qa/next-friendly019-paired-build-screen-gate.md) and [independent byte audit](../qa/next-friendly019-build-gate-independent-review.md) are committed (root4c45cf9→4e77e6d, QA4e0abb0→5b40a92). Source archive, actual build log, built AND installed executable and the complete21asset inventories match; initial native account/identity/career/grant state is empty, without asserting the users table itself is empty. The earlier installed733 [controlled GUI journey](../qa/native-connected021-simulator-journey.md) and [independent audit](../qa/native-connected021-independent-review.md) remain valid for that first-cycle happy path and completed-outcome actual Keychain restore only.

## Active next delivery

Backend THIRD-FRIENDLY-020A is active in a NEW isolated gaffer-thirdfriendly020 worktree from13be5b8 after exact contract/golden QA. Additive UNWIRED projectThird handles strict-2/round3/slot2/date league−2weeks/human-home. Existing production project MUST retain its-2 rejection; preserve old first/second goldens/history. Four paths only: helper, unit tests, synthetic vector append and runbook. No writer/reader/route/schema/native/client widening. Later authority must derive the prior SECOND cycle, not earliest first history.

[Pending native match proof](native-pending-match-proof-packet.md) is the next failure-variant contract/test preparation: actual native controllers, durable process boundaries and exact public receipt with one attempted command, zero/one upstream forward. Independent contract QA precedes implementation; production files and root's five-file wire proof remain untouched. Current watched UI stays highest priority when unlocked; independent source work continues. Keep userOffice18801 and fresh UI18817 fixtures unchanged. Commit every completed code/fix/QA slice, no push/deploy.

61 tasks/183 criteria and199 captured reference hashes remain. Live Apple authorization/signing, physical devices, installed-app pending faults, reinstall/discovery, MySQL concurrency/accessibility/performance and wider game families remain open; no whole JOURNEY-001/milestone/release acceptance.

## Approved dependency audit — owned release gate

The exact Composer audit reports23 advisory entries across4 preexisting packages:laravel/framework, symfony/http-kernel, symfony/mailer and symfony/routing. It reports none for the added JWT7.2.2. Existing lock versions were retained, so this is not a clean audit or a claim of new vulnerabilities introduced by JWT. Backend owns concrete version/exposure triage and a narrowly scoped remediation proposal; QA verifies the final lock/runtime/security evidence before TASK057/060/release recommendation. Root/product owner records any required remediation scope/exception; no unrelated upgrades are performed under the JWT approval. Preserve the sanitized audit artifact/provenance with the dependency slice and do not block independent controlled source/runtime work unnecessarily.

Commit every completed code/fix/evidence slice using root exact metadata fallback. No push/deployment or final store release is authorized here. No full task/milestone/JOURNEY001 is accepted from these bounded checks.

## Acceptance and escalation

Mark Planned/Ready/In progress/Ready for QA/QA verified/Accepted from actual evidence. Current partial implementation does not imply whole-task acceptance. Record criterion-level passes and open gates with environment owner. Only escalate a material promised-scope change, significant cost or genuine required user decision; resolve routine choices within the team's authority. Final submission/launch still requires the product owner's explicit release authorization under TASK-061.

## Integration checkpoint

Every completed slice is committed locally in its owning isolated branch and reviewed before integration. Root performs the exact scoped commit when child Git metadata access is denied. The integrated full-client and QA revisions are `db3f990` and `8183c43`; backend commits remain in their isolated web branch. No remote push, production deployment or store submission is implied. Subsequent packet records must retain exact candidate hashes and attributed execution rather than replacing earlier evidence with an unsupported broad pass.

## Historical next packet coordination checkpoint

[Next bounded packets](next-packets.md) define NATIVE-BRIDGE-005 and API-CAREER-PROOF-005 after the current nativepolicy/schema slices commit. Backend/iOS received these handoffs; they continue in isolated ownership without a new blanket approval. [Backlog statuses](backlog.md) now show exact partialexecution instead of obsolete initialplanning blockers; no criterion text or whole-task acceptance changed in this metadata update.

## Historical checkpoint006 integration handoff

The [dispatch queue](dispatch-queue.json) records the corrected receipt and journal commit identities. StandaloneLoadFlow and its QA record are committed; iOS has activated the typed private session port, followed by its actual controlled wire proof. Adapt only the deliberate load/resume user path afterwards; do not unlock all source-client commands. Backend may inspect the next exact match-intent contract read-only while current proof runs. Continue all ready scope without repeated blanket approval and preserve original acceptance criteria.

## Historical checkpoint012 critical path after DEC013

Implement Apple-only registration/session via APPLE-AUTH-014 alongside existing load/match safety work; no password-prefill product work. READ012 synthetic fixture6521640 and QA7303388 prove reusable read/transport boundaries. Current Debug inspection QA3bfcb99 is separate; focus CSS has two browser checks but actual corrected native geometry is pending. MATCH013 contract is independently reviewed and bounded firstfriendly writer is active on the isolated backend branch; no writer/public receipt acceptance claimed yet. A temporary fixture may support gameplay work but cannot close the final Apple entry gate or500grant criterion. Commit every completed slice with exact fallback manifest.
