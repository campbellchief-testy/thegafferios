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

## Current integrated status — checkpoint019

Pinned main `edadceb690a64af95735a54ba461e11e9cd990a0` has weeklynativehost2c45d24/QA0a37ebf paired with client797357e/QAb5758c1 and recoverytest31ac7e1. PureDecision8b44e77/QAa04b086 independentlypassed243checks,5goldens and3actualpayloaddecodes. Backenddecisionruntime313281f/rootQA1222c73 and the a23schema correction are reviewed. ClientDecisionda57ade/QAee3b4c2 is committed on its branch **only**, intentionally held until native Decisionhost's final tests/SDK/QA and paired integration; initial51sourcechecks are not final acceptance.

Coordinator native realHTTP39checks against immutablebackend41e1095 passed signedtestregistration500→load499→match2/fullframes+compact→weekly3/actualledger+witness/free recovery, with memorysecret storage. This is actual Foundation/HTTP, not actual systemAppleprovider/Keychain/watchednativeGUI. Coordinator XcodeBeta Debug BUILD SUCCEEDED onedadceb with21asset hashes; it has not been installed/UIobserved in this checkpoint. UserexplicitlystillMaclocked: noCUA; independent code/QA continues.

SignedFIX-J02 Python49checks with backendfixture41e1095/QAac69626 establish open2→match3→weekly4→rejectedrenewal5→agreedrenewal6→explicitacademyretain7→savedOffice,499credits/onegrant and returningnoreseed. This is controlled signedprovider/backendHTTP, not native wholeFIX-J02. Originalwebcheckout was coordinatorverifiedclean at3b755533;199immutable references remain unchanged.

## Finish active first-playable integration first

1. Native Decisionhost owner completes boundedtests/SDK/freeze; independentQA verifies exact candidate. Pair only then with the alreadycommitted clientDecision branch; do notdescribe the client as integrated early.
2. Backend financial-loss testinfrastructure8helpers is frozen. The first hostpass was held on a testoracle negative accepting agreedattempts0; corrected5purecases pass and the corrected host run is pending at this checkpoint. This is a proof-oracle correction, not a production/runtime gamebug or an actualHTTPpass. Freeze/review/commit exact final evidence after successfulrun.
3. After the Decisionpair, root extends actualnativewire to the entire FIX-J02 and rebuilds the currenthost. Require exact real ledger/receipt/latestack/due-source witness/versionprogression and explicit rejected→agreed/academychoices/savedOffice, with ownedcredit499/onegrant. Actualprocessfault/Keychain/provider/UI/watchednative and targetdevice cases remain separately open.

No fullJOURNEY001 acceptance follows from a build, Pythonbackendjourney, firstmatch, coretests or currentFoundationpartialpath. Keep actualweeklyledger→explicitrequiredrenewalacademy→safelysavedOffice gate and all61tasks/183criteria.

## Next queued packet after first-playable source handoff

FOLLOWON-FOOTBALL-019 is **read-only contract inspection**, then exact bounded assignment, not an implementation distraction now. Review the smallest nextfriendly-3 progression using existing engine/report, attributedmatch receipt, source-boundweekly/decision wrappers and percareer native duebinding. Identify every firstfriendly-4 hardguard, retainedhistoricalreceipt/version/clock dependency and pendingdecision block; propose precise files/fixtures/tests to extend one family without weakening firstfriendly/legacy safety or rerolling. Backend then iOS/client/QA own their exact scopes. League/cup/playoff/season-final attribution remains later distinct work. Nativecreate/QuickStart/manualsave/delete and the widerfootball/market/finance/livingcareer/commerce/release backlog remain in scope with original gates; they are not silently dropped or enabled by genericPOST.

Sourceinspection can begin after activeDecision/financialproof handoffs free a role. No new broadframework, dependency, productdecision or renewedblanketpermission stage. Commit every completed code/fix/evidence slice with exactrootfallback; localcommits only, no push/deploy.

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
