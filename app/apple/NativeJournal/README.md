# NATIVE-JOURNAL-006A — durable load-intent core

This standalone core performs **no HTTP, game command, credential handling or automatic retry**. It is not included in the Apple target or connected to the read-only game bridge. Only `career-load` is supported; no create/match/save/commerce payload can be recorded through its typed API. Project and host/client files remain unchanged in this slice.

## Exact intent and scope

`JournalScope` binds a positive safe-integer account ID to the configured application base, including its case-sensitive prefix. Scheme/host spelling, a default port and the missing final slash normalize consistently, so equivalent spellings cannot open parallel locks. Different application prefixes, ports, accounts and servers stay separate. URL credentials, query, fragment, percent-encoded/ambiguous paths and dot segments are rejected. HTTPS is required; DEBUG can explicitly permit loopback HTTP. The eventual verified-session adapter must use this same canonical scope.

`LoadIntent` stores positive career ID, the **exact UUID bytes/case**, and SHA256 of this ASCII preimage, including its final newline:

```text
career-load:v1
user=<decimal account>
career=<decimal career>
idempotency_key=<exact original UUID>
```

The byte-identical shared [golden vectors](../NativeJournalTests/load-intent-vectors.json) have SHA256 `bda4b4ce83ae7f5a629dfa6c5ab77f4ff20f3b0af8d006411da4847967bd39e0`. UUID validation uses the installed Laravel validator/whereUuid 8-4-4-4-12 hexadecimal shape without inventing a version/variant restriction. No expected/resulting career version is recorded for loads.

## Storage and lifecycle

Each explicit scope/account has one metadata file and advisory process lock in an explicitly supplied private directory. Directory mode700/file mode600 and ownership/regular-file checks apply; symlinks are refused. A bounded checksum envelope detects torn or inconsistent data. Replacement writes a private unique temporary file, flushes it, atomically renames it and flushes the directory. Reads, replacement and revision checks share the process lock. Lock contention rejects the operation; inaccessible/corrupt/write failures poison that instance rather than returning empty state or allowing dispatch. The old durable record remains the recovery source after an ordinary failed replacement.

`prepare` refuses to replace an unresolved intent and returns only after persistence. Prepared, dispatched, unknown and retained rejected states all require reconciliation, including after restart. Only the actor that freshly prepared a record can mark it dispatched; a restored prepared record has no such local permit. This core still sends no request and grants no network capability. Known predispatch/server rejections are recorded distinctly but do not release a lock in this packet; a real dispatch/rejection adapter remains later work.

Ordinary startup/login/logout/free saved-state reads never clear a journal. Future account/server switch integration calls `invalidateObservation` while retaining the unresolved domain record. Returning to the original verified scope restores its lock.

## Receipt and explicit continuation

`beginObservation` durably advances the observation generation and invalidates the previous candidate before a future adapter can look up a receipt. `observe` accepts only the exact nine-field **data object** from the frozen load-receipt contract, not an arbitrary HTTP envelope/body. It requires the supplied server/account scope and exact matching family/account/career/UUID/digest, strict wire booleans/integers, consistent limited/unlimited effect and UTC timestamp. A malformed, absent, negative, failed or older observation cannot resolve the intent. An acknowledgement requires the latest successful candidate, the same journal revision and current verified scope. Candidate receipts are local to an instance; a fresh instance needs another observation before acknowledgement.

`acknowledge` durably writes a confirmed resolution. It does not free the slot for a new load: after process death, that record permits only the explicit **noncharging continuation**. `consumeContinuation` atomically records that the continuation was consumed. A failed consume preserves the confirmed record and blocks another intent. The consumed record remains a bounded tombstone until a deliberate next `prepare` replaces it. Historical `balance_after_load` is receipt evidence only, never a current wallet balance.

The contract and vectors are the manager's frozen `load-receipt-contract.md` / `pending-journal-packet.md`; the backend receipt endpoint is a separately implemented/proved capability, not a route enabled by this native core.

## Reproduce verification

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  ./app/apple/test-native-journal.sh
```

Current developer checkpoint: **90 checks pass** using real temporary files and fresh instances/processes, including SIGKILL after prepared, unknown, confirmed and consumed persistence. Tests cover golden vectors/case, exclusive pending state, canonical and distinct scopes, observed revision/generation/account/server binding, failed/negative/malformed receipt, confirmed continuation, process locks, torn data, permission-denied read/write/consume, prior-record preservation and metadata-only serialization. Mac14 and iOS17 Simulator SDK source checks pass. A real inaccessible-lock test exposed an initially missing instance poison path; the transaction wrapper fixes it and the regression passes.

This verifies process interruption and ordinary tested filesystem failures. It does not prove physical power-loss durability, full-storage behavior, device file protection, iOS runtime/process death, actual Keychain/WebKit/custom-scheme crypto or native UI/game integration. No bridge/transport recovery lock is acknowledged by these tests, and no load/create/match/commerce write is enabled.
