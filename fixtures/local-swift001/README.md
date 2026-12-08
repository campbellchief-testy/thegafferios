# LOCAL-SWIFT001-A — actual PHP RNG and catalogue oracle

Development/test fixture only. The installed game must never run this PHP tool, contact PHP for gameplay, or use these expected outputs as its simulation. This packet is RNG/catalogue parity, not a Swift WorldFactory, a generated career, a match or a local-playable acceptance claim. `rng-and-world-v1.json` contains no generated world snapshot.

The capture tool loads pinned pure `SeededRandom`, `SnapshotCodec`, `Position` and `WorldFactory` declarations from the clean read-only oracle at commit `3bb0dc5576841afe3cd68cf4910514b552dc1c67`. It does not load Composer/Laravel, instantiate WorldFactory, open a database, read credentials/saves, call APIs or make network requests. Reflection reads the actual private `DIVISIONS` declaration; Position must be declared because WorldFactory's other constant references its enum cases. Initial capture exposed that declaration prerequisite and was corrected before any fixture was written.

## Reproduce

With 64-bit PHP and an existing read-only checkout of the exact oracle:

```sh
php -d memory_limit=512M app/tools/capture_local_swift_oracles.php --oracle-root=/path/to/pinned/thegafferweb
php -d memory_limit=512M app/tools/capture_local_swift_oracles.php --oracle-root=/path/to/pinned/thegafferweb --verify
```

`--output=/path/to/existing-directory/fixture.json` selects a separate capture target. `--verify` recomputes actual PHP outputs and compares complete bytes without writing the fixture. Wrong revision, dirty tracked oracle, changed pinned source/data, wrong PHP integer width/memory baseline, invalid canonical bundle checksum or changed catalogue shape fail closed. No timestamp, absolute checkout path or random account data appears in the fixture. Standard output is a small result/hash/count summary.

## Stable schema1

- `oracle`: exact commit, relative source hashes and capture boundary. The data file is byte-pinned to SHA256 `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`; its declared internal checksum is independently validated using the actual pinned SnapshotCodec canonical bytes, excluding the checksum member.
- `rng_cases`:12 cases with `id`, signed `constructor_seed`, `initial_state`, ordered `operations`.
- `named_cases`:10 cases with `id`, signed `base_seed`, exact `stream`, `initial_state`, ordered `operations`. ASCII, Unicode, empty, long, colon, newline and NUL streams retain exact UTF-8 bytes. Do not normalize strings.
- Every operation has `kind` (`state`, `next`, `between`), `expected_value` (integer or null), `expected_error` (exact PHP throwable class `InvalidArgumentException` or null), and `expected_state`. Only `between` adds signed integer `min` and `max`. Errors retain null value and the actually observed state; state operations do not draw.
- `catalogue`: format_version2/version next-world-v1, canonical checksum, file bytes/hash, `ordered_divisions` (`name`, `club_keys`, `source_names`), `ordered_clubs` (`club_key`, `source_name`, `display_name`, `division`, `squad_size`, ordered `player_source_ids`), counts, squad_sizes and nonleague_counts. Source/display identities stay distinct. Actual order is Premier League, Championship, League One, League Two, Euro Super League, then English and European non-league. Five×16 playable clubs,176 total source clubs and3,520 source players;15 English/81 European non-league clubs.

Constructor inputs include0,1,65535,65536,negative values, above32-bit values and Int64.min/max. Each case executes27 operations:594 actual operations overall. The44 equal-bound calls consume a draw;22 invalid max<min calls throw without advancing. Extreme range widths/additions are source-supported and do not overflow PHP's signed64-bit arithmetic. Full-Int64-span modulo behavior is deliberately outside this packet and normal game callers; no invented overflow policy is asserted. Decode seeds/bounds with Int64-capable Swift JSON types, never JavaScript's lossy number representation.

## Observed developer checks

Actual PHP512 capture and `--verify` passed; a separate temporary capture was byte-identical. A mismatching fixture was rejected without being rewritten. Wrong memory baseline and wrong oracle revision were rejected. PHP syntax and static catalogue/operation shape checks passed. Artifact SHA256: `34d01176c85c190c8a1b417c9387a09096f6c3d69222dcadf2ee209e5b44baab`.

Independent QA must replay the tool and compare the actual Swift implementation against all relevant expected operations and catalogue order. A capture/repeat pass alone does not establish Swift parity, offline save/restart, game simulation, device performance or full-game coverage. The next oracle packet captures actual controlled WorldFactory outputs rather than manufacturing expected worlds.
