# Native manual input/focus follow-up — after WIRE010

**Owner:** iOS developer; independent QA/coordinator actual simulator verification. **Scope:** reproduce and, if confirmed, fix manual-search focus/viewport behavior in the bundled native game. Keep credentials, load writes and unrelated renderer work outside this slice.

The coordinator observed incomplete automation-entered queries and focus-associated zoom/clipping on the existing preview. Incomplete automated typing is not proof of a search-function bug. Focus/zoom symptoms are observed; app attribution/cause is unresolved.

| Check | Procedure and testable acceptance |
|---|---|
| QA-SIM-FZ-01 input delivery | Pin device/runtime, binary/assets and input method. Start fresh, focus/clear search and enter the complete known query `transfers`. Verify the actual field value before judging results. Repeat with an independently reliable input method; record whether failure belongs to automation delivery or the app. Full-query search must show matching manual content. |
| QA-SIM-FZ-02 focus geometry | Record initial viewport/scale and visible bounds, then focus/type/dismiss the keyboard. Inspect computed input styling/viewport data where available. No unintended horizontal clipping or inaccessible close/back/search controls; do not require a double-tap reset for normal navigation. |
| QA-SIM-FZ-03 return path | Close/navigate out of the manual after search and keyboard dismissal. Game viewport and visible controls return to their normal baseline, with no retained unintended zoom. This checks geometry only, not full renderer/control acceptance. |
| QA-SIM-FZ-04 bounded correction | Change only the demonstrated input/CSS/native viewport cause; preserve the web palette, monospace styling and intentional user zoom/accessibility. Do not globally disable pinch zoom to mask the symptom. Record any deliberate native style adaptation/provenance. |
| QA-SIM-FZ-05 verification | Rebuild the changed candidate and repeat the exact native flow, plus a small browser manual/search regression. Capture actual query, geometry, input method, result and binary/source identity; link screenshots if saved, otherwise state observation-only. Broader device/accessibility/performance cases remain open. |

Deliver a classified reproduction before choosing a fix. If reliable entry produces the correct query/results and only one automation method fails, record that limitation instead of changing the search engine. If viewport behavior reproduces, provide before/after evidence and appropriate focused checks; do not rerun unchanged large backend/core suites. Schedule this after WIRE010 so its resource use and code ownership do not overlap that proof.
