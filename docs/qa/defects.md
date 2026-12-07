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

**Severity:** P1, season-world structure invariant. **Owner:** backend developer/domain owner. **Status:** open, demonstrated on captured current source; not introduced by the Apple prototype. **Affected acceptance:** TASK-015/034/035/052 world/movement criteria and DEC-012 source-policy correction. This does not block integrating a read-only renderer foundation.

**Exact baseline:** source HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`; `SeasonMovement.php` SHA-256 `8278d0a78df98a0ea1faed4393ce676934c0ee4fe7e0756db194bcf728b5c7e9`; world bundle `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`. All five starting divisions have 16 clubs. Historical 20/24-club sizes are superseded, not runtime truth.

**Reproduction:** use the pure in-memory source-policy probe in `checks/probe_captured_euro_exchange.php`. Create seeded world0x4741, assign strict league rank order and third-place playoff winners, add one European Cup final between the top club of the selected English division and an existing Euro Super League club, then call the actual `prepareSuperLeagueExchange` and `apply`. The bottom Euro club in this fixture is Scottish. No HTTP, database, account or production career is involved.

**Expected:** Euro exchange plus domestic/nonleague movement preserves each original16-club division size.

**Observed:** a Premier-origin finalist control preserves all16. A top-Championship finalist leaves Premier League15; a top-League-One finalist leaves Championship15; a top-League-Two finalist leaves League One15. Other divisions remain16. [Exact output](evidence/captured-euro-exchange-probe.json).

**Source cause:** promotion candidates are fixed to lower division's top two plus playoff winner, then clubs promoted to Europe are removed without backfilling. Where an eligible domestic promotion candidate has left for Europe, the loop can promote fewer than its calculated count while still relegating its calculated count. The size difference is not repaired in the affected upper division.

**Required handling:** retain the current16-club baseline correction, but record global size preservation as an acceptance invariant with this demonstrated backend gap. Do not claim captured source already satisfies every Euro-exchange case or silently modify immutable references. A scoped backend fix needs ordinary and Euro-adjusted movement regressions, deterministic destinations, uniqueness/conservation and complete-season coverage before the affected criteria close.
