# Next backend leaf: native match calendar and sequence policy

Read-only exact FOUR NEW-file proposal; implementation requires fresh DM owner/protected-source freeze. Human023 actual-source review has priority. Current acceptance: source-faithful Architect review, meaningful native units and independent native QA; equivalence remains provisional. No PHP producer/corpus/helper placeholders or PHP execution. Parity occurs only after explicit product-owner approval at their chosen backend-or-frontend endpoint, never automatically and never as a frontend-start gate.

## Selection from the actual managed path

PlayMatchService.play uses seasonWeekForDate409–418 before selection, then assertFixtureSequence473–498 before active selection/simulation, and nextScheduledWeek420–447 after the ordinary non-season-completing aftermatch/clock/expiry path. These are genuine local application computation, independent of Laravel DB transaction/account CRUD. Expose this coherent calendar/sequence leaf as typed native calls; do not port server receipt tables, Career.forceFill/save or HTTP routes as gameplay.

Existing LocalFirstFriendly and LocalNextFriendly012 have private seasonWeek/nextWeek helpers and friendly admission checks. Their narrower calls already support installed friendlies; do not claim them absent or alter/re-route those wrappers. The private nextWeek implementations use dense friendly result counts and inline final detection. The NEW general API must match source isset by slot, sparse result keys and real accepted CupScheduler predicate instead. Bounded helper overlap is disclosed, unselected and separated from selected compatibility; do not widen selected private visibility or call a friendly match wrapper to obtain a calendar answer.

## Public value APIs / exact paths

`LocalMatchCalendar.seasonWeek(world: LocalWorldState, date: String) throws -> Int`

`LocalMatchCalendar.nextScheduledWeek(world: LocalWorldState, completedWeek: Int) throws -> Int`

`LocalMatchCalendar.assertFixtureSequence(world: LocalWorldState, fixtureIndex: Int, isFriendly: Bool) throws`

Three public read-only methods of one production enum; no world mutation, simulation, RNG or side-effectful ensure. The explicit isFriendly argument preserves source helper’s caller boundary; it is not a new selector from JS. The later application coordinator must derive it from the actual fixture choice and separately enforce existence/ownership/version/phase rules. Domain exception reasons are typed cases with exact source messages, plus precise malformed/unsupported-date/shape/overflow adapter failures.

- app/apple/LocalMatchCalendar024/LocalMatchCalendar.swift
- app/apple/LocalMatchCalendar024/MatchCalendarTests.swift
- app/apple/LocalMatchCalendar024/README.md
- app/apple/test-native-local-match-calendar.sh

## Required complete semantics

1. seasonWeek uses fixtures[0].date as leagueStart—not minimum fixture date or a fresh generated season start. Subtract exactly four Gregorian weeks, measure signed whole civil days to supplied match date, floor negative days to0, divide7 and add1, clamp1..52. Pure domain dates are canonical YYYY-MM-DD UTC Gregorian; declare strict native parser/round-trip/supported-year bounds and reject unsupported PHP free-form/relative date strings rather than pretending to reproduce DateTimeImmutable’s entire language/current-time behavior. Use calendar arithmetic, not locale/time-zone-dependent parsing or unchecked force unwraps. Actual source date API accepts more syntax; that adapter gap remains explicit for later parity, with genuine game ISO dates supported now.
2. nextScheduledWeek constructs/parses fixtures[0] leagueStart FIRST, even if its eventual dates list is empty. For every friendly_opponents KEY, include the derived date leagueStart−(4−slot)weeks only when friendly_results[slot] is not isset: missing OR null is pending; false/zero/empty result is set. Do not use results.count to decide which slot is complete, and do not require otherwise-unused opponent value/club metadata. Support indexed arrays and canonical numeric-key objects for slot lookup; unsupported keys/slots outside the documented four-friendly domain must be typed adapter errors, not silently cast into different dates.
3. Add every unplayed fixture involving world.human_club_key OR real LocalDomesticCupRuntime.isWatchableFinal. Reuse its actual predicate: domestic exact final round/flag and European Cup final eligible, CWC/UEFA excluded. Do not ensure/draw/advance cups or infer a final by modern competition rules. Played detection is source home_goals!==null, including zero. Canonical fixture arrays preserve their original inputs; dates are sorted lexically and only the minimum is used. This may intentionally select a past week or friendly slot even if completedWeek is later; no monotonic “repair.” With no dates return min52,completedWeek+1; do not add a new lower clamp absent from source, and check native addition overflow.
4. assertFixtureSequence scans any world fixture with nonnull home_goals as leagueStarted, regardless competition/club. Friendly branch checks exact close-season/preseason-weeks first, then any played fixture, then slot=fixtureIndex+4 EXACTLY equals raw friendly_results entry count; preserve that order and exact messages. Null entries count here even though nextScheduledWeek considers their slot pending via isset. Do not silently densify/sort sparse result maps.
5. Competitive sequence branch ONLY rejects when no fixture is played AND raw friendly result count<4. Once any fixture is played, this helper does not enforce next-league chronological order; do not invent that rule or claim the helper is complete interactive admission. It does not select/validate the referenced fixture or player status, execute a week, advance calendar, debit credits, save, schedule new games or trigger weekly/season logic.

Exact business errors:
- Complete summer preseason training before playing a friendly.
- Pre-season has already finished.
- Play the next pre-season friendly first.
- Complete the four pre-season friendlies before the league begins.

## Native unit evidence required

Small explicit calendar/fixture unit inputs are sufficient because these methods only read supplied values; use the real final predicate rather than a mock. Tests invoke public APIs and assert meaningful boundary outcomes/read purity, not a second formula implementation. Pin actual TOTAL Swift compile inputs (including reached unselected cup support) before serial execution; resource-free controlled tests are acceptable, no large oracle needed.

Cover leagueStart-based weeks1/4/5, days0/6/7, earlier dates, week52 cap, leap day/month/year boundaries, canonical invalid dates and stable UTC behavior. Compare deliberately shuffled fixture dates to prove fixtures[0] remains the anchor. nextWeek tests dense and sparse friendly slots/results, missing/null versus false/0, count-versus-isset distinction, remaining human fixtures home/away, unrelated skipped fixtures, all real watchable and excluded final types, zero-goal played rows, empty-date fallback, past pending date allowed, overflow and malformed reached anchor/shape. Source-predicate false boundaries must be nonvacuous.

Sequence tests exact four error reasons/precedence, close-season+already-played collision, friendly slot/count edges and sparse/null counts; four friendlies permit initial competition; any played other-competition fixture bypasses only this helper’s preseason check; wrong/no fixture index is not silently given broader application authorization. Test unrelated missing calendar/date fields when not reached and typed input-shape errors proportionally. Every success/failure preserves world byte/value identity. README states source/unit acceptance and explicit free-form-date/sparse shape adapter boundaries; no experimentally PHP-equivalent claim.

## Remaining managed path / later parity

This leaf does not close PlayMatchService. Core managed selection/user-control flags, confidence selection response API, source SeededMatchKey, real spatial match/two-leg context, private result/report/live-management projection, immediate and plan development, CPU/cup/European/AI/human assessment order, active fixture restoration, report overwrites, clocks/expiry, weekly/choices and durable application admission must each be audited/assembled in a separate complete reached scope. Several kernels/report/development functions already exist; inventory actual reuse rather than declaring everything missing. SeasonEngine.complete/rollover and Living.advanceSeason reach additional season movement/qualification/history/finance work; do not stub those branches to advertise season completion.

Deferred parity checklist retains exact PHP/native pins, canonical versus unsupported date syntax, sparse key/null semantics, error precedence, actual final predicate and exact return values/unchanged worlds. Only explicit user approval starts such a phase after backend OR frontend at their choice. No selected-source/profile/store/SQLite import/live adoption/frontend/HTTP expansion is part of this proposal.
