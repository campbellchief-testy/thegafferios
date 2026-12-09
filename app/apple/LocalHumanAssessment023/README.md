# Local human after-match board assessment

```swift
let result = try LocalHumanBoardAssessment.assessAfterMatch(
    world: world, catalogue: countries, matchWeek: nil)
```

Returns a copied `world` and optional typed `Review` (`scheduled`, `backed`, `deferred`, `cleared`). Nil is the source response for normal grace/healthy/unemployed paths and for an actual dismissal; inspect returned manager/board state to distinguish them. Errors return no partially mutated caller value. Repeated calls intentionally assess and append narrative again.

Complete source closure: actual Living ensure, appointment/target/form/latest-result assessment, patience scaling, accepted `LocalMatchNarrative`, review scheduling, dismissal, all former-club squad restoration, last-open employment closure, club recapitalisation, real pool replacement, dismissal stories/history and genuine recovery-vacancy selection. Does not call AI assessments or progress vacancies/approaches as a substitute. Small recent-form/news helper overlap is disclosed because selected helpers are private; selected files remain unchanged.

Source reference is immutable PHP `3bb0dc5576841afe3cd68cf4910514b552dc1c67`, LivingCareerEngine `assessAfterMatch`, `reviewManagerPerformance`, `matchBoardAssessment`, `dismissHumanManager` and reached methods. Dismissal appends a club financial ledger row even for zero injection, retains last **100**, preserves incoming offers and does not refresh stored weekly payroll. This is club cash, not account credits. Match week affects assessments/reviews/last dismissal, not calendar progression.

Native adapter validates reached indexed arrays/nested object records and table coverage through division/human indexes, preserving the actual176-club/80-table world. Conservative safe integer bounds protect reused unchecked helpers. Unsupported shapes/unsafe extremes throw typed errors; no PHP coercion, overflow or partial-failure equivalence claim. The normal source and reviewed narrative behavior are provisionally accepted via native testing, not measured PHP output.

```sh
bash app/apple/test-native-local-human-board-assessment.sh
```

Units use a generated full world plus labelled compact and financial/profile/fixture inputs. They exercise real initialization/pool/narrative, source filtering and strict winner rules, European/rival/upset reason order and thresholds, review rollover/stages/dismissal/deferral, squad/financial restoration, actual pool identities, stories/retention and typed errors. No producer/oracle comparison or server is included.

Status: first dedicated native Swift compilation and unit execution passed **145 checks**, exit 0, with no compiler or behavioral correction. This status is a factual post-run documentation update; execution-time README bytes are archived. Independent native QA and commit remain pending. **PHP equivalence testing starts only after explicit product-owner approval**, after backend or frontend completion as they choose, and does not block frontend. This unselected API does not adopt a controller, profile, SQLite schema, frontend or full match orchestration.
