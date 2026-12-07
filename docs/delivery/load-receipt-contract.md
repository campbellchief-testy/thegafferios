# Load-specific receipt contract — API-LOAD-RECEIPT-008

**Decision:** extend the existing load-credit ledger with an owner-scoped read-only receipt lookup. This is a newly specified capability, not an endpoint already supported/deployed. Backend/iOS reviewed the minimal existing-persistence route. No package, migration, generic command registry or new write family is required.

## Existing persistence and limits

`CareerService::consumeLoad` records `career-load:<careerId>:<exact idempotency_key>` inside the existing transaction. `CreditService::consumeCareerLoad` appends an immutable consumption entry for limited loads (amount-1), or an unlimited entry (amount0), with user_id, reference, balance_after and timestamp. The unique reference and transaction bind that effect; repeat requests do not create another completed row. Public credit history omits the reference and is truncated, so a balance/history difference is not an operation receipt.

Validate both limited and unlimited cases through actual regression and controlled HTTP before claiming support. A legacy success without a matching retained row cannot be reconstructed from a balance: it remains unobserved. Ledger retention currently has no pruner; account deletion cascades records, and career deletion makes the owned route unavailable. Do not promise recovery after deletion or missing receipt retention. Current wallet balance may change after a load; the receipt's historical balance never substitutes for a fresh wallet read.

## Exact new route and response

Proposed route: `GET /api/v1/careers/{career}/loads/{idempotency_key}` under existing web auth/active-account middleware, with `whereUuid('idempotency_key')` matching the current UUID validator and preserving the original case. Malformed route UUID → shared opaque404. A valid route requires current career ownership before receipt lookup/disclosure. Cross-owner/missing/deleted career remains opaque404. No CSRF exemption, bearer API or public fixture control is added.

Both success outcomes use the existing `{data,meta:{request_id}}` envelope, HTTP200, and private/no-store cache headers. `data` has **exactly** these required fields:

| Field | Type / rule |
|---|---|
| schema_version | integer1 |
| family | string `career-load` |
| account_id | positive integer; authenticated owner |
| career_id | positive integer; owned route career |
| idempotency_key | exact validated original UUID string; no lowercasing/normalization |
| intent_sha256 |64lowercase hexadecimal characters; algorithm below |
| status | `completed` or `not_observed` |
| effect | null for not_observed; otherwise object with exactly `credits_consumed` (integer0 or1), `balance_after_load` (integer historical balance), `unlimited` (boolean) |
| completed_at | null for not_observed; otherwise ledger timestamp in UTC RFC3339 |

`completed` requires the owner user's exact matching immutable load entry, with consistent type/amount (`career_load_consumption`/-1 or `career_load_unlimited`/0). Query by user_id and derived reference using existing indexes, then compare the stored reference exactly (constant-time equality) before exposing it: a case-insensitive database collation must not acknowledge a different UUID byte sequence. No internal ledger ID/reference, secret, raw snapshot or another user's data is exposed. An inconsistent/corrupt row fails closed instead of manufacturing a receipt.

`not_observed` requires effect/completed_at null. It is **nonterminal**: an original request may still be in flight, a retained receipt may be missing, or case/identity may differ. It never means failed, safe to retry, safe to issue a new UUID, or safe to clear a pending journal. Error/timeout/404/invalid data are also unresolved. Lookup itself must not create a wallet, snapshot, load debit or ledger entry.

There is no expected_version or resulting career version: a career load consumes credit but does not advance the career head. This exception is intentional and follows the actual validated load contract. Do not invent a version field that appears to prove an unrelated writer's operation.

## One canonical client/server intent digest

The accepted validated intent is only family, authenticated account, route career and exact UUID. It is not an arbitrary raw HTTP body hash. No JSON canonicalization dependency is needed.

SHA256 input is this exact UTF-8/ASCII string, including final newline:

```text
career-load:v1
user=<positive base-10 account integer with no leading zero>
career=<positive base-10 career integer with no leading zero>
idempotency_key=<exact original validated UUID bytes and casing>
```

The result is lowercase hexadecimal. Native positive-safe-integer validation remains strict; booleans/fractions/string IDs do not become account IDs. UUID case is preserved in journal, actual POST and lookup; a lowercase/uppercase version has a different digest. This does not normalize historical case-insensitive POST behavior or authorize testing a different key as a retry. Golden vectors are in [load-intent-vectors.json](load-intent-vectors.json). Backend and native tests must consume the same vectors or byte-identical copies whose hash is recorded.

## Payload binding, acknowledgement and current balances

A native positive acknowledgement requires a latest successful lookup with matching schema/family/scope/account/career/exact UUID/digest, status completed and a valid consistent effect. Account/server switches, failed/malformed/negative refresh and a newer observation invalidate an older acknowledgement candidate. Journal revision and observation revision bind the acknowledgement; matching only balance, timestamp or version is insufficient.

Keep a confirmed resolution durable until the user-facing continuation has consumed it, so a crash after confirmation cannot accidentally dispatch a new credit-consuming load to resume. A subsequent current-wallet refresh updates displayed balance; never replace it with balance_after_load. Restored intents remain unresolved until this specific receipt is verified; login/logout/ordinary saved-state GET cannot erase them.

## Bounded backend implementation and verification

Activate in the existing isolated backend-live branch after API007 commit. Exact areas: `routes/web.php`; existing `CareerLoadController::show`; `CareerService::loadReceipt` with CreditLedgerEntry query/projection; focused existing load-controller tests; OpenAPI/new receipt schemas and generated types/compiler cases; opt-in controlled HTTP receipt/response-loss harness and runbook/evidence. No existing write-service change unless a separate reproducible defect demands it.

Required cases: paid and unlimited completed receipts; before-forward and after-commit response loss; nonterminal absent receipt; zero-credit and later-wallet-change reads; wrong owner/account/career/key/case and malformed UUID; no cookie/secret/internal reference exposure; exact digest vectors; UTC time/type consistency; lookup leaves wallet/ledger/head/snapshots unchanged; concurrent unrelated loads cannot satisfy another key. Preserve43/72/85/recovery probe modes and historical evidence. Real HTTP/source/compile evidence is not native Keychain/WK/device or broad command acceptance.

## Other operation families explicitly remain gated

Create has no client nonce; library names are not unique receipts. Match has no client nonce/canonical accepted payload receipt, and report-local action IDs/desired result do not attribute an unknown concurrent writer. Snapshot idempotency prefixes lack a complete original operation/payload receipt; manual-slot pointers can later change. These facts remain separate future contracts. This load-specific route is not a generic retry permission or an outcome API for create/match/economy/season commands.
