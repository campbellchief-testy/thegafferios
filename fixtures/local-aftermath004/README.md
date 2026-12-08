# LOCAL-AFTERMATH004 — actual friendly state and weekly effects

Development-only PHP oracle, not a production save/load/gameplay dependency. The Swift game must execute its own rules offline. Complete football states are retained; no nested fields are omitted, zeroed or rewritten to force parity. Local wallet/storage/once-only recovery is a separate implementation, not simulated by this oracle.

## Reproduce

```sh
php -d memory_limit=512M app/tools/capture_local_aftermath_oracles.php --oracle-root=/path/to/pinned/thegafferweb
php -d memory_limit=512M app/tools/capture_local_aftermath_oracles.php --oracle-root=/path/to/pinned/thegafferweb --verify
```

`--output=/path/to/existing-directory/fixture.json` chooses a separate output; --verify recomputes and compares complete bytes without overwriting. Capture synchronously invokes the unchanged pinned B CLI to generate actual fresh worlds, then deletes its scratch file. The parent loads the same physical pinned vendor and checks actual App class resolution/source hashes,120 dependency records/autoload pins and clean3bb revision. No package installation, source mutation, account, wallet, application kernel, .env, server or API is used.

## Actual source invocation, isolated scaffolding

Each case creates a fresh SQLite :memory: connection, asserts its actual PDO driver and empty filesystem database paths before use, and allowlists only careers,career_heads,career_snapshots (plus SQLite internal schema). These are synthetic developer control rows, without an owner account or wallet. Minimal columns mirror the actual persistence shape; there are no user/auth/credit/receipt tables to silently satisfy unexpected paths. SQL access to another table must fail, not expand the scope.

Actual SnapshotService commits the controlled starting world, then **actual unkeyed PlayMatchService.play** runs. Reflection only initializes its eleven dependencies exercised by that existing branch with real production classes; no business method is mocked or replaced. Protocol/admission properties are deliberately uninitialized. Unexpected use fails precisely instead of constructing remote gameplay authority. Actual SnapshotService then reads the exact post-football state. Only outer DB IDs/timestamps/envelope bookkeeping are not part of domain equality.

Actual EconomyService.processWeeklyTick runs once on a copy of that post-world. The complete returned finance and complete changed world are captured. This pure method is not idempotent: a second call would settle another tick. Repeating an entire fresh capture is reproducibility, not evidence of a local exactly-once save/credit boundary.

## Schema1 and actual input scope

`oracle` pins source/data/dependencies/bootstrap; `country_catalogue` contains the actual ordered {code,name,playable} source rows and canonical hash plus ICU/ICU-data versions. Swift must use a versioned source-derived catalogue resource, not current-device Locale naming/order. CountryCatalog reads English ICU ResourceBundle, adding source ENG/EUR/SCO/WAL entries before its actual name sort.

Three cases: normal custom-seed0; normal existing nonzero Premier seed1; and an explicitly derived custom-world expiry input. The derived case changes only declared owned/eligible existing seeded AI adult expires_tick to1. Those are test inputs, not claims that WorldFactory naturally emitted them. Outcomes—including AI release/renewal and pending human choices—come exclusively from actual methods.

Each case contains exact factory input, declared mutations, pre-world hash, actual human selection/fixture/seed, complete actual public service report, complete post-match world/hash, actual weekly return, complete post-weekly world/hash and wrapped section hashes. Diagnostic counts/clocks do not replace full state comparison. Source career display game_week is captured separately; do not substitute DB-head/revision metadata for football rule state.

Friendly rules matter: Living.ensure creates manager/board/narrative/four academy prospects; participating under18 development still applies; trialists advance after managed friendlies and become pending; both clubs settle fitness; tick/contract tick advance and global expiry rules run. Friendly play does not apply competitive confidence/result/discipline/table/board/matchday updates. Source arrays can reindex after AI releases; stable player_key must survive.

Weekly effects include ensureEconomy normalization/initial allocation, cooldown/pruning, actual wages/budgets/gate/TV/operating costs, monthly interest when due, chairman support/enforcement, real AI transfers/history and incoming offers. Club finances are not account load credits. The first normal tick need not charge monthly interest or force a sale; `interest_cases` invokes actual ClubOverdraft.interestCharge for safe negative/zero/positive values without inventing first-week coverage.

## Interim D1 helper parity

`helper_cases` are flat {kind,id,input,expected}: contract_clock, u18_development and fitness. They call the actual component methods on the declared pre-service world. Their result_projection comes from actual retained report ratings and injury/substitution events, retaining fields those source methods consume; no outcome is fabricated. Expected calendar, complete-player hash and complete changed-player rows expose mutations. Fitness helpers cover the actual human/home first-friendly side; complete post-match worlds independently retain both clubs' effects. These helpers and the country resource permit a small Swift sub-slice before full Living/Economy integration; passing them alone does not close the complete friendly/weekly transition.

No academy retain/sign/release, contract acceptance or subsequent match is auto-submitted. Full source pending queues remain in the output. Independent QA must replay capture, inspect source/data/ICU pins and compare actual Swift-computed complete states. Match playback, local atomic save/wallet/restart, device performance and full-game acceptance remain separate gates.

## Initial developer execution evidence (preserved history)

Syntax, actual capture, nonwriting verify and a fresh separate-output capture all passed on 2026-12-08. All three runs produced SHA256 `281e76f844861052d61fba953ac04203e5171c3269a8e2b36a01781a548a332d`: 18,539,602 bytes, three full transition cases, nine component cases, 87 source pins and 268 countries. Peak PHP memory was 148,570,112 bytes under the required 512M limit. There were no bootstrap failures or business-method substitutions.

The actual catalogue uses ICU78.3 and has canonical SHA256 `4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2`; ICU-data version is recorded separately in the fixture. All cases advance match/contract tick to1, calendar week to2 and weekly market tick from0 to1. Four trialists await explicit review. Actual weekly computer-transfer counts are3,1,3; the derived expiry case queues one human contract and releases one AI player. Friendly competitive fixtures and tables remain byte-canonically unchanged.

A separate Python check recomputed every full report/world/section/catalogue canonical hash, checked all87 actual source file hashes, country-code uniqueness, clocks, pending prospects and derived expiry outcomes. Independent replay and Swift full-transition comparison are still required; these are developer oracle checks, not local application acceptance.

## Corrected coverage and numeric provenance

The first capture's three complete cases and original nine helpers are unchanged. Review identified vacuous U18 coverage (no selected U18 participants) and missing numeric-type metadata. Four explicitly derived helper-only probes now cover participating17-year-olds with154/153 potential caps and fresh attributes, friendly adult skip, nonfriendly GK19 growth/adult age curve, legacy contract-clock normalization, and away-side fitness precedence for new/existing injuries, used substitutes, recovery and clamps. Complete small input worlds and actual computed expected worlds/changed rows are retained. These are component probes, not invented career match outcomes.

Derived kinds are `u18_development` (two), `contract_ensure`, and `fitness`. `input.world` contains the exact declared input; result_projection/friendly or starting/club_key/side supply the actual method arguments. The expected world, complete-player hash and complete changed rows bind the actual mutations. Existing normal helper inputs reconstruct their pre-world using their case_id and declared WorldFactory mutations.

Every normative case report/post-match state/weekly return/post-weekly state and helper expected output now has recursive float_paths and explicit float_count. Each observed PHP float would retain its exact path, PHP type, big-endian IEEE754 bits and actual SnapshotCodec canonical wrapper bytes. All observed counts are zero; no output was coerced or normalized to manufacture Double coverage. C's separate primitive number corpus remains the numeric formatting gate.

Corrected syntax/capture/nonwriting verify/fresh repeat passed with SHA256 `4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7`,18,567,527 bytes and peak148,602,880 bytes. Structural comparison confirms all three original full cases and all nine original expected helpers exactly unchanged after removing only the new numeric metadata. Derived changed-player counts are2,3,3,6; the original281e capture/manifest are preserved in workspace history. Independent corrected replay and Swift parity remain required.
