# MATCH013 first-friendly implementation review

Status: PASS for the bounded capability at isolated backend commit `0d26bd0fdcccabf29be3e49486676d71bc406cac`. Scope is keyed first friendly (-4), immutable operation receipt and shared schema/types; all other keyed fixture families must reject before simulation. Legacy unkeyed match behavior remains available.

## BUG-007 — corrupt snapshot headers accepted as completed match proof

Independent source review found that the draft receipt reader verified codec checksum and schema equality with the row but did not validate game_data_version or supported schema. A pure constructed immutable row using an existing actual report reproduced three invalid completed receipts: missing game-data header, changed game-data header, and unsupported matching row/envelope schema65535. A valid control also returned completed. The developer separately reproduced missing game_data_version via a fresh actual first-friendly controller case (200 instead of503). This can manufacture a completion classification from unsupported/corrupt evidence; it is not evidence of unauthorized access or another credit debit.

[Red fingerprint/result](evidence/match013-header-red.json), [repeatable pure probe](probes/match013-header.php). The probe does not execute HTTP, database, engine or head repair. The corrected reader validates a strict supported schema and the declared career game-data version before interpreting metadata. Independent corrected probe preserves the completed valid control and rejects all three invalid cases. The focused actual controller suite also passes its missing/wrong game-data and invalid matching schema corruption cases without head repair. BUG-007 is closed on this exact candidate; future bundle/schema compatibility remains unresolved503 until explicitly supported.

## Schema review finding

The initial keyed schema inherited legacy individual_tactics as object-or-array despite the strict keyed JSON boundary rejecting arrays. QA requested a keyed-only object schema and strict safe-integer limits; the legacy validator/schema must retain its existing array compatibility. The corrected keyed-only schema requires an object and safe integer bounds. Independent compiler checks accept keyed objects, reject keyed arrays, and retain legacy array compatibility.

## Boundaries

Source review checks lock-before-load/simulation, indexed historical receipt before current-version checks, canonical effective selection entering the engine, atomic snapshot/report/header advancement and fresh envelopes on later ordinary saves. QA independently matched all18 committed file hashes and ran30 focused controller/unit cases153 assertions plus three compiler cases (five compiler invocations), all passing. The prior existing unkeyed full-response134-assertion case and scoped formatting/generation checks are developer-attributed; unchanged broader suites were not repeated. [Final exact evidence](evidence/match013-independent-review.json), [focused log](evidence/match013-independent-focused.log), [compiler log](evidence/match013-independent-compiler.log). No real HTTP socket loss, MySQL concurrency, league/cup/season-final, Apple identity, native journal or app UI acceptance is implied.
