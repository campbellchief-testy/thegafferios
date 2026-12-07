# Career API transport — IOS-TRANSPORT-002

This is a disconnected, fault-tested client boundary. It is not a native authentication implementation or proof of a live career transaction. The preview does not instantiate it and remains read-only.

The backend and iOS owners agreed this behavior against the [actual contract inventory](../../../../docs/contracts/README.md), fixed at web revision `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`.

## Platform boundary

`createCareerTransport` requires an explicit HTTP API v1 base URL, credential mode, fetch adapter and CSRF-token provider. It never reads browser cookies/preferences, stores a password, adds a bearer token, creates native endpoints, generates an operation UUID or retries a request. Native session/origin/CSRF design must be approved and tested separately before connection.

Career IDs are positive safe integers, matching the current `Career` model, controller representation and player-client type. Saved JSON IDs must match the requested integer exactly; numeric strings are not silently treated as a successful response.

`mutate` accepts the six current versioned career POST resources: matches, live management, economy commands, living-career commands, manual saves and season completion. The body retains the caller's expected version and any existing operation identity. Endpoint-specific input validation remains with the caller/server; the transport does not claim the incomplete generated OpenAPI types describe every operation. The caller supplies a result decoder so an unreadable or malformed success cannot be treated as a confirmed save.

The pending slot is acquired before asynchronous token preparation. A concurrent mutation or refresh is rejected locally rather than queued. Cancellation or preparation failure before fetch sends nothing and releases the slot. Once dispatched, network failure, abort/timeout, malformed/undecodable success, unnormalized error or 5xx leaves an unknown-outcome lock. A normalized 401/402/403/404/422/429 is an explicit rejection. A normalized 409 requires saved-state refresh even when its broad domain error code does not distinguish a stale version from another rejection. HTML 409 remains unknown. Correlation request IDs are not idempotency tokens.

Callers can pass an AbortSignal, including their platform's bounded timeout signal. This slice does not choose a universal timeout value or claim the native lifecycle has supplied one. An abort after dispatch must not be interpreted as cancellation of the server command.

## Saved-state recovery

`refreshSavedCareer` only calls `GET /api/v1/careers/{career}`. It does not call the ordinary load/debit endpoint. It validates the saved career ID, positive integer version and state object, and returns the saved data without resubmitting the previous instruction. The backend can repair a damaged snapshot head during this GET; “free” means no load-credit command, not a guarantee of zero persistence effects.

Refreshes are serialized. A failed refresh invalidates any earlier refresh receipt and preserves the recovery lock. A successful refresh also preserves the lock: it cannot prove whether a particular fixture, contract, decision or ledger operation committed. The caller must inspect the returned saved state, reconcile that specific operation and explicitly call `acknowledgeSavedState` with the exact latest returned snapshot. A copied, older, wrong-career or unavailable receipt cannot release recovery. This acknowledgement enforces a deliberate client step; it is not a server outcome lookup or proof that business reconciliation is correct.

After acknowledgement, the next intentional command must be prepared by the caller from saved state/version. The helper never updates the old command's version, replaces its UUID or automatically sends it again. Keep one transport instance for the active client/session command coordinator; constructing competing instances is outside its local gate and must not be used to bypass recovery.

## Verification boundary

Vitest fault adapters exercise request shape, CSRF/session injection, concurrency, normalized errors, before/after lost-response behavior, aborts, invalid success, malformed/failed/overlapping refresh, exact-receipt acknowledgement and absence of the load/debit route. The simulated before/after commit counters are adapter-level fault examples, not an actual Laravel database or credit-ledger integration test.

Live native sessions, server operation reconciliation, real account isolation, durable recovery after process death, staging fixtures and physical-device checks remain open gates. No production request or credential was used to deliver this module.
