# Frontend 069 independent runtime evidence

## Accepted source and scope

- Base: `6c9051990ddb1f70971c8a90e28d80845bab86e3`
- QA authoring: `9fa3246` (`LocalBackendFrontendTests069` only)
- Production controller SHA-256: `282356c1bd4470e0ca361592f4c7bafde76aa9b03fef2e9988e94eef8efd28c7`
- QA suite SHA-256: `070341463800c5c7e8da011990d07ccaccfcd12f0629f1dbf18a53b791c57186`
- Bounds: no PHP comparison, wallet-500 run, live profile, Keychain, migration, WK/device run, or broad frontend064 rerun.

## Focused native gate

Command:

```sh
app/apple/LocalBackendFrontendTests069/test-native-backend-squad-transfers.sh
```

The corrected QA suite run retained at `/private/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend069-build.MQvqqE` began `2026-12-10 20:17:11 UTC` and ended `20:17:18 UTC`:

- protected C compile: exit 0
- Swift production/test compile: exit 1
- runtime: not started
- runner: exit 1
- posthash: not reached

The accepted production source does not compile: `LocalBackendFrontendController.swift` lines 237, 238, 243 and 244 call the throwing `n("selectionKey")` helper without `try` in the new list, withdraw, move-to-reserves and move-to-main branches. The full compiler stderr, input pins, commands, PIDs and timestamps remain in the retained directory. Production was not changed by independent QA.

An earlier pre-runtime authoring attempt is retained at `.../gaffer-backend-frontend069-build.4va4aI`; it stopped at Swift compile exit 1 on QA-only Swift whitespace syntax. That correction was incorporated into `9fa3246` before the production compile result above.

## Focused client gate

The dependency tree was used through a temporary symlink only. Both repository and external `package-lock.json` files had SHA-256 `72ba84a443ac958c19e458ec14115dfe59cf7f1b230c2aba655423a33b59d59f`. The link and generated cache were removed after the run.

```sh
app/client/node_modules/.bin/vitest run app/client/src/platform/backendLocalGamePlatformSquadTransfers069.test.ts
```

Result: exit 0; 1 file passed, 2 tests passed; Vitest 5.0.5; duration 116 ms. This validates the eight client request shapes and client-side invalid-key rejection, but cannot supersede the blocked native compile/runtime gate.

## Passing correction follow-up

The production correction and QA commits were integrated on accepted main `721a914e7ec6034b39cf5d1f8a4ccc36a6c55ea9`; the specific source correction is `f7cd96b` (`Fix typed player action throws`). Independent QA started a fresh branch at that exact main revision and made no source or test changes before rerunning.

Focused native command:

```sh
app/apple/LocalBackendFrontendTests069/test-native-backend-squad-transfers.sh
```

Retained run directory: `/private/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend069-build.O6kqwR`.

- runner: `2026-12-10 20:18:44–20:34:16 UTC`, exit 0
- protected C compile: exit 0
- Swift production/test compile: exit 0
- disposable native runtime: exit 0
- runtime result: `PASS069 cases=3 assertions=69 noPHP/no-live-profile`
- post-run source/resource verification: `ALL EXACT`
- pinned inputs: 146; pin-file SHA-256 `b612fb02d33e2e901be9015ac06d12bdc7ad4f5434f9e19d673c6a02e1027786`
- corrected controller SHA-256: `9b790661e11b86126a11f8a2a79285ab638c0f8bcfd41ef60a6655c8938875be`
- suite SHA-256: `070341463800c5c7e8da011990d07ccaccfcd12f0629f1dbf18a53b791c57186`
- runner SHA-256: `959c4b9c2b4bdac5e25f7861f64ceb8089b0465651b007640c2d2dc6fd61eb28`

The exact client069 test was then reconfirmed using the same temporary, lockfile-identical dependency link (`package-lock.json` SHA-256 `72ba84a443ac958c19e458ec14115dfe59cf7f1b230c2aba655423a33b59d59f`): 1 file passed, 2 tests passed, exit 0, 126 ms. The link and generated cache were removed. No broad suite or excluded PHP, wallet, live-profile, Keychain, migration, WK or device action was run.
