# Pure next-friendly domain slice

`LocalNextFriendly.play(world:fixtureIndex:selection:mode:catalogue:)` computes only the next `-3`, `-2` or `-1` friendly from a supplied local world. It derives sides, opponent, date, round and SHA-based slot seed; runs the real local selection/spatial engines and ordered match aftermath; appends the actual result and private compact report; and returns a separate full public report. Weekly processing and explicit choices are separate operations.

The original pure source checkpoint kept this directory unselected. Native activation now selects **only `LocalNextFriendly.swift`** in the app project and rule-input list; tests, oracle, capture tool and documentation remain development-only. The original pure checkpoint left the first-friendly coordinator/controller/store/capabilities/client/rule identity unchanged. The subsequent native activation changes the separately owned controller/bridge/build closure; the first-friendly coordinator remains byte-identical. League/season support remains disabled; native/client screen activation and release gates require their separate recorded verification. Small private helper duplication from the reviewed first-friendly coordinator intentionally avoids changing its selected rule identity. The whole retained prefix is structurally checked and preserved; structural checks do not cryptographically authenticate historical bytes.

The dedicated runner compiles the existing pure engines plus only these new Swift files. Its tests freshly generate custom human club 0 and existing European club worlds, then compare all four actual PHP-captured matches, full public reports, saved compact reports and separate weekly/explicit-choice phases. The first round uses the unchanged first-friendly coordinator. Source expected data is read by tests only. Separate test processes retain all expected fields but bound each career's allocation lifetime. The 128 MiB fixture decoder allowance is test-only.

```sh
GAFFER_NEXT_FRIENDLY_ORACLE=/absolute/path/to/next-friendly-oracle.json \
  bash app/apple/test-native-local-next-friendly.sh
```

Oracle SHA-256: `a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1` (actual capture; independent PHP70221 replay and Swift19455 focused QA passed). Source: immutable captured `PlayMatchService.php` selection, friendly preconditions/seed, reports and ordered aftermath, with the already reviewed local domain helpers. No HTTP, app/profile access, expected-result production reads or current-game mutations occur in this runner.

Developer full-sequence execution: recovery session4507 passed 4,311,942 exact typed assertions across eight matches, eight separate weekly phases and 37 explicit choices, with zero production corrections. Initial session12268 was interrupted with no recoverable exit/result; it is not a parity pass or failure. A test-only progress amendment made the recovery log unbuffered.

Final test-only delta: `--focused` reads the exact captured pre-second custom-club and pre-fourth nonzero European-club states, compares complete computed worlds/public/compact/fixture/seed/prefix, exercises malformed/order/duplicate/away controls and repeats the same second input deterministically. The default also includes that repeat. This delta passed independent Swift19455 compilation/execution (632,561 focused checks); the earlier developer full-sequence count excludes it. There is no developer full-eight repeat.

```sh
GAFFER_NEXT_FRIENDLY_ORACLE=/absolute/path/to/next-friendly-oracle.json \
  bash app/apple/test-native-local-next-friendly.sh --focused
```

The oracle includes no naturally expired senior players; that branch is not newly exercised here. Its explicit choices are source academy retain/release and exact-batch KeepOpen. Full-mode parity is captured; other playback modes reuse the existing projector but are not claimed independently captured here.


Pure checkpoint evidence is immutable: developer4507 full8/8weekly/37choices passed4,311,942 typed assertions; independent PHP70221 source replay/guards and independent Swift19455 focused history/determinism passed632,561. The accepted pure source commit was041779c (main80ed995). Preserve those original four-file/oracle hashes; prose updates here do not rewrite that evidence. To reproduce the protected80 oracle capture, use its recorded pure checkout/commit and source guard, not this activated controller/selected closure. Do not silently restamp the protection table after activation.
