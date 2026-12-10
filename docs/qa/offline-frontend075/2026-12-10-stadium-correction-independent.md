# Independent stadium correction validation

Date: 2026-12-10

## Pins and exclusions

- Accepted main: `b3c953b8800362844f84cec26c91e2dae0e147d7`
- QA branch: `delivery/local-stadium075-correction-qa`
- Native harness SHA-256: `93609e392e65622baec626b64d383d51d17815caad5f91d370460c50837b5a83`
- Corrected controller SHA-256: `56658814dacc0eaf3b10ef71ab3870b14a5af4fdfd89019a8e23ff38bab03a26`
- The run used disposable SQLite data only. It did not use PHP, a live profile, Keychain, migration, WK/device runtime, wallet500, network or user data.

## Strict host verification

Both source-only verifiers exited 0 before the native run:

```text
prepare_backend_development_host.py --verify-inputs
verified=true compiled_sources=141
project_sha256=a858797eecd42e29aebdf4a1908a8bf39cf4d46e6c0099ea52b8e878503b31af
backend_payload_sha256=b8d6926bb33cebcfc6c777ef8ebccf4b7ad4670da68aae28aac200ed497a3105

prepare_backend_production_host.py --verify-inputs
verified=true compiled_sources=139
project_sha256=a858797eecd42e29aebdf4a1908a8bf39cf4d46e6c0099ea52b8e878503b31af
backend_payload_sha256=b8d6926bb33cebcfc6c777ef8ebccf4b7ad4670da68aae28aac200ed497a3105
```

## Native result

Pinned output: `/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend075-build.fXENef`

| Phase | UTC | Exit |
| --- | --- | ---: |
| protected C compile | 22:17:54 | 0 |
| Swift compile | 22:17:54–22:18:51 | 0 |
| native runtime | 22:18:51–22:29:57 | 133 |
| runner | 22:17:54–22:29:57 | 133 |

The stadium subcase is green and independently attributable despite the later runner exit. Its fresh second disposable career is a genuine ordinary native career: the real authority creates it with operation family `create`, then the real Controller rejects any opening offer with operation family `economy`; neither path adopts or continues legacy state.

The stage log advanced through:

```text
STAGE075 expected-success resumeLocalCareer
STAGE075 expected-success rejectLocalIncomingOffer
STAGE075 expected-success requestLocalStadium
STAGE075 expected-success resumeLocalCareer
```

The fourth line is the start of a separately created third career. Reaching it proves the entire stadium function returned without throwing. The pinned stadium function gates the request on a fresh same-revision snapshot with:

- continuation `office`;
- manager status `employed`;
- no current stadium project;
- cash at least 85,000 minor units;
- positive current capacity;
- `capabilities.requestStadium == true`;
- snapshot revision equal to the Store revision.

It then sends exactly `current capacity + 1` through the real Controller and asserts:

- a project with that exact target and `cost_minor_units == 85_000`;
- cash reduced by exactly 85,000;
- exactly one appended `stadium-commitment` ledger row with amount `-85_000` and the exact resulting balance;
- `capabilities.requestStadium == false` after publication;
- a duplicate target is rejected as `unsupportedProgression` / `rejectedBeforeAcceptance`;
- the duplicate leaves byte-stable Store evidence unchanged, while the first publication changed it.

The runner's normal postpin step was not reached because of the later live failure. An independent post-run check recomputed all 146 captured input pins: zero changed; pins-file SHA-256 `a1b2c457dc3a8780ac2ca7a035566997aea4037853197dc803a07b633721eb2a`.

## Separate live-report result

After the completed stadium subcase, the third disposable career progressed through `localTeamAdvice` and `playLocalMatch`, then failed at the already known later assertion:

```text
Swift/ErrorType.swift:254: Fatal error: Error raised at top level:
t.Storage053.Failure.assertion("full live report")
```

This does not invalidate the completed stadium career, which had already closed and advanced the harness to the separately constructed live-management career. No native retry or product change was made. This evidence does not claim full live-report closure, TASK-051 full-stadium closure or native real-time-clock authority.

## Focused client result

Using the already accepted offline dependency tree through a temporary symlink, with no install or network access:

```text
backendLocalGamePlatformStadium074.test.ts
backendLocalGamePlatformV2.test.ts
Test Files  2 passed (2)
Tests       20 passed (20)
Duration    881ms
```

Client source hashes:

- Stadium074: `d846520e69c5bbdd3afbc3f8df37cd087649d92086fca3f981bb606240da15f2`
- V2: `4bb9b97406f77edcd8e51784acb7d2f7818c084504e7938e413a97735f47e0dc`
