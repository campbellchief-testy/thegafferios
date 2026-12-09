# Local season division movement

```swift
try LocalSeasonMovement.prepareSuperLeagueExchange(world: world)
try LocalSeasonMovement.apply(world: world)
```

Complete unselected pure component from immutable PHP3bb SeasonMovement (`8c78dd6ba3c85d3791113ddcc738e6a0ad14ec978416243f690440eb8120fc3e`). Preparation reads truthy European finals including unplayed ones, retains first-seen finalists and ranks actual Super members. Apply respects any nonnull cached exchange, dynamically balances the four domestic divisions top-down, uses the actual named shrinking national pool and writes all source metadata/report categories. No stage/once-only guard, tournament simulation, season completion, rollover or modern football policy is added.

Reuse: accepted SeededRandom/LocalWorldState plus a bounded private ranking-comparator overlap. Ranking reads points/GD/GF/key, never stale ranks; it does not mutate ranks. Existing selected helpers and factories are unchanged. Typed errors include exact missing-division messages. Inputs use indexed club/division arrays and integer identities/counters; canonical signed values are admitted where source uses them, while invalid indexed references/unsupported ordered maps fail. Changed numeric-string club names are explicitly unsupported because PHP compares numeric-name pairs numerically; admitted other names sort by UTF8 bytes. This is an adapter boundary, not measured PHP coercion/overflow parity.

Sparse table output is deliberate: missing/null promoted rows get only the exact eight zero fields, no rank. An out-of-order new key converts a list to a sparse object; no missing rows are padded, no relegated rows deleted and no existing tables reranked. **Downstream consumer gate:** shared APIs that require dense indexed tables must gain their own reviewed sparse-table support before full rollover/adoption; this component does not conceal that gap by normalizing outputs.

```sh
bash app/apple/test-native-local-season-movement.sh
```

Native units use labelled six-club-per-division/component contexts plus a complete generated176-club world. Tests cover actual truthy finalist/country/order behavior, comparator ties, cache/null behavior, playoff choices, dynamic national deficit/surplus/exhaustion, deterministic reuse of original inputs, sparse creation/retention, seven-entry reports, nonidempotent application, precise failures and untouched player/finance/calendar state. These inputs do not claim a naturally completed season and do not form a second expected movement engine.

Status: first dedicated native Swift compilation/unit execution passed **186 checks**, exit 0, with no compiler or behavioral correction. This factual result paragraph is a post-run documentation-only update; execution-time README bytes are retained. Independent native QA and commit remain pending. Equivalence is provisional. **PHP parity testing requires explicit product-owner approval** at backend or frontend completion as they choose; it is not a frontend gate and no PHP tooling exists in this slice. No selected target/controller/frontend/profile/credit/SQLite changes.
