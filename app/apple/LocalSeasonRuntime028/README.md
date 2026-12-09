# Season runtime028 — implementation-first source

Production value APIs:

```swift
try LocalClubSeasonRecords.recordLeagueWinner(world: world, division: division, clubKey: winner)
try LocalClubSeasonRecords.recordSeason(world: world)
try LocalSeasonRuntime.complete(state: europeanState, cupOrder: cupOrder)
try LocalSeasonRuntime.rollover(state: europeanState, cupOrder: cupOrder)
```

All transform caller values and expose no partial world on failure. European map traversal uses the accepted explicit `LocalEuropeanCompetitionState.competitionOrder` sidecar; no new persisted order field or dictionary-order assumption is introduced. These APIs have no database, account, network, wallet, profile or UI authority.

Annual records implement real ClubRecords ensure, strict season/division honour dedup, real table ordering, cup performance, current-season history short circuit, last-three-before-filter reputation evidence, one-tier changes and history100 on append. They do not grant league honours from recordSeason or rerank/rewrite table containers. The small ranking comparator overlap returns ordered keys without mutation; indexed records reuse existing CompetitiveRecord primitives.

Completion preserves exact season-complete-v2 early return, real domestic+European initialization, foreach fixture snapshots, selection mutation order, named league-index streams and genuine compatibility results. It records results with rankTables=false, then ranks/leagues honours. Domestic processing uses the actual unplayed-knockout predicate and penalty-winner override; European processing uses deciding-leg context without setting an active marker. Private-world playoff tournaments preserve bye/order/seed/tied-penalty behavior without leaking emergency-player mutations. National and Super exchange preparation and annual records precede calendar tick50/week52/stage completion. No fitness/development/AI/human/clock/weekly phases are invented in this source path.

Rollover requires the exact source completed/close-season stage. Movement and next-European qualification occur before the season increment. Interleaved first/return fixtures use source rotation and2025+season Aug8 dates. Existing table rows reset in place, preserving sparse keys/container and omitting rank. Actual cup refresh/reset, European-state removal/order reset, report/statistics clear, friendly draws and named per-player return fitness/confidence/observed skill occur in source order before final real scheduler initialization. This path deliberately does not age players, process annual contracts or call Living.advanceSeason; that separate full lifecycle remains pending.

Native input adapters admit indexed ordered lists, integer counters and canonical indexed records. Unsupported/malformed reached values throw rather than fabricate winners or records. Arithmetic is checked, with conservative bounds before reused unchecked kernels/helpers. Generated season dates are Gregorian UTC within years1900...9999; PHP's broader date/numeric coercion/error semantics remain deferred. No artificial completion iteration cap, stage simplification, result stub or safety truncation is used.

Source reference: immutable PHP `3bb0dc5576841afe3cd68cf4910514b552dc1c67`, ClubRecords (`6fd1c23d14bd038f4d06287cd6323ac3942ce7d5a541ffdf3fbd9d9903ff534f`), SeasonEngine (`e52cffff0ed3fcd1c3fc215048c725f6978a81409918fda67bac5beccdadfbd8`) and the pinned dependency closure. Existing selection, compatibility kernel, record/rank, cup/European schedulers, movement, RNG and skill implementations are reused; no selected helper was changed.

**Status: implemented production source. The earlier48-source production-only typecheck applies to pre033 bytes; current033 changes passed the optional81-source production-only typecheck and remain runtime unexecuted.** Per product-owner instruction, finish backend production implementation before further unit-test porting; all native execution is deferred until backend code is complete. No tests/runner/oracle/capture files were authored. PHP comparison starts only on explicit product-owner approval after backend or frontend completion as they choose; it never automatically gates frontend progress.

Deferred verification covers full-world annual history/reputation/dedup, source snapshot traversal/appends/seed order, private playoff isolation, penalties/two-leg states, sparse movement→rollover, fixture dates/friendlies/player return and error/caller-value behavior. Source review/commit does not claim measured equivalence, season integration, managed-play completion, installed activation or persistence compatibility. Existing app/profile/source-list/resources/schema/Rule identity stay untouched.

Optional production-only static validation: the 48-source Mac Swift5 typecheck passed after correcting three missing `try` annotations. The original compiler diagnostics and source snapshots remain preserved. No test executable was built or run, no unit tests were authored/executed, and no PHP comparison occurred. Runtime behavior and complete-backend integration remain unvalidated.

## Ordered domestic composition033 — source only

The ordered complete/rollover overloads return `Result(state:cupOrder:)`. Each domestic ensure/advance/refresh consumes and returns LocalDomesticCupState; existing positions are retained and only missing FA Cup then League Cup append at actual refresh. European order remains independent. No-op completion returns the supplied validated cup order unchanged. The older state-only overloads are canonical-reopened INPUT adapters: sort only the original input map before invoking the ordered operation, never after refresh. Explicit-order application callers use the ordered overloads.

Earlier48-source static results above are historical pre033 evidence. These033 changes passed the optional81-source production-only typecheck and remain unexecuted at runtime, with no new tests, PHP comparison, installed adoption or source-list changes. Annual lifecycle, movement, kernels and record helpers are unchanged.

Current033 static validation: optional 81-production-source Swift5 typecheck passed; no test executable or unit/runtime/PHP execution occurred. Historical behavioral results remain tied to their original source.
