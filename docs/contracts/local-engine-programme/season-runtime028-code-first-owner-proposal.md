# Season backend028 — implementation-only ownership proposal

Current user mandate: complete remaining backend Swift implementation first; port unit tests afterwards and defer their execution until backend code is complete. PHP measurement remains approval-only, never an automatic prerequisite to frontend work. This supersedes the acceptance/path requirements of the earlier annual-record-only draft a4666486/ed260295, retained unchanged as provenance.

APPROVED next coherent source implementation: three NEW unselected paths, no existing source edits:
- app/apple/LocalSeasonRuntime028/LocalClubSeasonRecords.swift
- app/apple/LocalSeasonRuntime028/LocalSeasonRuntime.swift
- app/apple/LocalSeasonRuntime028/README.md

Fresh DM owner/protected baseline is needed before writing. No test/runner/oracle placeholders are required. Ordinary faithful translation proceeds inside this scope without repeated design approval. Review any genuine departure from source semantics, unsupported reached representation or need to widen existing helpers.

Public value APIs:
- LocalClubSeasonRecords.recordLeagueWinner(world: LocalWorldState, division: String, clubKey: Int) throws -> LocalWorldState
- LocalClubSeasonRecords.recordSeason(world: LocalWorldState) throws -> LocalWorldState
- LocalSeasonRuntime.complete(state: LocalEuropeanCompetitionState) throws -> LocalEuropeanCompetitionState
- LocalSeasonRuntime.rollover(state: LocalEuropeanCompetitionState) throws -> LocalEuropeanCompetitionState

Use the accepted European state/order sidecar, not unordered dictionary traversal or a persisted schema change. All functions transform caller values; no file/Keychain/SQL/network/controller/UI effects. Reuse accepted selection, compatibility kernel, competitive record/rank, domestic cup, European scheduler, movement, RNG and skill APIs. Private local helpers are allowed in these two production files. Do not call friendly wrappers, fake result producers or unrelated APIs merely to obtain initializer side effects.

Annual records: port ClubRecords.ensure, recordLeagueWinner, recordSeason and their complete reputation/cup-performance closure. Preserve strict season/division dedup; division comparator position independent of stale rank; current-season short circuit; last-three BEFORE filtering; one-tier reputation movement; strict cup winner versus max fixture round; history100 only on append. Do not add league honours inside recordSeason or rewrite sparse containers/ranks. Preserve malformed-source boundaries as explicit typed adapter failures rather than successful fabricated records.

Completion: exact season-complete-v2 early return; initialize domestic/European scheduling before first fixture traversal; PHP foreach candidate snapshot semantics (new appends only in later traversals). Initial traversal is ALL unplayed fixtures with league-index seeds, not only league fixtures. Preserve selection mutation order, active marker set/unset, result recording rankTables=false, then ranking and league honours. Domestic loop predicate is unplayed knockout, not domestic-name filtering; apply penalty-winner override. European loop uses genuine deciding-leg context and has NO active-marker assignment. Preserve all stream names/order. Playoff tournament uses a private world copy (emergency selection mutations must not leak to outer state), rank-based division1/2/3 participants, byes and exact tied-penalty fallback. Complete national exchange, Super exchange and annual records before calendar tick50/week52/stage update. No fitness, development, AI, human assessment, clock or finance phases beyond actual source calls.

Rollover: reject stages other than season-complete-v2/close-season; movement then European qualification BEFORE season increment. Rebuild round-robin fixtures in division order, each first leg immediately followed by return leg; source date year2025+season/Aug8 and rotation/order exact. Reset all existing table rows in place preserving sparse keys and omit rank; reset cup fields, remove European state, clear reports/statistics. Update calendar/friendly reset; named shrinking-pool friendly draws; per-player named return fitness/confidence and observed skill. Refresh/initialize cups and Europe in exact source order. Reset order sidecar when European map is removed; fresh scheduler insertion order comes from accepted initialize. No aging/contracts/player histories here: those belong to Living.advanceSeason.

Do not impose source-invented safety truncations or iteration caps; reject unsupported numeric/date/shape inputs explicitly before mutation as needed and document adapter limits. Existing canonical JSON float/type conventions remain. No selected project/list/resource/Rule changes, private profile reads, save migration, SQLite adoption or frontend activation. Source commit status must say implemented/source-reviewed, uncompiled/untested where true.

Deferred native verification debt (not source acceptance gates): already-complete early return, exact histories/reputation/dedup, sparse resets, league comparator ties, snapshot traversal/appends, seed/order/penalties/two-leg contexts, by-value playoff isolation, movement→rollover composition, date/friendly/player-return/error and caller-value preservation. Later approved PHP checklist should cover the same full-state branches; no measurement is claimed now.

Next larger coherent batches (scope discovery, not blanket ownership):
1. Living.advanceSeason COMPLETE annual lifecycle: player history/aging/retirement/regeneration, contract/youth/growth, general dismissal and recovery, manager honours/history/grace/reputation, budgets/stadium/AI moves/approach/intake. Reuse accepted Human/AI logic only through faithful shared helper seams; never invoke fake performance review to manufacture annual dismissal. Exact required existing-file seams need a separate ownership freeze; annual budget defaults and regeneration reuse remain discovery items.
2. Managed competitive/application value computation: genuine match selection/result/post-match/calendar/development/CPU/AI/human orchestration and exact reached command branches. Reuse existing kernels; no first-friendly routing, absent-stage no-ops or HTTP/DB CRUD translation. Complete reached prerequisites, not all unrelated endpoints, govern each implementation closure.
3. Remaining Economy/Living public command/read semantics from the full programme inventory, followed by backend SQLite importer/pointer work only when separately authorized. S3 remains proposal-only. Existing fileCAS/claim/witness/revision/debit invariants stay binding.

This is a sequencing decision, not a claim those three batches exhaust the inventory or deliver whole managed play/rollover integration. DM can queue ordinary translations from the exhaustive programme; architecture review is for actual interface/storage/order/ownership departures.
