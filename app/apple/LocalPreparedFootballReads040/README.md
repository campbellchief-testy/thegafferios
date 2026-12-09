# Prepared football reads040 — production source, unexecuted

`LocalPreparedFootballReads` computes the actual FootballWorldController DATA families from independent ephemeral copies. It returns projection values, never a modified authoritative world, receipt, owned proof or persistence instruction. Existing actual domain schedulers/clock and projection helpers are reused; no parallel initializer, factory reset or read/list/load framework is added.

Explicit-order APIs:

```swift
try LocalPreparedFootballReads.club(world: world)
try LocalPreparedFootballReads.squad(state: domesticState)
try LocalPreparedFootballReads.divisions(world: world)
try LocalPreparedFootballReads.fixtures(state: europeanState, cupOrder: cupOrder)
try LocalPreparedFootballReads.calendar(state: europeanState, cupOrder: cupOrder)
try LocalPreparedFootballReads.football(state: europeanState, cupOrder: cupOrder)
```

The aggregate starts EACH family from the same original source. It does not let another endpoint's normalization or appended Europe fixtures influence squad selection/callups. Value-copy semantics preserve the caller world and both input order sidecars on success or error.

## Endpoint source order

- Club delegates the existing projection without any clock, scheduler, record or Living ensure.
- Squad validates the source, runs actual ContractClock.ensure, then ordered Domestic.ensureInitialDraws. Its prepared-clock projection chooses the real next fixture/active marker on that copy and computes actual callups, contracts and squad DATA. Europe is NOT initialized. The original squad(world) entry retains its clock wrapper and now requires domestic initialization only; the new endpoint does not run the clock twice.
- Divisions reuses the existing per-returned-club record/default/table/rank projection. It does not invoke annual recordSeason, rerank or normalize the authoritative sparse tables, or initialize unrelated schedulers/Living.
- Fixtures and calendar each independently run actual ordered Domestic.ensureInitialDraws THEN European.initialize. Missing post-rollover fixture_indexes/European state are rebuilt by these real runtime rules, not the season1 WorldCompetitions factory. Updated source orders are carried into calendar.

The unselected preparer validates raw inputs with the accepted state types. Selected calendar's explicit cupOrder/europeanOrder use local unique/exact-keyset checks over its already-required recognized maps and existing projection error; it introduces no dependency on unselected state/runtime types. Competitions, cup/Europe summaries and competition_details all traverse those orders. Actual fixture append indexes, source date sorting, friendly projection and group/two-leg calculations remain in the existing projections. The selected watchable-final predicate retains its exact pre040 body, matching the supported source fixture rule without importing an unselected runtime dependency. The new unselected helper still uses the actual014 scheduler.

World-only convenience overloads interpret canonical-reopened INPUT order before any scheduler refresh/append. They do not recover arbitrary raw dictionary insertion order or sort the result after missing names append. Raw callers must supply their actual explicit order. The old LocalCalendarViews.calendar(world) remains a canonical-input projection convenience over already prepared worlds. Other complete projection callers retain the default complete initialization guard; squad alone takes the domestic-only path.

## Read and adapter boundaries

These are native value computations over source-shaped supported worlds. Existing projection admission, recognized FA Cup/League Cup and European Cup/Cup Winners' Cup/UEFA Cup shapes, initialized fixture-index lists and canonical ISO Gregorian UTC dates remain the adapter boundary. Malformed unsupported competition/order/date shapes retain typed failures; there is no fallback competition, fake sentinel Europe state, score mutation, padding, numeric coercion or generic arbitrary-world repair. Existing lower projections still assume valid generated/source-correlated roster/fixture/table/record fields; this packet does not claim a new defensive decoder for every arbitrary malformed world.

No match is played, finance/expiry/contract clock is advanced, pending operation cleared, claim repaired or save/credit changed. Clock.ensure may initialize legacy contract fields only on squad's copy, exactly as the source read does. The five actual public endpoint operations do not persist their temporary preparation.

S2.library/captureCurrent/resumeCurrent/readForAction plus requireCurrent already provide the coherent native ownership/read layer; authorization/current-head rechecks belong to the real caller/session. Ordinary paid Load remains its existing separately authorized path. Economy/Living projections already normalize their own copies. LocalPublicViews and the legacy four-friendly LocalSnapshotAssembler are unchanged and are not silently advertised as the general bridge or switched to these methods.

## Delivery status and identity debt

Exact four paths: new helper/README and the explicitly approved LocalFootballViews/LocalCalendarViews projection exceptions. Production source written and inspected; **not compiled or executed**. No tests, runner, oracle/capture, PHP, engine, database or app/profile actions were authored/run. Historical tests belong to their original bytes. Backend implementation comes first; unit porting/execution and explicit-user-approved PHP comparison remain separately deferred.

Both selected projection source hashes change, but no project/source-list/Rule/build identity or installed profile is restamped. The new helper and changed projection pins must be included in a separately coordinated037 source-list/identity refresh before binding/adoption. No overlap with039 named saves, S2/036/backend authority, bootstrap, frontend, importer or current installed data is included. Full backend/adoption readiness and measured equivalence are not established by this source batch.

Selected dependency correction: the initial040 all-backend static result did not establish the selected project graph. The old selected watchable predicate is restored byte-for-byte, and calendar's new order guard uses local sets rather than unselected Domestic/European state classes. These are source-symbol corrections only; the actual new unselected preparation calls remain unchanged. No selected compile/app build or runtime result is claimed.
