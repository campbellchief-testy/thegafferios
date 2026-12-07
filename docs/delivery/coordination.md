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

## Current integrated status

Pinned main `8897ee3beccb7130e4488b2950f5e1f5a386d887` includes native Apple UIeed0aac/QA0d48b4a (67independent driver checks), LOAD015 client877379b/QA8897ee3 (36postfix affected checks and exact provenance), and providerf064d8e/QAdf82282 (53cases/166assertions). Prior pure/typed-broker and match HTTP proofs retain their exact scope. One real server controller feature1case/26assertions demonstrates an active new account and500wallet; the full9case/schema/nullable-profile compatibility vertical remains under development. These feature tests are not actual signup CSRF or live Apple provider proof.

Actual current native Debug build/install on sourceeed0aac passed with21hashes. CUA/current-target interaction is held by the locked Mac with user unlock pending; no current Apple signup, real Keychain, loaded Office or native match acceptance is inferred. Independent code/source work continues without waiting for GUI access.

## Checkpoint015 executable next work

- iOS finishes the active Swift LOAD015 owner/typed bridge, final-dispatch fence and journal-ack atomic fence hooks. Client adapter is committed and independently reviewed; freeze exact native DTO/hashes and perform bounded regression before host integration. No loadedOffice/debit/runtime claim until actual controlled run.
- Backend completes real controller/identity/wallet vertical and schema/nullable compatibility after the independently reviewed provider. Next real controlled HTTPS/loopback-CSRF fixture connects native system-driver test seam to actual signed synthetic tokens/server handlers: new500/onegrant → ordinaryload499/freeunchanged → ownedOffice. Its test-only trust configuration is explicitly stub, not live Apple/signing acceptance. No production keys/identity/team mutations or shipped arbitraryissuer bypass.
- [NATIVE-FIRST-FRIENDLY-016](native-first-friendly-integration-packet.md) is ready for independent source preparation.016A reuses CORE010 exact bytes and immutable matchreceipt in a small match-specific durable core;016B typedport/admission follows sharedloadhost ownership handoff;016C actualPlayerGame selection/preview/report/renderer adapter follows exact DTO freeze;016D coordinator/QA actual controlledloss/restart/replay. No general framework, generic POST, regeneration or outcome change.
- Pending native load/match admission must be atomic across scenes/processes, not two stale file reads. Compact immutable report after response loss cannot produce fullframes: use actual honest compact fallback and keep watched-replay evidence separate. Firstfriendly-4 only; MySQL/otherfamilies/native fullmatrix remain follow-on gates.
- The next journey slice after this match is genuine weeklyaccount settlement and explicit renewal/academy commands using existing services. FIX-J02 accepted/rejected/retain/release actions and savedOffice must be independently evidenced. First match/gallery/Office is not JOURNEY001 completion.

Each source/DTO/host/client/fix/evidence slice is isolated and committed with exact root Git fallback. Existing61tasks/183criteria, Apple-only autoactive500once product decision, original web policy and immutable evidence remain unchanged. No full milestone or launch/push/deployment is accepted.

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
