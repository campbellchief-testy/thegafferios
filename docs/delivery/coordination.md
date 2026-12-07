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

Pinned iOS main `25ed0adbedaa9a1ccbe90f4552c43454fedcd0c8` includes DEC013 product docs9515ecb and independent criteria QA159873d, actual bounded focus correction QA895d7a0, and MATCH013 implementation QA8de6d9d→25ed0ad for isolated backend0d26bd0. Full61task/183criterion catalogue and completion gates are unchanged by this status update.

MATCH013 is accepted only as the independently checked firstfriendly-4 server capability:30tests/153assertions plus3compiler cases/5compiler invocations,18source hashes. BUG007 corrupt-header false completion was reproduced red and corrected green. Other keyed match families reject before simulation; legacy unkeyed compatibility remains. Actual HTTP/socketloss, MySQL concurrency, season-final/other families and native/app submission remain open. No general game-write unlock follows.

WIRE010 code9d7f0e7 and QAe10e970 remain committed bounded actual private-port/temp-journal proofs, using a mock secret store. FOCUS011 now has actual corrected native geometry/input evidence and independent QA895d7a0; the defect is closed only on that pinned candidate. Incomplete automation text delivery was not proved to be an app search bug. Do not repeat unchanged focus tests as a substitute for the next connected-career work.

## Checkpoint013 next ready assignments

| Packet | Exact owner/scope | Testable handoff and gates |
|---|---|---|
| MATCH013-HTTP-LOSS | Backend in isolated backend-live branch extends existing guarded server/relay/probe and focused harness tests/runbook only; root owns serial host execution, QA independent source/evidence review | Use APP_ENV=local, real middleware and owned temporary SQLite. Distinct actual careers/accounts for ordinary success, before-forward and after-commit socket loss at firstfriendly-4; no unresolved case is retried under a new identity/version. Record caller attempts, upstream0/1 forwards, actual socket loss markers and matching exact nonce/canonical intent digest/public receipt. Independent private effects oracle verifies exactly one committed match/head/snapshot where forwarded, unchanged load-credit ledger/wallet, and no mutation/head repair from receipt GET. Failed/absent/503corrupt/mismatched/other-owner evidence remains unresolved; balance/report-local IDs are insufficient. Preserve historical serve/proof modes; no new runtime writer, generic proxy or native command exposure. Freeze exact files/hashes then root run, QA, commit. |
| APPLE-AUTH-014A | Backend+iOS exact contract review, DM coordinates semantics; QA verifies DTO/replay/500matrix | Native draft work/apple-auth014/native-wire-contract.md hash1e23d469 and nonce-vectors.json7ab34ea7 are proposals, not endpoints. Converge canonical43-character base64url nonce/state and SHA256 of exact nonce UTF8 text, purpose separation between harmless challenge preparation and uncertain dispatched exchange, typed201/200/errors, encoded16KiB cap, nullable profile and500once atomic grant/schema/deletion boundaries. Review existing server/migration/key/session compatibility and signing/resource gaps without changing product policy. |
| APPLE-AUTH-014C next bounded code | iOS after014A backend+QA freeze owns pure DTO/nonce/state/cancellation coordinator with injected-driver tests; no app capability/account/project or WebKit mutation in this core slice | Shared byte vectors, strict limits/booleans/nullable profile, cancel-beforeexchange/no effects, stale attempt/epoch/view no submit, lost exchange uncertain/no automatic reuse, matched identity then fresh wallet authority; domain journal never cleared. Actual AuthenticationServices UI/provider/Keychain/signed-target500 cases remain later independent gates. |

The existing backend AGENTS.md line31 explicitly requires approval before dependency changes. Backend must first propose the exact JWT dependency/version, need, alternatives and compatibility/security checks. No Composer manifest/lock change or package installation until recorded repository approval for that concrete proposal. This is a dependency-specific gate, not a request to reapprove Apple sign-in/autoactivation/500credits or pause independent HTTP/contract/source work.

The native/system Apple-only entry and server-verified new-app500 allocation remain the final product path. Password fixtures are reusable infrastructure, not final authentication acceptance. Continue deliberate load/resume and match safety work toward real selection/replay/weekly ledger/explicit decisions; no full first journey is accepted. Commit every completed code/fix/evidence slice; root exact Git fallback applies. No push, deployment or store submission is assigned.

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
