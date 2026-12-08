# ARCHITECT015 — R3 source aggression correction approved

8 December 2026. **APPROVED narrow source correction: replace `get-stuck-in` with `go-in-hard` in the joint contract's aggression enum and matching new strict native/client guards.** Preserve `avoid-injury`. Reject the obsolete typo before action acceptance; do not silently normalize it, alter domain rules, patch resources/oracles or invent another compatible value. No new architecture is selected.

My earlier contract review missed this aggression typo. The native first controller run reportedly rejected genuine generated advice at session43896; retain that observed red and its source attribution, then verify the corrected guards against real advice and explicit old-typo rejection. This review did not execute that run or a retest.

Independent read-only source evidence:

- Verified immutable PHP checkout HEAD `3bb0dc5576841afe3cd68cf4910514b552dc1c67`. `web/backend/app/Domain/Football/Match/MatchIntentCanonicalizer.php:15–23` defines all seven actual strict tactic pairs, including `aggression => ['go-in-hard','avoid-injury']`. File SHA-256 `c0c850d5fb3a67d0848e81dfd42846e00400d645b1f6bb85f298642029acb9de`. The other six pairs match the frozen joint table as sets.
- Actual source `web/frontend/src/teamTactics.ts:54–61` presents Go In Hard and Avoid Injury with those same values. `TeamTactics.php:14` and native `LocalTeamTactics.swift:18` default to avoid-injury; neither defines the incorrect alternative. Native compatibility (`Compatibility/LocalCompatibilityMatch.swift:75`) and spatial (`Spatial/LocalSpatialPossession.swift:57`) engines branch on go-in-hard.
- Read the pinned native `Resources/next-world-v1.json`, SHA-256 `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`: all176 club metadata values use the two correct options,125 go-in-hard and51 avoid-injury. No resource mutation or generator execution.

Owners may implement this exact guard correction now under their bounded scopes; formatting/publication must not hold the fix. Freeze the corrected R3 JSON plus source audit/owner agreement and preserve exact R1/R2 history and this verdict before publishing. The current twelve-file R2 publication is held because its active contract still contains the defect; its earlier independently checked archive/origin/scope evidence remains valid for unchanged files. R3 canonical hash verification remains a follow-up once bytes are frozen, not a new semantic approval gate for the exact correction above.

No repository edits, compiler, PHP execution, Node, browser or device execution by Architect. Independent functional retest and remaining native/offline/device acceptance gates stay open.
