# Next backend leaf: managed selection confidence response

Read-only exact FOUR NEW-file proposal; no implementation before fresh DM owner/protection freeze. Current source reviews take priority. Acceptance is Architect-reviewed source + meaningful native units + independent native QA; source equivalence is provisional. PHP testing is deferred until explicit product-owner approval after backend OR frontend at their choice. No producer/corpus/helper placeholders or PHP execution.

## Why this is actually missing as a native API

PlayMatchService calls SquadConfidence.applySelectionResponse before its managed spatial match, after home/away selection and user-control assignment. Immutable SquadConfidence.php36–76 is a complete public leaf. Existing LocalFirstFriendly and LocalNextFriendly012 each contain a private applySelectionResponse implementation, so the behavior is partly ported and must not be called wholly missing. Neither supplies a reusable public value API for a competitive coordinator. LocalMatchRules.effectiveConfidence and LocalTeamStrength already cover effective-confidence/complacency behavior; CompetitiveRecord013 applies real result-confidence via its support helper. Do not duplicate those other SquadConfidence phases, call result confidence a second time, or route managed competitive play through a friendly wrapper.

## API / exact paths

`LocalSelectionConfidenceResponse.apply(world: LocalWorldState, clubKey: Int, selection: LocalMatchSelection) throws -> LocalWorldState`

Uses the existing typed selection model (only bench is consumed by this source method); no new generic command/transport interface or selection validation policy. Do not enforce unrelated current starting/formation/bench-size rules: the caller and lineup validator own them. Return a copied world with only actually affected players’ confidence/skill changed. No new public kernel/result-confidence API is required in this scope.

- app/apple/LocalSelectionResponse025/LocalSelectionConfidenceResponse.swift
- app/apple/LocalSelectionResponse025/SelectionConfidenceResponseTests.swift
- app/apple/LocalSelectionResponse025/README.md
- app/apple/test-native-local-selection-response.sh

No existing selected helper visibility change/refactor, controller/bridge/frontend, schema/SQLite/profile operation, save or app-target/list change. Small existing private-helper overlap is explicitly disclosed as a missing public API boundary; future selected consolidation remains separate.

## Complete source semantics

1. Read last_managed_selection first. Missing/null/scalar nonarray source value returns the COMPLETE identical input without touching unused player data; support source object or empty-array representation honestly. Do not always require a full valid world on the genuine no-previous return. Unsupported noncanonical array/map shapes are precise documented native adapter rejections, not silent false no-ops or reordered source values.
2. Iterate player rows in original order. A player is dropped only when its club matches the supplied clubKey, its key occurs strictly in PREVIOUS starting, and it occurs in CURRENT bench. Current starting is not read by source; a contradictory current starting+bench list does not add a new source guard here. No registered/injury/squad-status/human-club requirement. Unknown bench keys simply affect no player; duplicate IDs in lists do not apply multiple responses to a row. Duplicate player ROWS, if supported, are each processed because source loops rows rather than a deduplicated map.
3. Previous ratings must support integer-key lookup in raw list or canonical-key object form; preserve strict value type. Confidence>=230 takes precedence regardless prior rating and becomes min204,confidence−35. Otherwise confidence<115 improves only with prior rating strictly an integer AND<60, becoming min159,confidence+15. Exactly115/229 or integer rating60 has no effect; float59.0, string59, booleanfalse and missing/null rating are NOT the integer-rating branch. Do not clamp generic player confidence to20 or255, apply PlayerInfluence, or reuse result-confidence adjustments.
4. Only when confidence actually takes one branch recompute skill using existing LocalMatchSkills.observedRating(ability,assessmentSeed,skillIndex:0,form,NEWconfidence) and LocalWorldPlayers.skill. Preserve ability/form/assessment_seed and every other player/world field. Do not reimplement those accepted skill/RNG helpers or derive new random streams; the existing seeded observation is local/deterministic, not a world RNG mutation.
5. Preserve last_managed_selection and confidence_runs. The actual application caller updates its last selection/ratings after simulation; this leaf must not. Repeated low-confidence calls may improve the same row again until the threshold; no operation ID/tick deduplication. Native caller/store admission controls application frequency later.
6. Admit supported integer player counters proportionally BEFORE any unchecked reused observed-rating arithmetic. A throw exposes no partial caller world even if a later dropped row is malformed. Validate only genuinely reached values: an untouched player’s otherwise unused skill inputs should not cause invented recalculation. Explicit malformed/unsupported/overflow adapter failures do not assert PHP coercion/overflow/partial-failure parity.

## Meaningful native unit gate

Use small labelled player/last-selection inputs invoking the actual public API and existing selection DTO/skill helpers. No match simulation/factory/report corpus is needed for this leaf. Freeze actual TOTAL native compile inputs before serial units; no resource requirement unless actual tests choose a full-world read-purity case. Avoid a second expected-formula implementation.

Required cases: missing/null/scalar prior selection returns identical minimal world with no players; normal unrelated club/key/previous starter/not-on-bench exclusions; supplied club differing from world human; registeredfalse/reserve/injured rows still respond if dropped; confidence229/230/239/240/255 thresholds and cap204;114/115 versus prior rating59/60; list and sparse canonical-key ratings; strict integer/float/string/bool/null distinction; duplicate list IDs and supported duplicate rows; current starting is not a new exclusion; all field/order/world read-purity assertions. Repeat a genuine low-confidence response to prove no invented idempotency, while absent branch leaves skill exactly untouched.

Skill examples can be literal/invariant cases robust to the accepted seeded error: changed high-confidence ability255/form128 must give Ace; changed low-confidence ability0/form128 must give None. Set a stale different incoming skill to prove recalculation occurred. Other cases may assert existing helper consistency as secondary evidence, not replace public-behavior checks with the same calculation copied into the test. Precise malformed affected-row and arithmetic failures preserve original caller state; unused malformed fields on an early/untouched branch are not overvalidated. Source references and adapter boundaries belong in README. Unit success does not constitute measured PHP equivalence.

## Caller boundaries and remaining work

This public API does not generate selection, enforce match/fixture ownership, apply postmatch confidence or skill development, simulate, write reports, advance calendar/finance, charge credits or save. The actual managed path still needs an audited complete pure application coordinator assembling existing real spatial/two-leg/report/development/CPU/cup/Europe/AI/human/calendar helpers in source order, plus remaining live-management/season/movement APIs. New lower-level APIs are not evidence that the entire managed service is complete. Server DB/Career/HTTP/receipt adapters are not copied into gameplay.

Retain companion exact4 PHP/11 native semantic pins and the strict-membership/rating/threshold/ordering/error checklist for later consolidated PHP parity, only after explicit product-owner approval. Unit-created examples are never labelled captured PHP outputs; no automatic parity trigger or frontend-start gate. No current installed source/rule/profile/SQLite/frontend changes.
