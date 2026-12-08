# Local Swift game foundation (001-A)

These four pure Swift files are the first on-device game port. They do not call a server, SessionBroker, WebKit, or a remote save/credit service. They are currently standalone and are not an app feature or a generated/playable career.

`SeededRandom` translates the actual PHP 16-bit generator, including named SHA-256 streams, inclusive ranges, equal-bound draws and invalid-range non-consumption. Checked overflowing intervals reject without drawing; normal game and source-supported Int64 edge intervals are checked against actual PHP outputs.

`GameDataBundle` accepts only the byte-identical approved 1,287,434-byte resource, SHA-256 `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`. The five division order is explicit; JSON dictionary iteration is not world order. All 176 squads / 3,520 players and their source order are compared with the PHP capture. The canonical checksum is checked separately from the artifact byte hash.

`LocalJSONValue` preserves null, boolean, signed Int64, finite floating value, string, array order and object fields. Integer tokens outside signed Int64, duplicate or canonically equivalent duplicate keys, malformed JSON, oversized input and excessive depth reject. Float values retain their numeric kind (including 1.0); original float spelling and object insertion order are not part of the value contract. Object keys encode in UTF-8 order. The actual integer-only catalogue matches PHP canonical bytes; general PHP floating-number formatting parity is not claimed. `LocalWorldState` is only a private schema-1 value envelope, not WorldFactory, a save transaction, or a canned career.

Run `app/apple/test-native-local-game-engine.sh`. It compiles only this module and its tests using Xcode Beta. Its expected RNG/catalogue values come from `fixtures/local-swift001/rng-and-world-v1.json`, actual PHP capture SHA-256 `34d01176c85c190c8a1b417c9387a09096f6c3d69222dcadf2ee209e5b44baab`. During isolated source review `GAFFER_LOCAL_ORACLE` can name that exact immutable fixture; the runner verifies its hash. No PHP or network process is needed to run the Swift tests.

WorldFactory, compatibility/spatial simulation, AI/report production, weekly effects, the durable local initial-500 ledger and atomic local save/load/restart remain following implementation slices. No hybrid HTTP evidence closes those requirements.
