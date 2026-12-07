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

## First foundation status

The initial isolated role workspaces are `work/agents/ios`, `work/agents/backend` and `work/agents/qa`, branched from planning commit `27cd7e2d591824e22e89175951d32a620ea6e780`. Commit/integration ownership is with the coordinator when child Git metadata is denied. The current observed candidate includes a green foundation/read-only real-report renderer and minimal SwiftUI/WKWebView host, a35-operation contract inventory and seven source-generated reports, and independent QA records.

Independently executed foundation checks: production TypeScript/Vite build;46 renderer tests;24 exact upstream module/style hashes; seven byte-identical regenerated engine reports/invariant checks;35 operations/44 inspected-source hashes/eight recorded OpenAPI omissions; direct Swift iOS Simulator source-object compilation. These do not close full TASK-004/005/006/008 or first saved-career journey.

The coordinator exercised an actual in-app browser subset: nine green tokens,22 live-pitch players, narrow390px layout and labelled states. It reproduced BUG-001, which loses focus after dossier Escape. iOS corrected post-commit focus restoration for Escape/Close/backdrop and scoped the22-player E2E selector to the live pitch; coordinator actual corrected browser retest has now passed Escape, Close and backdrop with focus restored to View player after restarting a stale Vite transform cache; independent QA is recording this attributed evidence. This is actual browser evidence, not a claim of native/device acceptance.

Native compiler/SDKs exist under explicit Xcode Beta `DEVELOPER_DIR`. Full project/simulator launch is blocked by current CoreSimulator/XPC execution access; CLI Chromium launch encounters MachPort restrictions while the in-app browser can run. Record these as environment-gated methods, never as absent runtimes or a substitute native launch pass. Continue independent fixture, transport, contract and source checks while access is resolved.

## Current readiness and next queue

| Packet | Owner / scope | Dependency / handoff | Acceptance boundary |
|---|---|---|---|
| FOUNDATION-001 integration and BUG-001 retest | Coordinator + iOS + QA | Current code, contract, fixture and QA changes committed/integrated with exact revisions | Corrected focus paths tested in actual browser; full native/physical-device/first-journey gates stay open |
| API-FIXTURES-002 | Backend; only its iOS fixture generator/reports/verification/docs | Existing source/fixture protocol agreed; preserve original seven reports | Actual-source small/medium/day/night/clash cases plus clearly labelled derived legacy fallback; deterministic regeneration/hash/bounds/score assertions; no accounts/transactions claimed |
| IOS-TRANSPORT-002 | iOS; `app/client` platform/API boundaries and focused tests | Existing35-operation/envelope inventory; activate after integration baseline sync | Typed defensive error parsing, explicit pending/unknown/reconcile states, free GET saved-career refresh distinction, no automatic mutation retry or invented native endpoint/token. Preview stays read-only until auth/transaction prerequisites pass |
| QA-FOUNDATION-002 | QA independent integrated-candidate review | Exact new commit, fixed dialog fingerprint, root browser observation if environment still blocks QA browser | Re-execute applicable checks; record actual evidence owner; maintain source-versus-browser/device distinctions and open limitations |
| API-CONTRACT-003 | Backend in separately isolated live-web worktree, exact scope activated by coordinator | Fixture slice committed; inspect current live revision and obtain scoped write access | Add eight observed operations to OpenAPI/generated types and schema tests only, preserving routes/runtime behavior; web contract/frontend checks; never mutate archived source snapshot |
| SESSION-CONTRACT-004 | Backend+iOS+QA shared contract decision | Inventory proves current cookie/CSRF and absence of native bearer/refresh/outcome lookup | Compare secure tested cookie transport versus dedicated device sessions and choose actual route/request/error/revoke/credential contract. Then coordinator assigns bounded implementation files/tests; no placeholder bearer support |

The delivery manager advances later packets when their actual dependencies are satisfied, continuing through Office/save/selection/report integration, markets/competitions/finances/living career, commerce and release verification. Keep the first journey's real weekly settlement and renewal/academy handlers in its vertical slice. An environment blocker affects the corresponding criterion; it does not stop unrelated ready work.

## Acceptance and escalation

Mark Planned/Ready/In progress/Ready for QA/QA verified/Accepted from actual evidence. Current partial implementation does not imply whole-task acceptance. Record criterion-level passes and open gates with environment owner. Only escalate a material promised-scope change, significant cost or genuine required user decision; resolve routine choices within the team's authority. Final submission/launch still requires the product owner's explicit release authorization under TASK-061.

## Integration checkpoint

Backend slice committed on its isolated branch as `cd8277a` and integrated main as `7e5e9ca`; iOS foundation committed as `cb22c9a` and integrated main as `d06135f`. Root performed commits because child Git metadata was denied. QA verification/fix records are the next commit. IOS-TRANSPORT-002 can activate from this integrated code baseline while API-FIXTURES-002 continues in its independent workspace.
