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

## Current integrated status — checkpoint021

Deliverybaseline `1628956bf803d92d6fa3244049fee70accb3b6b0` includes coordinatorrecord7bc7ab7 and independentQA14c929f→ea80311 for the **controlled native simulator happyjourney and normal completed-outcome restart PASS** on installed733c262. [Observed journey](../qa/native-connected021-simulator-journey.md) and [independent audit](../qa/native-connected021-independent-review.md) pin executable83af4c0d../sevenassets, exact publicreceipts and sixnamedapp command/indexfiles. This evidence is now actualnativeGUI/Keychain completed-sessionrestore, not merely the earlierheadless59checks; it is not actualliveApple/pendingoutcomefault/reinstall/physical/widergame acceptance.

One explicit native syntheticApple sign-in registered500, one paidload left499/head2, and realContinue reached selection/newspaper/preview/teamsheets and actualRetro match with motion/goals/celebration/pause/3x/MAX/injurypause. Retained FINALreceipt is **3-1**;3-0 was a48-minute mid-match observation. Actualweekly cashflow advanced500000000→471355837 withfourrows. Explicit500GBP/week three-year offer rejected atattempt1/no fee; a NEW explicit109000GBP/week three-year offer withupdated58723431minorunit fee agreedonce, cash412632406. ExplicitContinueTrial retainedtheacademyplayer, bothrequiredqueues0/0, savedManagerOffice499/version7.

Normalterminate/relaunch→Restore savedApple session used actualappKeychainpath, then Resume savedcareer correctly prioritized latestDecision and explicitResume saveddecision returnedOffice0/0/499. Backendtrackedfields/seventablehashes wereunchanged acrossrestore: one500grant/head7. Five completedoutcomes3/4/5/6/7 andlatestindex7/checksumsverified; noKeychainsecretread. This passes the controlledhappy/normalcompletedackrestart subset, not allJOURNEY001failure/devicevariants or fullproduct61task/183criterion acceptance.

## Active next delivery — safe isolated019B contract first

Backend019A exactfourfiles committed6b915cf in NEWisolatednextfriendly019worktree; independent41puretests/54assertions andsynthetichashfamilies QA120bde7 integrated1628956. [QA scope](../qa/next-friendly019a-review.md): suppliedsnapshot slotconsistency only, not originalDBrow/account/UUID/version/header attribution. No productionwriter/route/native/clientwidening.

[Staged019 assignment](next-friendly019A-assignment.md) now activates backend019B **exactcontract/file/testpreparation** plus independentQA in the isolatedbranch. Resolve originalrow metadata, actualnextfixture-3/round2/currentinterval/requiredqueue and priorcycleclosure authority from realpersistence; no JSclock/head inference oracceptedunhashedfields. Inventory includes MatchReceiptService, MatchSummaryService andweekly directslot0readers. PreserveGUIpositive041/originalliveweb/installed733 source. Only afterindependentcontractreview does DM/root issue runtimewiringassignment, then nativeactivecycle-retention/clientDTO scopes; no simpleguardflip/reset/delete/autoPOST.

Keepfixture18801running for the user'sinstalledOffice; no otherappmutation in thischeckpoint. Actualpendingnativeconnectionloss/processkill, reinstall/discovery, liveApple/signing, physicaldevice/accessibility/performance, MySQL/otherfootballfamilies/create/save/market/commerce/widergame remainownedgates. Localboundedcommits+QA/rootfallbackcontinue; no push/deploy.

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
