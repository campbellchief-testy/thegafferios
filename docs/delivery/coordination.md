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

## Current integrated status — checkpoint020

Deliverydocsbaseline `669a52f0dddbc00dfb53fe58b942b599f7dda25a`; installedruntimesource `733c2626795c6ee2d883e531736e30e296098d12` includes pairednativeDecision/client, navigationfixbad0167/QA153b463, and correctedfootercompileaccess733c262. The first153b463build failed and was notinstalled; its log is preserved. Correctedcommitted733c262XcodeBetaDebug **BUILD SUCCEEDED** and is nowinstalled: executableSHA25683af4c0dbcbacf11bfb951fc020e1ada2e385dc33969202d590e113317ba8d62 and7bundledassetsverified againstbuild. Earlierbuildhad21verifiedassets; no cause is inferred. GlobalCSS44b4a8e.. andMatchViewerCSS4342bd19.. match previousweeklybuildbytes. This does not prove visualparity or watchedcurrenttargetgameplay.

[Current build/install record](../qa/connected020-simulator-build.md) pins the exact artifacts and prior failed build. CUAgetApp then reportedMaclockedagain; unlock/keepawake request ispending. No current733c262targetscreeninteraction or fulljourneyacceptance. EarlieractualGUI7820777 installededadceb21asset/exechashes remainsvalidpartial: syntheticnativeApplebutton500, explicitload499/head2/WKMyClub, saved-sessionfreeRefresh499/no4002. It is not reassigned to the newerbinary.

## Verified native HTTP and final source integration

NativeFIX-J02sourcebff734a/review29a269f passed59actualprivateFoundationHTTPchecks with memorycredentials, synthetic signedAppleprovider and oneprocess: register500→load499/open2→firstfriendly3/fullspatialreport+compact→weeklyledger4→explicitrejectedrenewal5→newofferusingupdatedpublicquote/agreement6/onefee→explicitacademyretain7→freshDecisionownerlatest7/allsevenpublicprojections/queues0/logout. Default39checksremainpassing. Backendsource41e1095 and allnative/backend/evidencehasheswereverified. This is actualnativeHTTP, not watchedWKWebView, appKeychain, processloss/reinstall, liveApple or complete nativejourneyacceptance.

Navigationninefilefixbad0167 andindependentQA153b463 passed54unit+5browsercases: actualFIX-J02twopendingoffersremain and supportedContinuegoes toactualteam/preview/kickoff; unsupportedreviewtruthfullydisabled. No offerautoapproval/backendmutation. Currentinstalledbuildincludesthisfix butactualGUIafterfixisnotyetobserved.

Financial065f79e/QA9b30884 arecommitted:103HTTPresults,6actualsocketdrops and5pureoraclecases; earlier6pure shorthand wasincorrect. Retain originalnegativeoracle evidence as testinfrastructurecorrection, notruntimefinancialbug. PairedDecision97host/129client and other sourceproofs retain exactscope. Full61tasks/183criteria and199immutablerefsunchanged.

## Immediate remaining gate and next read-only work

HighestprioritywhenMacunlocks: observe this exactinstalledcurrenttarget through actualwatchedfirstfriendly→realweeklyledger→explicitrequiredrenewalacademy→savedsafeOffice, recordingexactbinary/fixture/input/versions/ledger/outcomes and anylimits. ActualKeychain, provider, processfault, device/security and requiredvariants remainseparate; no wholeJOURNEY001 is accepted by thischeckpoint.

Read-onlynextfriendly-3contractreview is nowauthorizedafterfirstplayablesourcehandoffs. Produceconcrete proposedbackend/native/clientscopes, receipt/clock/percareerdue-binding/pendingdecision guards and fixtures/tests, withoutimplementing. CurrentGUIgate outranks follow-onwork. League/cup/season/create/save/market/commerce remain fullbacklogscope and distinctfuturepackets, no genericPOSTshortcut. Commit completedslices/rootfallbackonly; no push/deploy.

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
