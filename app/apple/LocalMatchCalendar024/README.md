# Local match calendar and sequence policy

Three unselected read-only value APIs:

```swift
try LocalMatchCalendar.seasonWeek(world: world, date: "2026-08-08")
try LocalMatchCalendar.nextScheduledWeek(world: world, completedWeek: 5)
try LocalMatchCalendar.assertFixtureSequence(world: world, fixtureIndex: -4, isFriendly: true)
```

Ports PlayMatchService’s actual seasonWeekForDate/nextScheduledWeek/assertFixtureSequence from immutable PHP `3bb0dc5576841afe3cd68cf4910514b552dc1c67` (`b064866477ec315bfcefd90a79d5d4a8e75a584b5bbe809166e8d8bd3501ccd3`). Uses fixture slot zero as anchor, four weeks earlier as season start, source week clamps, friendly-result isset-by-slot and the accepted real LocalDomesticCupRuntime watchable-final predicate. Sequence counts raw result entries including nulls; it does not enforce arbitrary competitive chronology once any fixture has been played. Pending dates may select a week earlier than completedWeek. No calendar mutation, simulation, weekly tick, save, credits or full game-admission authority is provided.

Dates use explicit Gregorian UTC calendar arithmetic and strict ASCII YYYY-MM-DD round-trip validation with years1900...9999 (the game uses modern civil dates; earlier Gregorian/cutover behavior is outside this adapter). PHP freeform/relative date syntax is unsupported and rejected. Friendly slot lookup accepts arrays/canonical numeric-key objects for0...3; null/missing is pending but false/zero/empty is set. Sequence uses raw array/object count without densifying or rekeying. Malformed reached data/unsupported shapes/native overflow produce typed failures. Genuine no-ops and short-circuited unused fields are preserved. These adapter limits are not measured PHP coercion/date-language equivalence.

```sh
bash app/apple/test-native-local-match-calendar.sh
```

Resource-free native tests use explicit date/fixture/calendar inputs, all public APIs and actual accepted final detection. They cover anchor/date/leap/year/DST boundaries, sparse/null/count differences, actual domestic/European final positives and exclusions, played-zero handling, missing unused data, source error precedence/messages, past next-week results, read purity and precise errors.

Existing selected friendly wrappers and their private calendar helpers remain unchanged. This new bounded overlap does not activate a controller, frontend, target or persistent profile. Status: first dedicated native Swift compilation/unit execution passed **114 checks**, exit 0, with no compiler or behavioral correction. This status is a factual post-run documentation-only update; execution-time README bytes are retained. Independent native QA and commit remain pending. Source equivalence is provisional. **PHP parity requires explicit product-owner approval**, at backend or frontend completion as they choose; no PHP tooling exists here and parity does not block frontend progression.
