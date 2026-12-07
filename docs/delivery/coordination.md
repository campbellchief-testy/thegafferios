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

Pinned main `b7e666c61e8ca8982c8315dd1ef2b5a862dd32aa` includes standalone native Apple DTO/state corefa0393c, independent134checks QA3aa22f1 plus SDK attribution78a20cf, and MATCH013 actual HTTP-loss proof QA atb7e666c for isolated backend6637bef. The match proof passed74HTTPchecks with33hashes and3socket drops; it remains firstfriendly-4, not native match UI/process recovery/MySQL/other-family acceptance. Prior load wire and actual bounded focus correction evidence remains committed. Full61task/183criterion catalogue is unchanged.

The product owner explicitly approved **firebase/php-jwt7.2.2**. Root installed that exact version with all old lock records unchanged; dependencyab8f054 is now committed after8crypto tests/38assertions with119oldlockrecords unchanged; independent dependencyQA is pending before server verified Apple signup/autoactive/atomic500 integration. No unrelated package upgrades were approved. Native private-broker/raw-codec integration is active after its independently checked pure core; actual Apple provider, signed current target, real Keychain and device/journey cases remain open.

## Checkpoint014 critical-path assignments

| Owner / packet | Next executable handoff |
|---|---|
| Backend APPLE014 dependency then server | Dependencyab8f054 is committed after8crypto/38assertions; finish independentQA and preserve119existinglockrecords. Implement frozen Apple challenge/code verification+unique subject mapping/neweligible autoactivation and atomic500 ledger, existing web compatibility and nullable profile. Independent synthetic signing fixtures/realHTTP distinguish stub from actual provider. Original web checkout remains untouched. |
| iOS active Apple typed boundary | Complete private broker/raw-codec routes/purpose/error/account-profile integration with bounded tests and exact manifest; no genericJS credential/POST bridge. Actual AuthenticationServices/host integration follows its own reviewed slice. |
| iOS NATIVE-CAREER-LOAD-015 | Begin source preparation using [executable load/resume packet](native-career-load-integration-packet.md); integrate after current auth file ownership handoff. Reuse actual PlayerGame and oneFlow/Port/Journal; load only by deliberate tap, check exact receipt, explicit latest acknowledgement, free restart/hash resume and separately current wallet. No legacy automatic POST, genericwrite flag or native match command. |
| QA + root | Review exact source/DTO/epoch/journal and controlled signed fixture first, then serialized actual current-target runtime Office/load/loss/restart. Label test issuer/provider/signing seam; do not count it as actual Apple/provider/device acceptance. Keep firstfriendly match journal/replay/real weekly ledger/renewalacademy continuation next on the journey queue. |

The load/resume packet defines exact narrow UI/actions, per-view latest confirmation capability, unknown/rejected blocking semantics, fresh wallet and projection-version race tests. Its source work and controlled runtime gameflow need not wait for external Apple account/capability/production-key resources. Those resources remain owned release/actual-provider gates; they are never silently marked passed. A synthetic Apple fixture is constrained to owned nonproduction trust configuration and must not become a shipped user-selectable issuer or bypass.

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
