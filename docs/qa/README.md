# Independent QA — first Apple foundation

**Baseline:** `27cd7e2d591824e22e89175951d32a620ea6e780`. **Role/workspace:** independent QA, `delivery/qa-evidence`, isolated `work/agents/qa`. **Status:** bounded candidate build/regression, source/contract and14replay-fixture checks executed; attributed coordinator browser subset and BUG-001 retest recorded. Coordinator Mac project-build/basic native replay smoke is recorded separately; iOS/simulator/device/full-journey acceptance remains open.

This packet makes the first development handoff executable. It supplements [the complete journey design](../delivery/first-journey-and-qa.md), [backlog criteria](../delivery/backlog.md) and [planning review](../delivery/qa-planning-review.md). It does not replace any acceptance criterion or declare later features implemented.

## First candidate intake

Record the candidate's exact integrated revision; before integration, record candidate path, base revision and uncommitted patch SHA-256 and explicitly label that narrower evidence. Developer handoff must identify delivered TASK/AC scope, build/run/test commands, actual fixtures and reset procedure, configured API/engine/data/report versions, expected results, and known gaps. Do not test a moving worktree without re-fingerprinting it.

A dependency is not proven by its task being assigned. TASK-002 must establish baseline/workspace ownership; TASK-003 records support/environment and measurement protocol; TASK-004 agrees current contracts; TASK-005 delivers actual fixtures. Missing hardware or fixture data yields a specific Not run/Blocked result, not a generic pass or a reason to stop independent available checks.

## Checksets

| Case | Task/criteria | Procedure and oracle | Required evidence |
|---|---|---|---|
| QA-FND-001 | TASK-006 AC1–3 | Build candidate from documented locked inputs. Open its real game screen, inspect computed game tokens/monospace and compare against visual spec §2–3. Exercise visible loading/empty/error/pending/completed examples; default starter theme must not make game copy unreadable. | Actual build output, token assertions, matching screenshot with path/revision/settings. |
| QA-FND-002 | TASK-003/006/007 | At widths 320/375/390/430/768/1024/1440 inspect page overflow, cropped title/commands, contained table treatment, focus visibility and named controls. Check software-keyboard/safe-area behavior in the native environment when available. | Browser width/geometry observations; native device checks separately recorded. |
| QA-FND-003 | TASK-007 AC1–3 | Navigate between delivered screens with keyboard and pointer; return from a dialog; verify focus return and no hover-only command. Test touch-equivalent controls without drag. Check large text/reduced motion where implemented. | Steps plus expected/actual observations; accessibility/input screenshots or recording. |
| QA-RND-001 | TASK-008/022/023 | Load immutable report; assert both actual lineups appear, default Retro and stable Whole camera. Inspect footballer limbs/role/surname, home/away/GK kits and stadium. Switch Classic/Follow; saved report/score remains unchanged. | Fixture hash, report/action/viewport/settings and screenshots. No static placeholder claim. |
| QA-RND-002 | TASK-024/025 | Follow pass → shot/save → goal/restart fixtures; correlate event IDs, ball motion, score reveal and net/celebration. Check 1×/2×/3×/Max and reduced-motion timing against exact visual §9 ordered branches. | Clock-controlled checks plus animation clips; physical timing/performance separately. |
| QA-RND-003 | TASK-026 | Replay scored/saved/wide/over/crossbar penalty cases and separate shootout. Check run-up/flight/keeper/reveal path, caption and ordinary score versus shootout counter. | Actual distinct fixture hashes and revealed event/score checks, screenshots/clips. |
| QA-RND-004 | TASK-028/029 | Pause and open delivered tactics/substitution/injury panel; return, background and resume. Verify managed injury is explicit and opponent injury does not create managed choice. Do not expect these controls to change generated result. | Initial/final report hash, cursor/score/panel outcomes; native interruption evidence where available. |
| QA-API-001 | TASK-004/005 | Compare actual routes and schemas against captured OpenAPI/services; distinguish existing behavior, verified gap and proposal. Match real sample report to ViewerReport/action/frame shapes. Separate generated replay-only fixture from authoritative career/API settlement. | Contract review plus fixture provenance; no production mutation or fabricated endpoint. |
| QA-JRN-001 | TASK-010–021/027/030/031 | Execute JOURNEY-001 when real approved account/career exists. Verify ordinary load credit versus free refresh, valid XI, explicit Start Match, compact Full Time, accounts once, real renewal/academy actions and persisted Office. | Exact app/API/ledger/version evidence and agreed physical-device matrix. Not satisfiable by a mock API or route to unfinished screen. |
| QA-ERR-001 | TASK-013/014/029/030 | Lose response before/after commit for match/account/decision/load; prevent mutation retry until saved-state reconciliation; verify at most one effect/debit and free refresh. | Resettable non-production fault cases with before/after saved versions, ledgers and report IDs. |

Case links are coverage, not test results. Every applicable numbered AC gets its own pass/fail/not-run/blocked result, with additional subcases as needed.

## Exact first renderer oracles

- Game tokens: paper `#071208`, panel `#0c2110`, ink `#d9f4d2`, screen `#8df06e`, gold `#ffd15c`, cyan `#69d8db`, line `#37643d`, muted `#8eaa8a`, danger `#ff6b6b`.
- Base game face: `15px/1.4 Courier New`, monospace fallbacks; native font rasterization differences are documented, not a reason to change the type family silently.
- Default player/camera: Retro/Whole. Effects/Crowd/Music initially off. Filters/speeds/camera/style never change authoritative result.
- Ordered timings: scoring/open-play penalty 4200ms normal or 2000 reduced; movement-wait 3200/2000; other critical 2000; routine 2000/speed, 120 reduced/Max. Fixed highlights do not accelerate with speed.
- All three stadium sizes, day/night, source-supplied home/away/third/clash resolution and stable player identities remain required. First spike fixture coverage and full-game gallery coverage are reported separately.
- Geometry ≤2 logical pixels, one-frame scheduling tolerance, 44-point hit regions and stable30fps minimum-device performance are specified targets whose measurement protocol/support matrix TASK-003 must settle; this packet claims no measured result.

## Evidence boundaries

Browser/build/unit checks can demonstrate the candidate's portable presentation and contracts. They cannot prove Apple signing, native bridge, audio interruption, safe areas, simulator availability, physical-device frame pacing, VoiceOver touch use or purchases. Explicit `DEVELOPER_DIR` for the installed Xcode Beta may enable checks; default CLI selection and simulator service access must be investigated rather than called absent.

The QA agent will independently attempt available build/browser/unit checks when the first candidate arrives, record exact results and defects, and retest corrections. Source-reference files stay immutable. No release or store action is part of this foundation packet.


## Follow-on results

See [first foundation review](first-foundation-review.md), [expanded fixture review](expanded-fixture-review.md) and [defects](defects.md). BUG-001 is closed on its exact corrected candidate after attributed coordinator browser retest and independent patch/build checks. BUG-002 is fixed and independently verified on an isolated backend candidate; the immutable captured source still records the original lower-division Euro-finalist size defect. This does not change read-only fixture outcomes or imply full-world acceptance.


[Disconnected transport review](transport-review.md) records89independently passing tests/build and the corrected numeric-ID contract defect BUG-003. Backend BUG-002 has23independently passing regressions plus the original boundary probes now passing. Commit/integration identities are tracked by the coordinator; these scoped passes do not close native account/transaction/full-career gates.

## Subsequent bounded reviews

- [Full PlayerGame source port and fail-closed platform boundary](full-game-port-review.md): independent 191 checks/build and exact 60-file provenance; native secure-context prerequisite remains open.
- [Eight existing API operations and generated nullable types](api-contracts-003-review.md): independent 26 controller cases/184 assertions plus seven compiler cases; BUG-004 map correction verified.

- [Real HTTP session and CSRF review](session-004-http-review.md): coordinator43checks passed; independent source/evidence and cookie-parser review passed; native execution remains separate.

- [Match-input contract correction](api-input004-review.md): independent four controller cases/33assertions and ten compiler cases pass on1dd1828.

- [Real career/save/load credit proof](api005-career-http-review.md): coordinator72actualHTTP checks reviewed independently; cross-owner access denied with BUG-005 envelope mismatch left open.

- BUG-005 corrected candidate: independent eight regression cases/67assertions plus reviewed coordinator72HTTP checks; [exact evidence](evidence/bug005-independent-review.json).

- [Native restricted session core](native004-core-review.md): independent86checks, threeQA-authored fault paths and iOSSDK typecheck; actualKeychain/WK/live/nativejourney gates remain open.

- [Real friendly/report HTTP proof](api006-friendly-http-review.md): reviewed coordinator85checks with25sourcehashes; oneauthoritativefriendly/headadvance, no native/fulljourneyacceptance.

- [Native Foundation realHTTP handshake](native004-live-http-review.md): coordinator14wirechecks andindependentcompile/source/hashreview; mockstoreonly, actualKeychain/WK/devicegatesopen.

- [Native read-only bridge checkpoint](native-bridge-review.md): independent103native/211client checks, build andSDKsourcechecks; actualWK/Keychain/customscheme/nativeUI gatesopen.

- [Fresh bridge Mac UI subset](native-bridge-mac-ui-review.md): coordinatorXcodeMyMacbuild/runtime, unconfiguredsheet/manual/retroplayback observed; independent7source/21assethashchecks, no connectedKeychain/iOS acceptance.

- [Durable load-intent core](native-journal-review.md): independent90realfile/process checks andSDKtypechecks againstshared005vectors; no dispatch/app/network integration.

- [Exact load receipt](api008-load-receipt-review.md): independent17controller/13compiler checks, reviewed corrected99HTTP run and3compiledSwift wire decodes; no native load enablement.

- [Standalone load-flow adapter](load-flow-review.md): independent89 real-journal/mock-port checks and serial Mac/iOS SDK source checks; no native HTTP or app write enablement.

- [Typed native load port](native-load-port-review.md): independent 90 focused and 103 broker checks plus serial SDK source checks; actual backend wire/fault and app command enablement remain open.

- [Guarded native-load fixture source review](fixture009-source-review.md): seven pure boundary tests and syntax checks; actual service smoke and native wire proof remain separate gates.

- [Actual native load recovery wire proof](native-load-wire-review.md): coordinator seven phases/three SIGKILL boundaries and 46 relay calls independently reviewed; no app UI or Keychain enablement.

- [Strict match-intent core](core010-match-intent-review.md): independent 59 cases/273 assertions and 18 vector digests; pure representation/codec compatibility only, no match writer or receipt endpoint.
