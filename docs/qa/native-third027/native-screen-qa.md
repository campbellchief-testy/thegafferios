# Native connected-career screen QA, 027b

Observed on 8 December 2026 using Device Hub, installed iOS source `807a690f3be809d00ae537ee36de0f7655c8a97b`, backend `0317b7c74a33a9122daab969e173130aba3d3707`, controlled signed simulated Apple provider. No live Apple account was used. Device Hub screenshots are native app exports, copied without alteration; the manifest records their SHA-256 hashes. Root observed the first friendly; native_screen_qa027 observed the second and third.

## Actual journey

- Root: autoapproved simulated signup granted 500 credits once, one explicit paid career load left 499. First home friendly My Club 3–1 Hibernians; explicit weekly, rejected low renewal, accepted revised renewal and Continue Trial reached version 7.
- Second: injured Paul Minto blocked kickoff. Assistant Team Advice selected an available XI, then genuine preview, teamsheets and Retro playback. David Cech injury interrupted at 57 minutes with Anderlecht 1–0 My Club; Return to Match resumed playback. Actual final newspaper confirmed Anderlecht 1–0 My Club. One explicit Continue Manager Office submitted weekly accounts. The dim Resume Saved Weekly Accounts state settled automatically; no second submit or Resume click was used.
- Second weekly: accounts displayed £3.8m closing balance, £10m/week wage budget, £4.4m transfer budget and £1.3m/week actual wages. Actual transfer roundup contained Paul Earle, Wimbledon to Manchester Utd. Exhausted Jack McKreth review displayed skill bars and only Sign As Youth / Release; explicit Sign As Youth reached version 10 and Office.
- Third: actual My Club v Q.P.R, 25 July, Friendly 3 preview. Assistant Team Advice enabled an available XI; actual teamsheets included James Terry in goal. Retro sprites, changing player positions and ball movement observed. Pause at 12 minutes held the same frame across separate observations; Resume advanced to 18 minutes. MAX speed selected. Score changed from 0–0 to 1–0 during playback. Actual final Sporting Review confirmed My Club 2–1 Q.P.R. No frame or action count is claimed from these UI observations.
- Explicit third Continue Manager Office submitted weekly accounts to version 12. Accounts showed opening £3.8m, movement −£371k and closing £3.4m. Actual transfer roundup contained Nicos Charitou (Omonia Nicosia to Middlesbro), David Beasley (Chesterfield to Reading), and Luis Carlos (Guimaraes to Celtic). Continue returned to Office with W–L–W form and 499 credits.
- Current next required step is explicitly **TRANSFER INBOX REVIEW UNAVAILABLE**. This is the current delivery boundary, not acceptance of a fourth friendly or a usable transfer inbox.

## Preservation before restart

48 journal JSON files were hashed without exposing raw contents. All 28 pre-install older journal files remain byte-identical. From the second to third cycle, 42 of the 45 existing files were unchanged; only the current fixture career-cycle, match and weekly pointers changed as expected. Retained histories were not deleted or reset.

## Completed-outcome restart

PASS for the normal completed-outcome restart. Parent terminated and relaunched the same installed app without reinstalling; the simulator data container remained identical. Actual GUI route: Account → Restore saved Apple session → Connected Player / 499 credits → Close → existing autosave Season 1 / Week 4 → Resume saved career → latest saved weekly recovery offered before the older match → Resume saved weekly accounts → processed accounts → Continue Transfer Roundup → Continue Manager Office. Final Office retained 499 credits and the same unavailable transfer-inbox boundary.

All 48 journal files were byte-identical before and after restoration: zero additions, removals or changes. All 28 older pre-install journals remained preserved. Backend effects and all seven row hashes were exactly equal before and after; head version 12, wallet 499 and a single 500-credit initial grant remained unchanged. This proves no additional game-state mutation, charge or grant across restoration; it does not assert a physical HTTP request-attempt count. No exact decision queue count is claimed from a screen that did not display one.

## Scope limits

This checks actual native GUI routing and web-rendered game screens inside the app against a controlled signed test provider. It does not prove live Sign in with Apple, physical-device acceptance, purchases, a complete season, interruption fault injection, pending-response recovery, or full game completion. Initial native app attachment took about 285 seconds at tool setup; subsequent calls were normal. That attachment delay is not an app performance measurement.
