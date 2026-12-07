# FOCUS011 manual input correction

The coordinator measured the installed ebcfc22 Debug target (binary prefix6eabfa67,21 bundled asset hashes matched) on the iOS26.5 simulator. The manual input computed11.52px. Baseline visual viewport scale1/width402 became scale1.3880597353/width290 on native focus, with layout/client width still402 and visible right clipping. The scale persisted after keyboard dismissal and Return to game. Before measurements are recorded in workspace `work/focus011-before-native.json`; independent QA retains their attributed result.

Deliberate separate native keys delivered the complete `Transfers` value. Native paste cleared the field rather than delivering the intended query; that is an input-delivery limitation, not evidence of a search-engine bug. Separately labeled programmatic controlled input delivered `transfers`.

The correction is confined to the native client's `foundation.css`: a minimum16px manual-search input font, preserving inherited larger text, green palette, monospace family and intentional user zoom. Copied PlayerGame.tsx, PlayerGame.css, index.css and upstream provenance remain unchanged. No viewport clamp, pinch disable, native zoom override or search-filter change is introduced.

The focused browser regression enters the complete query through both fill and key events at320px/402px, verifies matching manual content, readable font/monospace, containment and return navigation, and checks that viewport user zoom is not restricted. Browser success does not establish iOS focus behavior; root must rebuild/pin the changed target and repeat the actual before/focus/type/dismiss/return sequence with Inspector. Actual after-fix native geometry remains pending until recorded.

Developer checks: production client build and4 upstream-provenance checks pass. The focused Playwright command `npm --prefix app/client run test:e2e -- e2e/manual-focus.spec.ts` was blocked before browser assertions because the local runner could not bind127.0.0.1:4183 (EPERM). Coordinator execution of those two focused cases and the actual native after-fix retest remain pending; no broad suites were rerun.

Coordinator verification: both focused Playwright cases passed at320px and402px through the approved host execution path, including full-query fill/key entry, matching manual content, minimum font, containment, return path and unrestricted viewport. The local bind restriction above is an environment attribution, not a browser failure. Actual native after-fix scale/bounds remain pending the committed bundle rebuild and exact Inspector retest.
