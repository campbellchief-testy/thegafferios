# Observed foundation defects

## BUG-001 — closing the dossier loses keyboard focus

**Severity:** P2, keyboard/accessibility defect. **Owner:** iOS developer. **Status:** closed on the exact corrected candidate after independent source/build/regression checks and coordinator actual-browser retest.

**Requirement/criteria:** TASK-006/007 accessible dialog and keyboard behavior; QA-FND-003; visual specification §3 (focus handling and clear return destination). The supplied foundation E2E case expects focus to return to View player.

**Candidate:** pre-integration iOS worktree at baseline `27cd7e2d591824e22e89175951d32a620ea6e780`, `app/client/src/App.tsx` SHA-256 `502c1df62833fff8eb3991a0eab2081003b1bd508c06163273a73248ea7ccbc2`, matching the archived independent QA candidate. Coordinator observed the actual running page at localhost:4173 using the in-app browser. QA reviewed the matching source; QA did not independently execute that browser session.

**Reproduction:** open Foundation → select View player → confirm dossier and Close focus → press Escape.

**Expected:** dossier closes, background is interactive and keyboard focus returns to View player.

**Actual:** dossier closes, but the active element becomes BODY instead of View player. A keyboard user loses the interaction's return position.

**Cause confirmed by source review:** the Escape/close handlers call `.focus()` while `<main inert={dossier}>` is still inert in the current DOM. React has not yet committed the state change removing inert, so the invoking background button cannot accept focus at that time.

**Fix acceptance:** restore focus after the close commit removes inert; preserve initial dialog focus and inert background while open. Exercise Escape, visible Close, backdrop dismissal, reopen and keyboard traversal. Do not solve by leaving background interactive behind the modal. Run the focused browser case and independent regression/build checks on the corrected candidate, then record exact post-fix fingerprint and observed focus target.

**Evidence:** coordinator's actual in-app-browser observation reported to QA; matching pre-fix source fingerprint above. Runtime retest passed for all three dismissal paths on the exact corrected source fingerprint; see the retest record below. This record is an observed application defect, not an inference from an unavailable browser test.

## TEST-FIX-001 — player-count selector includes celebration sprites

**Type:** regression test scope correction, not a football result defect. **Status:** iOS developer correcting.

The first replay E2E case uses the global `.retro-match-player` count of 22. A legitimate goal celebration adds outfield cutaway sprites, so the global count can become 27. Scope the invariant to the live pitch (`.pixel-pitch .retro-match-player`) and test cutaway participants separately; do not remove legitimate celebration actors to satisfy the test. Coordinator observed 22 live-pitch players during the same running preview.

## BUG-001 patch verification

Post-fix `App.tsx` SHA-256: `49fcdf859c38302852e65ab8f50b6fd42a1f373487531a7fdb4cb00581df84aa`. Independent source review confirms focus restoration runs in the close-state effect after the DOM removes inert, while a ref prevents unrelated initial-page focus. Opening still focuses Close and background remains inert. The E2E case now covers Escape, Close and backdrop dismissal; the pitch-player selector is correctly scoped.

Independent production build and all 46 renderer regressions passed on the QA-owned corrected snapshot. [Build](evidence/focus-fix-build.log) and [regression](evidence/focus-fix-regression.log) outputs are recorded. Coordinator subsequently completed the actual browser retest, recorded below.

## BUG-001 runtime retest and closure

The coordinator used the actual in-app browser on localhost4173 with the corrected source hash above. Escape, visible Close and backdrop-coordinate dismissal each removed the dialog (`dialogCount=0`) and returned `document.activeElement.textContent` and native accessibility focus to View player. [Attributed retest record](evidence/coordinator-focus-retest.json).

An initial HMR check loaded a stale Vite transform; the coordinator restarted the server, reloaded and checked the actual served patched script before the three passing observations. QA does not count that stale-script attempt as a corrected-candidate failure, or claim that it independently executed the coordinator's browser session. BUG-001 is closed for this candidate; broader keyboard/device/visual gates remain open. CLI Playwright still has MachPortRendezvous permission failure and is not recorded as passed.

## BUG-002 — a lower-division European finalist leaves an upper division short

**Severity:** P1, season-world structure invariant. **Owner:** backend developer/domain owner. **Status:** closed on isolated backend fix commit `67c6370` after independent domain regressions and boundary probes. Original defect remains documented in frozen source; not introduced by the Apple prototype. **Affected acceptance:** TASK-015/034/035/052 world/movement criteria and DEC-012 source-policy correction. This does not block integrating a read-only renderer foundation.

**Exact baseline:** source HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`; `SeasonMovement.php` SHA-256 `8278d0a78df98a0ea1faed4393ce676934c0ee4fe7e0756db194bcf728b5c7e9`; world bundle `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`. All five starting divisions have 16 clubs. Historical 20/24-club sizes are superseded, not runtime truth.

**Reproduction:** use the pure in-memory source-policy probe in `checks/probe_captured_euro_exchange.php`. Create seeded world0x4741, assign strict league rank order and third-place playoff winners, add one European Cup final between the top club of the selected English division and an existing Euro Super League club, then call the actual `prepareSuperLeagueExchange` and `apply`. The bottom Euro club in this fixture is Scottish. No HTTP, database, account or production career is involved.

**Expected:** Euro exchange plus domestic/nonleague movement preserves each original16-club division size.

**Observed:** a Premier-origin finalist control preserves all16. A top-Championship finalist leaves Premier League15; a top-League-One finalist leaves Championship15; a top-League-Two finalist leaves League One15. Other divisions remain16. [Exact output](evidence/captured-euro-exchange-probe.json).

**Source cause:** promotion candidates are fixed to lower division's top two plus playoff winner, then clubs promoted to Europe are removed without backfilling. Where an eligible domestic promotion candidate has left for Europe, the loop can promote fewer than its calculated count while still relegating its calculated count. The size difference is not repaired in the affected upper division.

**Required handling:** retain the current16-club baseline correction, but record global size preservation as an acceptance invariant with this demonstrated backend gap. Do not claim captured source already satisfies every Euro-exchange case or silently modify immutable references. A scoped backend fix needs ordinary and Euro-adjusted movement regressions, deterministic destinations, uniqueness/conservation and complete-season coverage before the affected criteria close.

## BUG-002 fixed-candidate verification

Independent QA reran the23focused regression cases (2112assertions) on the isolated backend-live checkout; all passed. Reflection confirms the loaded SeasonMovement class is from that checkout. Its candidate source SHA-256 is `8c78dd6ba3c85d3791113ddcc738e6a0ad14ec978416243f690440eb8120fc3e`. Reusing the original four English-origin Euro-finalist probes on the fix now preserves all five16-club division sizes. Ranked fallback preserves ordinary top-two/playoff priority; exceptional deficits/surpluses balance without an artificial three-place cap.

[Exact candidate and independent results](evidence/bug002-fixed-candidate.json), [regression log](evidence/bug002-independent-regression.log), [fixed boundary probe](evidence/bug002-fixed-boundary-probe.json). The developer additionally reports56broader season/cup/European tests/2598assertions passing; that broader execution is attributed to the developer. BUG-002 is closed on backend fix commit `67c6370`, following the independently verified candidate above. This commit is on the isolated live-web delivery branch; deployment is not claimed. The fix prevents the demonstrated transition defect for well-formed source-sized worlds; it does not repair saved careers whose divisions were already malformed/short. The frozen source snapshot remains unchanged and still documents the original defect. No whole-season API/native acceptance follows from these domain checks.

## BUG-003 — actual numeric career IDs rejected by the first transport decoder

**Severity:** P1 for future saved-state recovery; disconnected module, no preview user affected. **Owner:** iOS developer. **Status:** closed on transport commit `7fc8890`, integrated by coordinator as `17f619d`, after independent corrected-candidate checks.

**Criterion:** TASK-004/013 actual API contract and free-refresh reconciliation; QA-API-001/QA-ERR-001.

**Detection/reproduction:** independent QA compared the initial string-ID helper and `career-1` test responses against actual CareerController/Eloquent numeric IDs and existing PlayerGame. The developer then added the real `{career:{id:1,version:4},state:{...}}` case and observed its failure before fixing the decoder/types. This was a contract-level candidate defect, not an observed live-server transaction.

**Expected:** valid current integer career IDs and saved responses are accepted, wrong-career/malformed data remains rejected, and recovery can be deliberately acknowledged after reconciliation.

**Actual before fix:** strict string-versus-number comparison rejected the valid response as unexpected saved state, so recovery could never proceed.

**Verified fix:** helper and SavedCareer types use positive safe integer IDs; valid1/2responses and wrong-career behavior are covered; invalid numeric IDs reject before dispatch. Helper SHA-256 `c861e1bae9ee05852c82ec80fca04b422214e240af2759fbf0773e2f7eefa474`; tests `f65df528989d84c5ebca552f04cb6f8622ed255c2abc958d36c759bd04f1b4b5`. Independent89tests and production build passed. [Transport review](transport-review.md). No native authentication/live API/durable recovery acceptance is implied.

## BUG-004 — newly specified club finance map incorrectly declared as an array

**Severity:** P1 contract candidate; no deployed runtime change. **Owner:** backend developer. **Status:** closed on backend contract commit `fab26911a38c5e3a244eca9cca95dcb4cf5bba12` after independent verification; deployment not claimed.

QA compared the new EconomyData schema with EconomyService and PlayerGame and found the actual club-name-keyed object declared as an array. Consumers following that type would receive the wrong collection shape. The corrected schema uses object/additionalProperties ClubFinanceSummary, with all seven actual integer fields required. An actual GET regression now checks a non-list club-name map; compiler cases accept the map and reject an array. Independent 26 controller cases / 184 assertions, seven compiler cases and deterministic generation pass. [Exact candidate](evidence/api003-candidate-review.json), [review](api-contracts-003-review.md). No deployed issue or native integration pass is claimed.

## BUG-005 — real HTTP ownership404 misses shared error envelope

**Severity:** P2 contract/integration mismatch; access remains denied. **Owner:** backend developer. **Status:** closed on isolated backend commit `d1edbbba03125e754d92a395081bc5027c930352` after independent verification; deployment not claimed.

**Observed:** real local HTTP cross-owner career show/load/save all return404 with stock `{message: "Not Found"}` instead of shared ApiResponse error envelope. The framework transforms status-bearing policy AuthorizationException into generic HttpException before existing application render callbacks, so feature-test expectations did not establish real HTTP shape. No unauthorized career data or wallet/head/ledger change occurred.

**Required fix/verification:** normalize the actual real HTTP path without weakening404 isolation, add a failing regression before the fix, and rerun real HTTP cross-owner show/load/save plus persisted no-side-effect assertions. Keep intended not-found semantics and avoid exposing ownership details. [Observed exact proof](evidence/api005-coordinator-http.json), [bounded review](api005-career-http-review.md).

### BUG-005 corrected-candidate verification

The existing not-found renderer now accepts HttpException only when status404 and pathapi/*; ownership/Gates/routes are unchanged. Independent eight regression cases/67assertions pass, including all four denied owner operations, unknown career, non-API HTML and existing403/419 formats. Coordinator actual72HTTP checks pass with opaque not_found envelope and request ID matching response header; persisted wallet/ledger/head/state/isolation checks remain intact. QA independently verified every recorded source fingerprint. Developer broader49cases/348assertions are attributed separately. [Exact candidate/results](evidence/bug005-independent-review.json), [real HTTP](evidence/bug005-coordinator-http.json), [independent regression](evidence/bug005-independent-regression.log). Historical pre-fix72check evidence remains unchanged. No deployment/native/full-journey acceptance follows.

## BUG-006 — native draft treats normalized post-dispatch authentication500 as a known outcome

**Severity:** P1 session recovery candidate; no deployed user affected. **Owner:** iOS developer. **Status:** closed on native core commit `fbd50be`, integrated by coordinator as `6db2ec7`, after independent frozen-candidate verification; actual native storage/bridge/live gates remain open.

An independently compiled Foundation URLProtocol probe bootstraps a private jar, then returns a well-formed JSON500 for dispatched login. The current actor returns a reply while uncertainAuthentication remains false, because only thrown errors enter its post-dispatch uncertainty guard. A server can commit login/logout and subsequently return500. Mark these outcomes unknown and prevent retry until explicit identity/session handling; apply to both sign-in and logout. This is not a claim that a live server returned such a fault.

[Exact snapshot fingerprints and red outcome](evidence/native004-auth500-red.json), [independent probe](checks/probe_native_auth_500.swift). Final corrected-candidate tests and independent rerun are required before closure; other native trust/Keychain/live gates remain separate.

Final corrected candidate passed86 Foundation/URLProtocol/mock-store checks and the separate QA three-path fault probe. [Bounded review](native004-core-review.md). Strict boolean wire parsing and failed post-login identity confirmation were also corrected before freeze; actual live/native trust and storage gates remain open.

## BUG-007 — invalid snapshot headers become completed match receipts

The pre-freeze MATCH013 reader accepted missing/changed game-data headers and an unsupported matching row/envelope save schema after codec checksum validation. An independent pure constructed-row probe returned completed for all three, alongside a valid control. A developer actual first-friendly controller regression independently returned200 instead of503 for a missing header. This misclassifies unsupported/corrupt operation evidence; no access or debit leak is claimed.

Closed on isolated backend `0d26bd0fdcccabf29be3e49486676d71bc406cac`: supported integer schema and matching nonempty game-data header are checked before receipt completion; no migration/head repair occurs. The independent valid control remains completed while all three corrupt cases reject. Independent30focused cases153assertions include actual controller header corruption/rollback/ownership checks. [Exact review](match013-implementation-review.md), [red evidence](evidence/match013-header-red.json), [corrected evidence](evidence/match013-independent-review.json). Only the first-friendly capability is accepted; real HTTP loss, other fixture families, MySQL concurrency and native/UI gates remain open.
