# Local selection-confidence response

```swift
try LocalSelectionConfidenceResponse.apply(world: world,
    clubKey: clubKey, selection: selection)
```

Returns a copied world with only affected player confidence/skill changed. Implements immutable PHP3bb `SquadConfidence.applySelectionResponse` (`0b509e4fc7dfeef461b63d6680d6b9884b6c061f531620ced29ee385627b1137`). Missing/null/scalar previous selection returns the entire identical input without inspecting players. A previous starter moved to current bench responds regardless of human/registration/injury/reserve status. Current starting/formation and lineup-size validity are not read. Duplicate list IDs do not multiply effects; duplicate player rows remain separate.

Confidence230+ takes priority and drops by35 with cap204; confidence below115 improves15 only for strict integer previous rating below60. Only changed rows recalculate skill with the existing seeded LocalMatchSkills observation and LocalWorldPlayers skill label. Last selection, world RNG and confidence runs remain untouched; this is not result-confidence application or a save/credit operation. Repeated low-confidence calls may improve again until the source threshold.

Explicit native shape boundary: previous selection is an object or empty array; previous starters support list or map values with strict integer membership; prior ratings support lists/canonical signed integer-key maps. Player identity/club/confidence and actually reached skill arguments require integers. Unused skill fields are not validated. Changed-row arithmetic is bounded before calling reused unchecked observation. Typed failures expose no partial caller world, including when a later row is malformed. These limits are not PHP coercion/overflow/partial-failure equivalence claims.

```sh
bash app/apple/test-native-local-selection-response.sh
```

Resource-free native units exercise no-previous no-ops, selection exclusions, all confidence/rating type thresholds, sparse/negative keys, duplicate list/row semantics, contradictory current starting/bench, ignored registration/injury, skill refresh versus preservation, repeat behavior, complete unrelated-value/order preservation and precise shape/overflow failures. No simulation, factory or expected-formula engine is used.

Existing private first/next-friendly response code is unchanged; the overlap is an explicitly separate unselected public API. No selected source/list/controller/target/frontend/profile/SQLite adoption occurs. Status: first dedicated native Swift compilation/unit execution passed **287 checks**, exit 0, with no compiler or behavioral correction. This status is a post-run documentation-only refresh; execution-time README bytes are retained. Independent native QA and commit remain pending. Source equivalence is provisional. **PHP testing requires explicit product-owner approval** at backend or frontend completion as they choose, never automatically or as a frontend gate. No PHP tooling is authored or executed here.
