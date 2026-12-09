# Annual Living lifecycle030 — implementation-only architecture scope

APPROVED production implementation after fresh DM actor/ownership freeze. The current user mandate is ALL backend production implementation first, then test-source porting, with unit execution held until backend code is complete. No tests/runner/oracle/capture/helper placeholders or runtime gate belong to this packet. PHP parity remains explicit product-owner approval only after backend OR frontend completion, never automatic or a frontend blocker.

## Exact five-path ownership

Three NEW files:
- app/apple/LocalLivingAnnual030/LocalLivingAnnualLifecycle.swift
- app/apple/LocalLivingAnnual030/LocalLivingAnnualSupport.swift
- app/apple/LocalLivingAnnual030/README.md

Two reached reuse exceptions, visibility-only with signatures and function bodies unchanged:
- app/apple/LocalGameEngine/LocalLivingYouth.swift: `private func regeneratedPlayerName(country:random:trialists:)` → internal. This reuses the actual existing source name-generation algorithm and country-name pools without copying the giant constant or calling intake to manufacture regeneration effects.
- app/apple/LocalLivingAssessment021/LocalAIManagerAssessment.swift: `private mutating func ai021Approach()` → internal. Actual PHP maybeCreateApproach's endOfSeason parameter is unused in the pinned source; the existing method implements the same reached source body with the instance season. Do not invoke public AI assessment or manufacture losses/vacancies to obtain this side effect.

No other existing edit, especially no029 files or LocalWeeklyEconomy edit. Existing public/internal ensure, intake, processExpiredContracts, player-country/skill/attribute/wage helpers, source sparse table accessor, expectedRank, boardTargetRank, pool/appointment/recovery helpers and LocalClubFinance.allocate already exist. Do not report these as missing. LocalClubFinance.allocate already ports NewSeasonTransferAllocation including chairman decision, budget-reduction branch and **untruncated** ledger append; reuse it through a real LocalEconomyState without invoking economy ensure/tick.

## Small honest public contract and order boundary

`LocalLivingAnnualLifecycle.advanceSeason(state: LocalEuropeanCompetitionState, cupOrder: [String], catalogue: LocalCountryCatalogue) throws -> LocalEuropeanCompetitionState`

The state carries the already accepted raw-versus-persisted European insertion order. cupOrder must be unique and exactly equal to the actual cups keyset (including empty); reject mismatched/duplicated order. Use those explicit orders for array_keys of strict human cup/European winners and the emitted honours list. Do not silently sort dictionary keys, derive order from hashes, normalize raw maps or introduce a generic ordering framework. Annual processing does not change those competition keysets, so return the same valid sidecars. A later persistence/application adapter owns actual reopen ordering; this pure API never chooses it implicitly.

A standalone `retiresThisSeason(player:) throws -> Bool` is allowed in the same facade as the genuine reached source predicate, with no additional file.

## Complete genuine annual closure

Port LivingCareerEngine.advanceSeason536–757, retiresThisSeason, regenerate/name selection, reviewSeasonBudgets, progressStadium, moveAiManagers and all actually reached general-dismissal/support behavior. Begin with genuine Living.ensure, retain the original pre-movement human/rank/division/year context and source statement order. Do not call SeasonRuntime.rollover, advance calendar, process contracts again or invent an idempotency/stage guard. Input sequencing belongs to the eventual application coordinator.

Players: snapshot per-season stats before aging; PHP round-half-away for history average versus intdiv for growth; replace same-season history then cap30; snapshot human pre-aging name/position/age/skill and compact stats only when actual stats nonempty. Apply retirement decision BEFORE age increment. Age18 human youth contract becomes pending at current contract tick; AI youth contract wage uses the actual PlayerWage helper. Preserve special development profiles, bounds/skill/attributes and development gain. Remove retirees, reindex survivors, regenerate selected source order with max existing key+1 from BEFORE removals; country/name RNG consumption, journeyman eligibility/rolls, assessment seed, contracts/flags/attributes exact. Filter only source-marked retiring free agents.

Board/manager: actual Super relegation/country and LeagueTwo bottom dismissal, source managed-match/target/honour grace logic, warning and objective order. Full generic `dismissHumanManager(world, warning, historyEvent)` semantics are required for annual strings. Existing Human023 h023Dismiss hardcodes after-review warning/event and cannot be called to impersonate annual dismissal. Port the parameterized full source helper locally, including squad status removal, employment closure, last dismissal, world/news retention, exact recapitalisation/ledger100, replacement/pool and recovery. This bounded overlap with023 is explicit; no shared-helper extraction/refactor is authorized in this batch. Do not use generic ledger260 or refresh stale payroll unless source does.

Then manager seasons/matches/wins/trophies/result gains/promotion/relegation and all reputation categories/markers, exact strict cup winners, club-history lookup and compact season history with30-player entries/history100/world200. Preserve source reference behavior when dismissal has mutated manager/economy; do not continue on a stale detached manager copy.

Budgets/stadium/endseason: real transfer allocation plus honours percent, wage payroll/headroom and next-season review metadata, source stadium decrement19/finish/reputation, exact two AI manager club-name swap, genuine end-season approach call, then real intake. Preserve source order and do not turn retirement/regeneration into the existing unrelated WorldFactory initial population.

## Boundaries and source-only delivery

Proportional reached shape/numeric guards must fail with explicit native adapter errors before unsafe indexing/force unwrap; no blanket defaults, false success/noops, fabricated pending decisions, or clipping long source lists. Sparse maps and unknown fields stay intact. No SQLite/file/Keychain/HTTP/frontend effects, wallet grants/debits or installed-source activation. Selected source hash changes from the visibility-only youth helper need later honest build/rule identity; never restamp existing profiles or pending contexts.

Deliver written production and honest README. Compile checked/tests ported/tests executed/PHP-equivalence are separate states; none are inferred from the existing helpers' historical test results. No test work is required now. Full managed application orchestration and remaining Living command APIs remain separate complete production closures; this does not claim whole backend completion.
