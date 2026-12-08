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

Pinned main `7eb4687384c33c6084ae392ea3d629385a6a2d8e` includes UX017one-action client52071c5/QA41a2854 (39independentchecks) and native413193c/QAb4337d8 (105checks). Only positively received typed200 under the original live action may sequence exact latest receipt/fenced nativeack/freecontinuation; all uncertain/lost/failedreceipt paths keep explicit recovery. These tests are not actual connected native Office/Keychain/runtime acceptance.

Apple server744a39f and actual signed synthetic HTTPfeac6b9/QA8516d56 are committed. Backend DEBUGsignednativefixture7ef0587 and QA8ee316d→7eb4687 passed root16actualHTTPsmoke checks:500→499/freeunchanged rows/returningnoregrant or reseed. This is controlled provider/HTTP fixture evidence, not actual Apple/provider/native Security/UI. iOS owner is implementing the separate DEBUGsimulator private-env Security signer and badge with no Release selector. Maclocked/userunlockpending blocks UIcalls only; independent source continues.

## Checkpoint017 active assignments and next gate

[016B/016C handoff](native-match-admission-and-interface-handoff.md) pins exact ownership and atomicity/DTO criteria. match_developer owns only new NativeFirstFriendly016A in its .codex worktree; iOS owns current DEBUGfixture then shared native host/broker/admission after freeze. Root activates the named client developer only after exact match/core/native action/reply DTO is agreed and handed to QA. No overlapping shared-host/client/core edits.

Pure016A currently has developer121checks reported; duplicate/process/race/latest-observation work continues and no independent acceptance is claimed. Native/core owners prepare the small perorigin/account shared load+match admission design now: durablecheck+intent creation and finalpermit/ack fences, deterministic lock order/no lock across asyncnetwork, crossprocess tests and durablelatest-observation invalidation. A transientUUID with unchanged persistedbytes is not a crossinstance stale-ack fence. This requested regression is a design item until actual candidate results exist.

Next controlled runtime is DEBUGnative signedtestcredential→actualserver500→load499→realOffice→firstfriendly receivedfullreport/Retro. It is explicitly synthetic provider trust; never a shipped arbitraryissuer or public credential endpoint. Lostfullframes use honestcompactfallback, never reroll. Following firstmatch: actualweeklyledger→requiredrenewal/academyFIX-J02choices→savedOffice. Do not call firstmatch/gallery/Office JOURNEY001 complete. ActualApple/signing/Keychain/security/device and broaderworld/concurrency/release gates remain open.

Source/model checks are serialized through root when heavy; no compiler is implicitly reserved. Commit every completed code/fix/evidence slice or send exact root Gitfallbackmanifest. Full61tasks/183criteria and immutable references remain unchanged. No remote push/deploy is assigned.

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
