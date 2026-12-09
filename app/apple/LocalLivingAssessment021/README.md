# Local AI manager assessments

Unselected, value-oriented Swift API:

```swift
try LocalAIManagerAssessment.assess(world: world, catalogue: countries,
    date: "2026-09-05", preferredClubKey: nil)
```

Runs the real Living initialization/legacy repairs, vacancy progression, exact-date losing-manager assessment, dismissal/pool/news/history updates, then job approaches. It reuses existing manager generation, pool appointment, recovery and narrative helpers. Manager lookup uses club array positions; duplicate employed entries use the last matching manager, numeric candidate order is preserved except an eligible preferred candidate goes first. Recent form follows the last five qualifying fixtures in their original array order. Repeated calls deliberately assess/age again; this API provides no idempotency claim. Errors return no partially mutated caller value.

The adapter accepts indexed game arrays, integer counters and object-shaped reached nested records. Invalid shape and conservative unsafe integer bounds throw typed failures before unchecked reused helpers. This is an explicit native admission boundary, not a PHP coercion or PHP overflow equivalence claim. Fixture scores, tables, fitness, financial rules and clocks are not advanced by assessment; genuine Living normalization still runs.

Run the native unit suite from the checkout root:

```sh
bash app/apple/test-native-local-ai-manager-assessment.sh
```

Tests generate a real world locally, derive a labelled six-club context and exercise the public API and real dependencies. They cover normalization/no-op boundaries, date/competition/loss filtering, duplicate/order/preferred behavior, patience/form/grace, non-idempotence, multiple dismissals, actual pool appointments, retention, employed/unemployed approaches, recovery protection, exact error types and caller preservation. No PHP producer, corpus, comparison or server is invoked.

Source reference: immutable PHP `3bb0dc5576841afe3cd68cf4910514b552dc1c67`, `LivingCareerEngine.assessAiManagerAfterMatchday`, `progressVacancies`, `dismissAiManager`, `recentLeaguePoints` and `maybeCreateApproach`. Source equivalence is provisionally assumed under the unit-first delivery policy. **Measured PHP parity remains pending and starts only after explicit product-owner approval**, at backend completion or after frontend completion as they choose. It does not block frontend progression.

Status: first dedicated native Swift compilation and unit execution passed **77 checks**, exit 0, with no compiler or behavioral correction. Execution used the reviewed four-file source; this status paragraph is a post-run documentation-only update. Independent native QA and commit remain pending. No selected target, controller, frontend, persistence or app/profile activation.
