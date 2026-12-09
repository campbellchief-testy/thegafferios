# Match computation032 — production implementation

Pure value interfaces:

```swift
try LocalManagedMatchComputation.play(
    state: europeanState, cupOrder: cupOrder, planOrder: planOrder,
    fixtureIndex: fixtureIndex, selection: selection, mode: mode, catalogue: countries)
try LocalCompleteSeasonComputation.complete(
    state: europeanState, cupOrder: cupOrder, careerSeason: careerSeason)
```

Managed result contains authoritative European state, explicit cup/plan orders, full public report, compact private stored report, actual fixture, match seed and typed career metadata (`gameWeek`, optional changed `season`). Native store/controller admission, pending input binding, CAS/revision/witness/publication/wallet guarantees remain separate. No SQL receipts, Laravel locks/accounts/HTTP, saves, profile reads or app/UI actions are ported.

The complete source computation handles all four friendlies and general managed competitive/neutral watchable finals: legacy-version historical compaction; real scheduler/ensure order; original fixture admission/sequence; actual home/away selection and user control; source SHA256 little-endian seed; real confidence response; SPATIAL interactive kernel and two-leg context; prepared replay/private/public report split and live-management metadata; development/plans/trialist/managed counter; both teams’ fitness; exact friendly slots or supplied-result record/CPU/cup/Europe/AI/human chain, restoring the user's active fixture before board assessment. Tick, contract clock and expiry then run at the source point.

Final European Cup route runs real weekly finance,028completion,030annual lifecycle, season review/finance derivation, second expiry processing and028rollover, attaching actual movements/season/week metadata. Ordinary path uses024nextScheduledWeek. Final report carries genuine frames/identities, lineups/tactics/mode/fixture/seed/aggregate resolution, neutral/final/progression flags, team strengths, season review/finance, final-league context, weeks/news/board/narrative. The full private result survives until every source mutation needing it is finished. No compatibility-only playback or friendly-wrapper substitute is used.

**Distinct complete-season service:** calls ONLY028complete and returns the exact summary/winner names/raw match-report count and gameWeek52. It does NOT implicitly run weekly finance, annual Living or rollover. Its required cupOrder parameter is an approved interface correction: European state alone cannot recover domestic insertion order. Returned cupOrder preserves existing positions and appends missing FA Cup then League Cup only where real source refresh inserts them.

**Cup order033:** initial domestic ensure, managed CPU days, explicit domestic advancement and season complete/rollover now use ordered APIs throughout. Every returned sidecar is carried forward; the temporary canonical-only rejection is removed. Reversed caller order and existing-key positions remain explicit source state. Refresh appends only missing FA Cup then League Cup. The distinct complete-season route consumes the ordered season result without adding annual or weekly work.

Cup and plan orders are validated explicit inputs; accepted European/plan APIs retain their own order semantics. Native indexed values preserve sparse containers; no padding/rule/save restamp occurs. Native public values deliberately avoid source memory-only JSON encode/decode deferral. Consequently typed native numeric values are retained rather than claiming PHP JSON float1.0→integer1 roundtrip coercion. Strict new-news differences use LocalJSONValue's typed value equality, without scalar coercion; arbitrary PHP associative field insertion order is not represented by this native value model. These representation limits are explicit future equivalence checks, not hidden normalization or experimentally measured parity.

Native adapters require valid source-shaped club/player/fixture objects, unique player identities before accepted report helpers, typed reached counters and safe arithmetic. Canonical ISO civil dates use existing024/source-supported modern date rules; friendly construction is limited to the documented four slots. The real existing lineup validator/kernel still validates the supplied squad. No specialised remote FirstLeague/NextFriendly receipt-admission rule is applied as an invented general native restriction.

Source reference is immutable PHP3bb, full PlayMatchService (`b064866477ec315bfcefd90a79d5d4a8e75a584b5bbe809166e8d8bd3501ccd3`) and CompleteSeasonService (`ea7a5000f3f26bc807a9dc70c0657e49d1aaf1fa39abc4f1a02b3f9f06380d2f`) with their actual domain closure. All accepted kernels/records/schedulers/selection/development/fitness/AI/human/calendar/report/annual helpers are reused.

**Status: implemented production source. The earlier 70-source production-only typecheck applies to pre033 bytes; current033 changes passed an optional81-source production-only typecheck, with no runtime execution.** No tests, runner, capture/oracle, PHP execution or app/profile/persistence activation. Per product-owner policy, finish backend production before further test-source porting; unit execution is deferred until backend code is complete. PHP comparison starts only after explicit product-owner approval after backend or frontend completion as they choose, never automatically or as a frontend gate. This source batch does not establish complete backend/application readiness, save compatibility, whole-game execution or live adoption.

Optional static checking compiled production definitions only: no test executable or unit/runtime/PHP code was executed. Cup-order propagation033 is a source-only implementation, not a new runtime or full-backend readiness claim. Historical helper tests do not validate this new source context.

Current033 static validation: optional 81-production-source Swift5 typecheck passed; no test executable or unit/runtime/PHP execution occurred. Historical behavioral results remain tied to their original source.
