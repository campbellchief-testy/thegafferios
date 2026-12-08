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

## Current integrated status — checkpoint025

**Controlled two-cycle simulator GUI and normal completed-outcome restart PASS** on actual installed source7db183c, immutable backend13be5b8. [Coordinator observations/screenshots](../qa/native-gui024-journey.md), [independent audit](../qa/native-gui024-independent-review.md) and sanitized evidence distinguish initial9faa fresh-load UI500/weekly-unverified (server correctly499/head2) from corrected7db free recovery. Serialization fix ce0189b→9d50fd4 and [independent review](../qa/native-status-serialization-review.md) precede the observed native retest; no repeated paid Load.

Actual first My Club3–1Hibernians → weekly4 → explicit rejected renewal5 → NEW146000GBP/week agreement6 → retained trial7 → actual second Anderlecht1–0My Club match8. Injury selection guard/assistant correction and actual Retro motion/pause/MAX were observed. Second accounts used explicit Resume saved weekly accounts, then real accounts/transfer roundup9 and explicit Sign as youth10, saved Office0/0/499. This honest recovery path is not relabelled an automatic success route.

Normal terminate/relaunch used actual native Keychain AccountRestore → Resume savedcareer → Resume saveddecision → signedOffice0/0/499. All seven backend row hashes AND effects remain exactly equal at head10/499/one500 grant;28 journal files and16 retained first-cycle/older-fixture files are unchanged. Actual build/install executable726cd027.. and21assets match;12 existing journals survived installation. No raw saves, secrets or command-root paths are included in public evidence.

The earlier locked-screen gate is superseded only for this controlled happy path. Synthetic provider is not liveApple/signing; pending native network/process faults, reinstall/discovery, physical devices, accessibility/performance, MySQL concurrency and wider football/game families remain open. No full milestone or complete JOURNEY001 variant matrix is accepted. Backlog progress metadata is updated without changing61 task IDs or183 acceptance criteria.

## Pending-match process boundary — verified bounded proof

Actual [pending021 proof](../qa/pending-match021-http-proof.md) and [independent audit](../qa/pending-match021-actual-independent-review.md) are committed (source4b2254d, proofa68a1d6→5b6fe63, QAba07612→65754ae). Two independent fixtures, six native executables, three actual SIGKILLs and100 relay calls preserve the original native command identity. Before-forward: one physical match attempt/zero upstream forwards, head2/wallet499, still unknown across restarts. After-commit: one attempt/one forward/valid200 withheld268008bytes, head3, latest explicit acknowledgement then honest free compact recovery. Stale/pre-Check Resume/Confirm,503/malformed/view/account/outsider guards and clean teardown passed; one500 grant and499 remain. No automatic retry or new key.

Actual execution is attributed to the iOS/coordinator actor; independent QA audited source, artifacts/counters/process exits and sanitized extraction without rerunning. Memory credentials plus fresh authentication in separate executables do not prove installed-app pending-outcome/Keychain-fault recovery.001 stopped on a missing ignored frontend artifact before any fixture command;002 passed before-forward and after-commit negatives then found a harness outsider-bootstrap omission. One reviewed test-only call corrected it before full003PASS. No production defect or lost-response full-frame reconstruction is claimed.

## Active next delivery and preserved ownership

Backend020A unwired helperc9bab16 and020B runtime0317b7c are committed in their isolated web branch. Independent runtime QA893bba5→78408f5 passed new7/185 and4compiler6tsc; existing96/918 andlegacy2/151 remain developer-attributed. Third admission requires the exact current financial head from prior SECOND source, explicit exhausted-academy choice, original owned immutable receipts and old history. Actual third HTTP/native/UI/MySQL gates remain separate.

Backend THIRD-HTTP contract preparation is active in isolated gaffer-thirdproof020 from78408f5, targeting pinned0317b7c. New proof-tool scope preserves root's two-cycle/signedwire/GUI files and requires explicit release10→third11/weekly12, actualCSRF/ownership/history/nonce/no-debit proof. Native020C is READ-ONLY contract preparation: strict prior-3/round2 humanaway→target-2/round3 humanhome/dateleague−14, count2indexed history, currentfinancial/localack/witness/pending/view fences. Native/client implementation waits actual thirdHTTPQAcommit; no range-only guard widening.

Current GUI backend13be5b8, saved Office18817 and older18801 remain untouched. Commit every completed code/fix/QA slice; no push/deploy/release.61 task IDs/183 criteria and199 frozen references are unchanged. Continue remaining scoped device/provider/installed-pending/reinstall/accessibility/performance/football-family gates without treating these bounded proofs as whole-game acceptance.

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
