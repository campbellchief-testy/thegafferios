# FOCUS011 native manual search review

Status: PASS for the bounded focus-zoom correction on source581eea8 after coordinator browser/native retest and independent source/evidence verification. The coordinator executed native UI/Inspector observations. QA independently reviewed their evidence and its exact build identity.

On source `ebcfc223effcf4bdc889f097e4f735e54c224db1`, executable `6eabfa6721f7c126b56ddc10f76763681660e3cd4e6b8852a017388b70b1f158`, iOS26.5 starts at viewport scale1/width402 with an 11.52px manual search input. Native focus changes scale to1.3880597352981567 and visible width290 while layout width remains402. This clips the interface; dismissing the keyboard and returning to the game retain that scale and width.

The complete `Transfers` value was verified after deliberate native key entry. A separate paste attempt left an empty input and establishes incomplete automation delivery. The programmatic controlled-input test delivered `transfers` but is not a native typing test. Neither supports a claim that search drops characters.

The correction is limited to the local manual search input font minimum. The acceptance criteria were unchanged captured upstream files and viewport/pinch behavior, focused regression/build checks, then a fresh built/installed native retest showing computed input at least16px, stable scale1/width402 during focus, dismissal and return, and complete native search entry. Broader control, accessibility, connected-career, Keychain and bridge-security gates remain separate.

Evidence: [coordinator observations](evidence/focus011-before-coordinator.json), [independent review](evidence/focus011-before-review.json). All21 asset hashes and the executable match the separately committed current Debug baseline. Screenshot observations are in the coordinator CUA transcript; no standalone screenshot artifact is claimed.

The corrected Debug build uses the local `.manual-tools input { font-size: max(16px, 1em); }` rule. Independent QA verified its built executable and all21 web assets against the coordinator installation record. All five actual native phases (baseline, focus, complete native `Transfers`, dismissal, return) retain viewport scale1/width402 and client/scroll width402; computed input is16px and return height742. Two coordinator Playwright cases pass at320/402. Captured game CSS, global CSS and PlayerGame source remain unchanged.

The focus-zoom defect is closed on this exact candidate. Deliberate user zoom is unrestricted by source/browser checks; the actual double-tap attempt did not zoom and is inconclusive, so no pinch gesture pass is asserted. [Corrected native observations](evidence/focus011-after-coordinator.json), [browser results](evidence/focus011-browser-coordinator.json), [independent correction review](evidence/focus011-correction-review.json).
