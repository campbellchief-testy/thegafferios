# Managed match/application032 — complete production computation

APPROVED source-only implementation after fresh DM owner freeze. Four NEW files, no existing source amendments:
- app/apple/LocalMatchComputation032/LocalManagedMatchComputation.swift
- app/apple/LocalMatchComputation032/LocalManagedMatchSupport.swift
- app/apple/LocalMatchComputation032/LocalCompleteSeasonComputation.swift
- app/apple/LocalMatchComputation032/README.md

Current mandate: implement backend production first. No tests/runner/oracle/capture/helper placeholders or unit-runtime gate. Optional typecheck is separate syntax feedback. PHP comparison requires explicit product-owner approval after backend OR frontend completion. Do not wait for031 source tests or application controller activation.

## Public pure interfaces

LocalManagedMatchComputation.play(state: LocalEuropeanCompetitionState, cupOrder: [String], planOrder: [String], fixtureIndex: Int, selection: LocalMatchSelection, mode: LocalPlaybackMode, catalogue: LocalCountryCatalogue) throws -> Result.

Result carries authoritative state, updated cupOrder/planOrder, public report, compact stored report, actual fixture, match seed and typed native career metadata changes (gameWeek and optional season). Preserve explicit orders via accepted European/plan state APIs and source-proven cup insertions; no dictionary sorting to manufacture raw/persisted order. No generic context framework or world schema fields are needed.030 annual API is a genuine dependency, to pin at its accepted hash when available, not stubbed.

LocalCompleteSeasonComputation.complete(state: LocalEuropeanCompetitionState, careerSeason: Int) throws -> Result(state, summary, gameWeek=52).

This second service is intentionally distinct: actual CompleteSeasonService calls ONLY SeasonEngine.complete, not weekly finance, Living annual lifecycle or rollover. Summary uses the supplied actual careerSeason metadata, calendar stage, raw match_reports count and actual named domestic/national winners. Do not substitute PlayMatch's final-EuropeanCup route or invent an automatic rollover.

## Native authority versus server adapters

Port PlayMatchService's complete world/report computation after source state load. Do not port Laravel DB::transaction, Career/CareerHead locks, SnapshotService load/commit, receipt SQL, expected_version/operation_id/uniqid/HTTP identity. Existing native store/controller owns original pending inputs, revision CAS, witness, wallet, operation identity and staged publication. Those invariants remain mandatory at later adoption; a pure computation API does not claim replay/idempotency/double-charge safety. Keyed FirstLeague/NextFriendly admission is a separate existing specialized transport/state-admission boundary, not a new restriction on all general native fixture computation. Public selection must still use genuine existing kernel/lineup admission, not bypassed or replaced with fabricated successful input.

## Full computation order

Compact historical reports with the ACTUAL PlayMatch legacy-version rule (version>=2 unchanged; legacy frames/private fields trimmed/version2), unlike Economy's frames-only compaction. Then real domestic ensure and European initialize, preserving actual fixture append/order. Resolve genuine friendly -4...-1 slot versus competitive index, validate existent/unplayed fixture, real Living.ensure and previous news snapshot, source date/week, managed/cup/neutral watchable/final-EuropeanCup/final-league flags. Source-neutral finals may be interactively watched even when human not involved. Reuse Calendar024 exact sequence/date methods; do NOT call restrictive FirstFriendly/NextFriendly wrappers or invent initial-league-only/stage guards.

Set active marker only competitive; actual home/away AI selection in source order, supplied human selection, user_controlled flags, genuine Selection025 response only for managed fixture. Use SHA256(baseSeed:fixture:index) little-endian first2bytes or friendly slot equivalent, NOT CPU named league seeds. The interactive engine is accepted LocalSpatialMatch (real compatibility+spatial closure), compact_frames=true for both sides, actual knockout/twoLegContext. Do not substitute compatibility-only CPU presentation. Reuse accepted LocalMatchReportProjection prepare/stored/publicReport/lineup and LocalStadiumPresentation where semantics match; preserve complete private result until all source mutations requiring ratings/cards/goals/diagnostics finish.

Set exact last_managed_selection and stored live_management side/season/formation/lineup/bench/tactics/engine names/substitution counters. Apply real PostMatchDevelopment; competitive managed018 recordMatch; managed counter/trialist progress; settle BOTH teams' fitness. Friendly writes exact slot results/reports. Competitive writes scores/winner, uses real supplied-result record(false), CPU020.completePlayedMatchdays, domestic+Europe advancement, AI021 preferred-opponent assessment and Human023 review after RESTORING user's active fixture (CPU cleared it). Store compact report at the exact original index; no confidence/fitness/weekly phase doubleapply.

Then calendar.tick increment, ContractClock.advance, processExpiredContracts. Capture cup winner/aggregate/resolution at actual source point. If final EuropeanCup fixture completes the season: processWeeklyTick, SeasonRuntime028.complete, LivingAnnual030.advanceSeason, derive public season review/finance with exact reserved-funds/currentmarket ledger fields, processExpiredContracts again, SeasonRuntime028.rollover, attach movement and season/gameWeek metadata. Otherwise set nextScheduledWeek and gameWeek metadata. Remove active marker at final source point. Source sidecars must reflect actual fresh Europe order and source cup refresh insertions after rollover.

Assemble full public payload: replay frames and identities, lineups/formations/tactics/mode/fixture/date/competition/round/leg/aggregatecontext/teamstrengths, aggregate/resolved_by, neutral/cup winner/progression, season finance/review/completed flags, final-league position/expected/size/relegation count, match/next week, strict new-news difference, board review and current narrative. Preserve source oddities (e.g. final-league report after source final route) rather than repair policy. Public identity/private-field stripping must use accepted actual helpers; no raw internal engine fields leaked as a shortcut. Memory-only deferral/JSON roundtrip need not create persistence or discard native values, but any representation difference must be explicitly reported, never silently normalized to fake equivalence.

## Source and ownership boundaries

Existing complete kernels, player development/fitness, record/rank, CPU days, selection response, calendar, human/AI/narrative and report helpers already exist and are acknowledged, not reimplemented. Full interactive/service orchestration is the missing production closure.032 owns only new files; no030/031/029/shared selected edits. Source-proven tiny helper overlap (friendly fixture construction, cup progression, SHA seed, historical compaction) belongs locally without generic router/framework. If actual needed API is private, inspect semantic equivalence and request only a precise reached visibility seam, not a broad selected refactor or fake wrapper call.

All functions return caller-value copies and typed errors for unsupported reached shapes/numerics. No profile/file/Keychain/SQLite writes, app/controller/source-list/Rule activation, account credit charges/grants or saved context restamping. Source-written/compile-checked/test-ported/test-executed/PHP-equivalence states stay separate. Full backend completion, user-facing readiness and live storage adoption remain open after this source batch.
