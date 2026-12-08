# LOCAL-MATCH003-C — actual match-kernel oracles

Development-only expected outputs. The game must generate its own worlds, legal selections, compatibility outcomes and spatial frames in Swift. Neither PHP nor these fixture outcomes may be used as a production runtime engine. Weekly rules, local persistence/credits and an offline playable remain separate gates.

## Reproduce

```sh
php -d memory_limit=512M app/tools/capture_local_match_oracles.php --oracle-root=/path/to/pinned/thegafferweb
php -d memory_limit=512M app/tools/capture_local_match_oracles.php --oracle-root=/path/to/pinned/thegafferweb --verify
```

`--output=/path/to/existing-directory/fixture.json` writes elsewhere; `--verify` recomputes and compares complete bytes without overwriting. A pinned synchronous B CLI child generates actual fresh WorldFactory inputs in a temporary controlled file, then exits before the parent reads it. The temporary file is removed in finally. No committed expected world is used instead of generation. A/B source remains unchanged. The child supplies actual source/dependency pins; the parent adds actual physical App-class paths and checks the clean3bb revision after simulation. No gameAPI, server, account, kernel, .env or network call is used. Capture uses PHP512 and serialize_precision=-1.

## Schema1

`worlds` retains exact B-style inputs and canonical world hashes; Swift must call its actual factory. `helper_cases` is flat `{kind,id,input,expected}` for formation_tactics, player_skills, suitability, confidence, strength, validation, attempt and goal_pattern. All helpers call actual PHP methods; RNG probes record seed/before state and final_state. Validation mutations are explicit derived boundary inputs, not accepted production world generation.

Five `cases` retain explicit source inputs, ordered XI/bench/tactics, both complete raw expected_compatibility and expected_spatial, their canonical hashes, final RNG states, measured feature counts and source float paths. The first two use actual first-friendly opponent/date/seed from generated custom/nonzero worlds; the second adds an explicit legal outfield plan and individual passing/possession. The remaining three use clubs0/19 and seeds1/2/16 with knockouttrue as labelled pure kernel probes; they are not owned calendar knockouts and receive no invented public competition metadata. Feature coverage is observed, never edited into outcomes.

Spatial calls compatibility internally, seeds its own PRNG from compatibility final_seed, then replaces the legacy replay and final_seed. Preserve that order. Packed/unpacked modes, actions, frame links, goal/card/injury/substitution events and shootout counters are authoritative outputs. For actual friendlies, expected_public/expected_compact use the actual pure PlayMatchService projection methods via reflection without constructing the service. These are domain/Viewer projections, not a claim that the complete endpoint or career aftermath ran. Raw keys and public frame identity indices remain distinct.

`numeric_cases` retains PHP float type, big-endian IEEE754 hex, actual SnapshotCodec wrapped canonical bytes, and actual round outputs at precision0/1/2 (bits/bytes plus safe integer cast where applicable). It includes literals covering halves, signed zero, decimal/exponent behavior and unique actual floating values discovered in results/helpers. `float_paths` retains every actual source float path/type/bits/bytes; an empty list means no float was found, not manufactured coverage. JSON can encode PHP float1.0 as1 and negative zero as-0: reconstruct source type from the explicit metadata when testing number representation. Default acceptance is exact source semantics/canonical bytes, with no broad tolerance, output coercion or fixture normalization. Actual integer-valued frames remain integers.

Independent QA must replay capture and compare actual Swift helper/kernel outputs, including actions/frames/RNG and unseen inputs. Primitive parity or a displayed PHP replay alone does not complete the Swift match port; actual local Retro playback and later full offline state transitions still require runtime evidence.

## Observed developer checks

PHP512 syntax, actual capture, --verify and a fresh separate capture/cmp passed without source corrections. Artifact SHA256 `df2bd09e710a30eb44897cc2508e394c98ed44190f440ccd712df1c2310c0928`;5,700,893 bytes; measured parent peak127,336,448 bytes. The B child also remains within its separately measured512M limit and exits before parent decoding.

515 helper cases:133 formation/tactics,32 player skills,169 suitability,12 confidence,2 strengths,10 validation,24 attempt and133 goal-pattern cases. Sixteen actual PHP numeric cases cover representation/rounding; all raw/public/compact match outputs and helpers had **zero observed PHP float fields** in this corpus. Internal simulation still uses floating intermediates; no report Double coverage is fabricated or inferred. Numeric strings include actual positive0 as `{"value":0}` and negative zero as `{"value":-0}` (quoted JSON strings in the fixture retain the full bytes).

| Actual case | Score | Actions | Spatial frames | Observed branch |
|---|---|---|---|---|
| first-friendly-custom-packed |1–2|32|463|one card/one CPU substitution|
| first-friendly-nonzero-planned-individual-unpacked |0–0|30|488|three cards/two substitutions; explicit home plan|
| kernel-seed1-knockout-packed |2–3|30|498|two cards/two substitutions|
| kernel-seed2-knockout-packed |1–2|32|564|one injury/four cards/extra time|
| kernel-seed16-knockout-packed |0–0|44|600|extra time and sudden-death shootout, separate from ordinary goals|

A separate developer Python canonicalizer reproduced every full compatibility/spatial/public/compact hash, checked ordered A001… IDs and score/event consistency, timeline frame bounds, monotonic/pitch-bounded frames, packed five-value tuples and public identity indices, unchanged initial worlds through selection, matching compact/full action IDs and all68 source/data/autoload pins. These static checks are not independent QA or Swift simulation evidence. Full penalty miss-subtype coverage, additional tactical/availability branches, end-to-end career aftermath, weekly/local storage and device/UI acceptance remain open.
