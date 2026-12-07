# NATIVE-LOAD-WIRE010 native consumer

This is a standalone Foundation/HTTP probe of the committed private native port, LoadFlow and durable journal. It does not change the app target, WebKit bridge, PlayerGame, native UI or game-write capability. The backend fixture/relay must be committed and pinned before coordinator execution. No production service, user career or password is used.

## Frozen fixture interface

The test-only backend mode supplies a sanitized JSON file with `application_base`, `api_base`, `session_cookie_name` and `scenarios`. Each of `success`, `after_commit`, `before_forward`, `process_resume` supplies `email`, `account_id`, `career_id`, `idempotency_key`, `opening_balance:2` and actual `opening_version:1`. The application origin is explicitly configured loopback HTTP, normally the fixed relay at127.0.0.1:18766; all bootstrap/auth/read/load/receipt traffic uses that same origin. The fixed backend upstream normally uses18765. The exact UUID/case from each independent fixture is passed directly to the real journal/LoadFlow; no production nonce override or replacement UUID is introduced.

Only the generated per-run `GAFFER_PROBE_PASSWORD` is inherited through process environment. It is never an argument, configuration-file field, output value or credential file. The probe's session-secret store is memory-only. Every new process deliberately bootstraps/signs in to the same synthetic account; this is not Keychain or cookie persistence proof.

## Build once, execute separate processes

Ask the coordinator for the serialized compiler slot; do not compile alongside guest boot or independent QA. Build once:

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  ./app/apple/test-native-load-wire.sh --compile-only
```

Then invoke `app/apple/build-native-tests/load-wire-probe` directly for each process, with nonsecret arguments:

```text
--config <absolute fixture JSON path>
--scenario success|after_commit|before_forward|process_resume
--mode exercise|attempt|confirm|continue
--journal-dir <absolute private directory>
[--stop-after unknown|confirmed|consumed]
```

Use mode `exercise` for each of the first three scenarios and a distinct journal directory per scenario. Keep the same backend fixture alive; do not reset an unknown operation away.

For `process_resume`, use the **same** directory and original config/key across these fresh processes:

1. `attempt --stop-after unknown`: authenticates, persists the exact intent, attempts the privately armed after-commit load, confirms only that the caller response was lost and the journal/auth separation remains correct. Writes sanitized PASS JSON then deliberately SIGKILLs itself.
2. `confirm --stop-after confirmed`: freshly authenticates; does not attempt another load. Reads the exact public receipt, deliberately invokes explicit acknowledgement, persists confirmed noncharging continuation, emits evidence then SIGKILLs itself.
3. `continue --stop-after consumed`: freshly authenticates; only free saved-career/current-wallet GETs run. Consumes the durable continuation, emits evidence then SIGKILLs itself.
4. `continue` again: freshly authenticates and performs the free resume from the consumed record, with no load or receipt request.

The coordinator must expect signal9 for the three planned interruptions and verify their final sanitized JSON/phase. The process does not erase the journal or dump credentials. The fixture owns final server/database/journal cleanup after all evidence is inspected.

## What is asserted

Ordinary paid and after-commit cases use one logical native load call, actual completed receipt data, separate explicit acknowledgement, validated free career continuation and an independent fresh wallet GET. The controlled final wallet must be1, while the receipt's historical balance remains separately labeled. Career ID/version and a hash of public saved state are emitted; raw saves are not. The coordinator compares public opening/continuation hashes and independent backend head/snapshot/ledger effects.

Before-forward must have a strictly decoded **valid not_observed** receipt for the original intent. Merely catching `receiptRequired` is insufficient because that also covers malformed/missing receipts. `ObservedPort` records the result of `LoadReceipt(data:matching:)` for this assertion. The journal remains unknown/blocked, continuation is rejected, the fresh wallet remains2 and no new attempt/key is sent. The private database cannot clear that public recovery lock.

The JSON includes logical port counts, direct public-read counts, scenario/mode, journal phase/revision, canonical intent digest, fixture-file hash, current-wallet read and public state hashes. These are **not actual wire-attempt counters**. The relay must independently record caller attempts/upstream forwards, including any hidden Foundation resend, and the backend must verify debit/head/snapshot effects. An unexpected resend or status is a failed proof, not silently accepted because idempotency prevented another debit.

Failed/malformed/cross-account receipt candidates were covered by the preceding focused90 tests; this real-wire packet does not falsely claim to inject those additional backend responses. Actual Keychain, trusted WebKit frame/crypto, native Mac/iOS UI, device performance and the full watched-match/accounts/decisions journey remain open. The corrected probe compiled without diagnostics before the attributed coordinator execution below. Code and runner remained unchanged after that execution; this runbook records its results.

## Attributed actual HTTP and process proof

The coordinator executed the corrected binary against backend fixture commit `540ecdce622a62c4ebeacc2dfd71675df3cdcfba`. All **seven native process phases passed**, with46 actual relay calls. [The sanitized coordinator evidence](../../../docs/qa/evidence/wire010-coordinator-native-http.json) records source/binary/config fingerprints, public results, relay counters and independent backend effects. [Independent QA review](../../../docs/qa/native-load-wire-review.md) records its provenance and bounded acceptance.

| Scenario / mode | Exit | Durable final phase | Actual load caller attempts / forwards |
|---|---:|---|---|
| success / exercise |0|consumed|1 /1|
| after_commit / exercise |0|consumed|1 /1|
| before_forward / exercise |0|unknown|1 /0|
| process_resume / attempt |SIGKILL|unknown|1 /1 total for this scenario|
| process_resume / confirm |SIGKILL|confirmed|unchanged|
| process_resume / continue |SIGKILL|consumed|unchanged|
| process_resume / continue again |0|consumed|unchanged|

The relay observed one load caller attempt per scenario and zero unexpected resends. Both after-commit drops withheld115 response-body bytes after actual upstream200; before-forward dropped without an upstream load. Exact fault markers/statuses/drop counts, absence of relay errors/denials and actual ledger entries were checked. Three paid debit entries total were added, each amount-1 with balance1; before-forward retained balance2 and its unresolved journal. Career head/snapshot metadata and public opening/continued saved-state hashes remained unchanged. Original intent/config fingerprints matched across the fresh native processes.

Each positive recovery used its exact public completed receipt before deliberate acknowledgement and free continuation. Before-forward required a strictly valid not_observed receipt and could not continue. Current wallets were separately fetched and checked as1 for resolved paid cases and2 for before-forward; historical receipt balances were never used to release a lock or substitute for that read.

The three signal9 exits were deliberate interruptions after durable unknown, confirmed and consumed stages. Later native processes freshly authenticated the same account using the memory-only secret store and original journal/key. This proves the controlled native HTTP/journal restart path without credential-file restoration. The fixture exited0 with owned cleanup; no raw credentials, saves or HTTP bodies are in the committed evidence.

Remaining gates: actual Keychain persistence, privileged WebKit/frame/crypto checks, app-facing load/resume UI, iOS process interruption/device protection, production TLS and the full watched-match/accounts/decisions journey. This proof adds no native UI or general game-write capability and includes no focus/zoom changes.
