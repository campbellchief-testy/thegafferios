# Local match narrative

Unselected pure value API:

```swift
try LocalMatchNarrative.recordMatch(world: world, clubKey: clubKey,
    narrative: narrative, boardConfidence: 65, boardChange: 0)
```

Returns only the updated narrative; caller world and narrative values remain unchanged. Reads the actual integer active fixture, supplied club side, tables, chairman profile, financial view and strict cup winners. It does not simulate, score, assess the board, initialize Living, change the human club, or advance a clock. Genuine early returns preserve even otherwise unsupported unused narrative/world shapes. Repeated reached calls append another current item; history retains the last twenty.

Ports the complete `SeasonNarrative.recordMatch` closure from immutable PHP `3bb0dc5576841afe3cd68cf4910514b552dc1c67`: source hash `60c228bdb87b52ced56e447e3da05a34ec367667dda8fd9304447b295ba1a96f`. Includes title clinch/repeat markers, table-context precedence, expectations, exact chairman and dressing-room reactions. The table-context/ordinal/cup-status helpers intentionally overlap the existing private selected helper. This bounded overlap avoids selected-source visibility changes and fake human/Living initialization; future consolidation requires its own review.

Native admission supports integer numeric fields and indexed fixtures/division lists, with array or canonical-key object tables and missing-row defaults. Narrative and record rows use objects or empty PHP arrays. Ordered history/expectation lists use arrays (empty objects accepted); nonempty associative ordered lists are rejected rather than inventing PHP insertion order. Competition object traversal is order-independent because only any matching strict winner matters. Reached malformed values and checked integer extremes throw precise typed errors. These adapter failures do not claim PHP numeric coercion or overflow equivalence.

Run native behavioral units:

```sh
bash app/apple/test-native-local-match-narrative.sh
```

The suite uses labelled derived 16-club contexts and one genuine complete generated world. Tests exercise actual public API early returns, home/away/null goals, all context kinds, title/Europe precedence, clinch equality/repeat/tick0, patience/ambition/confidence/change thresholds, singular text, expectation filtering/status/strict cup identity, retention and input immutability. They assert source-authored literal examples and invariants, not a second expected-formula engine.

Status: first dedicated native Swift compilation and execution passed **166 checks**, exit 0, with no compiler or behavioral correction. This status text is a post-run documentation-only update; execution-time README bytes are retained separately. Independent native QA and commit remain pending. Acceptance is provisional source review plus native unit tests and independent QA. **Measured PHP parity is pending explicit product-owner approval**, at backend or frontend completion as they choose, and does not block frontend. No PHP tooling or execution is included. No selected target, frontend, storage, profile or application activation.
