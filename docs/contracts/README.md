# Apple API contracts and deterministic replay handoff

**Current app account contract:** [Apple sign-in/500 once-only allocation](../delivery/apple-sign-in-contract.md) supersedes final-product password/approval sign-in. Earlier SESSION-CONTRACT-004 remains reusable cookie/CSRF test infrastructure. New routes/provider verification are proposed/assigned, not already supported.


**Source:** captured web HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`. **Tasks:** TASK-004 / REQ-API-001 and TASK-005 / REQ-API-002. **Status:** actual contract inventory and replay fixtures delivered; native session/API agreement and complete transaction fixture catalogue remain open. These are development artifacts, not an accepted Apple app or proof of staging/production behavior.

- [Machine-readable player operation inventory](api-inventory.json) contains all 35 player operations, current FormRequest validation source, controller identity, response-data description, effect/error classification and inspected-source hashes.
- [Fixture catalogue and reset instructions](../../fixtures/README.md) links twelve actual seeded public replay reports, two labelled derived compatibility/presentation cases and their manifest. All files are test data derived from the imported football world; no real accounts, session material, credentials or saved careers are included.
- [Demonstrated gaps and bounded follow-on packets](native-gaps.md) separates existing services from missing native capabilities.

## Contract scope and transport

Player routes live in `web/backend/routes/web.php`, inside Laravel's web middleware/session/CSRF boundary, despite their `/api/v1/...` URL. `routes/api.php` only supplies health/readiness/echo/Stripe webhook infrastructure. Read-only clients must not mistake the captured OpenAPI document for a complete list: eight current player operations are absent there. The inventory flags those operations individually.

Current authentication is an approved active account's web session cookie. Login is `POST /api/v1/auth/login` with validated email/password; success is `data.authenticated=true` and session regeneration. Logout invalidates/regenerates session state; `GET /api/v1/auth/me` returns `data.id,email,role,account_state`. Authenticated player routes require `auth` and `EnsureActiveAccount`; career actions additionally authorize ownership via Gates. An inactive account's existing session is revoked. A failed login returns `422 invalid_credentials`; do not infer that this distinguishes approval status.

There is no observed native bearer/device-login/refresh/revoke API. The app therefore must not invent `Authorization: Bearer ...` behavior, put a password/token into ordinary preferences, or assume a bundled-webview origin can use the web session without a tested transport/CSRF design. The first renderer slice consumes local immutable replay JSON and sends no account/game command. Session design is a separate TASK-010 gate.

Success envelope: `{ "data": { ... }, "meta": { "request_id": "..." } }`. Domain errors use `{ "error": { "code": "...", "message": "...", "details": { ... } }, "meta": { "request_id": "..." } }`; details is optional. `request_id` correlates logs; it is not an idempotency token. Global handlers normalize authentication 401, authorization 403, missing resource 404, validation 422 (`error.details.fields`) and throttling 429. CSRF 419, framework maintenance, transport failures/timeouts and arbitrary 5xx bodies are not universally normalized by the captured exception configuration. Treat non-JSON responses defensively and retain uncertainty about mutation outcomes.

## Command identity, versions and load credits

`GET /api/v1/careers` returns only owned career representations; `GET /api/v1/careers/{career}` returns `data.career` and `data.state`. Career metadata includes `version`, season/week, recovery status and named save slots. The GET show path is the zero-load-credit saved-state refresh. Its snapshot recovery path can repair a corrupt head to the previous generation; “read” does not imply that recovery has no persistence effect. No new `refresh` endpoint needs inventing.

Ordinary loading separately invokes `POST /careers/{career}/loads` with UUID `idempotency_key`. It returns `data.loaded,balance,unlimited`; repeated identity uses the server credit ledger's same career-load reference. Insufficient load credit is `402 load_credits_exhausted`. Manual saves use UUID `idempotency_key`, `slot_name` and `expected_version`; success is 201 `data.saved,generation,slot_name`. Five named slots are allowed, saves do not consume load credits, and a key cannot be reused for a different save operation.

Match, live-management, economy, living-career and season commands carry `expected_version`; current APIs expose a career optimistic version rather than a separate native match-session revision. `SnapshotService` checks the locked head's version before checking its snapshot idempotency key. Therefore the presence of an operation UUID does **not** guarantee a stale replay will return its original success. Economy and living commands may compute in memory before the snapshot's final stale-version rejection. Do not automatically retry unknown mutations with a fresh version or new UUID.

Economy/living/live-management accept UUID `operation_id`. Match request identity is derived internally from fixture/version, and season completion has no general operation UUID in its current request. No general `GET /commands/{operation_id}` outcome lookup exists. On a lost response: stop mutations, free-refresh the saved career/read models, reconcile the specific fixture/contract/decision/ledger outcome and version, then let the player continue from saved state. Refresh itself must not trigger the ordinary-load debit. Unknown outcomes remain a release-relevant gap until task-specific recovery is tested.

## Match and replay contract

`POST /careers/{career}/matches` accepts fixture index (including -4…-1 friendlies), exactly eleven distinct starters, at most five named substitutes, supported formation, seven paired tactics, personal overrides, optional planned substitutions (at most three), playback mode (`full`, `key-actions`, `critical-only`, `instant`) and expected version. Match validity is also checked against club ownership, eligible players and calendar progression. No client score, seed, random state, fitness or outcome is accepted as match authority. Domain rejection is `409 match_rejected`.

The service resolves the match and commits the career before returning `data.match`. Current report data includes engine/ruleset identifiers, final scores, ordinary-vs-shootout resolution, statistics, lineups/formations/tactics, timeline/action IDs, compact packed frames and their public identity table, resolved strips and stadium. The public projector strips engine player keys from actions, remaps packed player keys to identity indexes and clears ball controlling-player keys. Do not interpret a packed index as a career selection key. Exact frame decoder behavior is the captured `matchPlayback.ts` contract.

`matches/live-management` accepts `operation=set-formation|substitution`, operation UUID, expected version, fixture index, minute, formation, eleven-player lineup, tactics and substitution keys where applicable. It returns `data.version,formation,tactics,substitutions_used,lineup`. These commands update saved managed-team/replay state; they do not rerun the already-generated result. Opening tactics/substitutions pauses playback. The spike's replay-only mode makes no live-management request.

Public rendering fields and API responses are distinct from persisted compact historical reports. The supplied replay fixtures preserve real engine events/frames and the actual public projection, but do not claim a database transaction or ledger/career version. The derived compact report covers the no-frame compatibility path without claiming an exported historical save. Exhausted-substitution and real career-transaction fixtures remain pending.

## First-journey interfaces

- Office/squad/fixtures/calendar use the actual `/football/{club,squad,fixtures,calendar,divisions}` read models, alongside economy and living-career views.
- Weekly finance and offers are economy commands such as `market-tick` and explicit offer/contract operations. Do not infer advancement by visiting Finance.
- Combined Club Decisions uses explicit economy renewal/release and living-career sign/retain/release trialist actions. The route must invoke real handlers rather than a placeholder that merely returns to Office.
- Summer training advances by living-career `advance-preseason-week`; the confirmed saved version must refresh before the next command. Both client and server reject a friendly while summer training is unfinished.
- Full authority/transaction fixtures FIX-J01…FIX-J05 require a controlled non-production account, isolated database and reset protocol. Those have not been provisioned by this read-only packet and are not substituted with invented successful API envelopes.

## Verification and owner agreement

The backend generator verifies all 199 live source files against the captured manifest before using the domain engine. Regeneration is byte-identical; an independent Python invariant check verifies hashes, score and shootout reconciliation, public identities and required highlight coverage. Independent QA separately repeated generation and checked frame coordinates/index bounds. These are replay/data checks, not HTTP, signed-app or device acceptance.

The iOS and QA owners received the immutable fixture path/schema and agreed the first spike is read-only. Activation of native sessions or career mutation requires a subsequent agreed concrete request/response/error contract and staged fixture environment. TASK-004 and TASK-005 remain partial until their remaining criteria are met.

## Captured world-data parity

[world-data-parity.json](world-data-parity.json) records source hashes and the five actual sixteen-club division fields. WorldFactory builds the selected world from those fields. Older 20/24-club prose must be reconciled explicitly before world acceptance; this packet does not replace the imported data or change scope.

The next source-contract correction is bounded in [API-CONTRACTS-003](next-openapi-packet.md); it is prepared for a separately assigned live-web worktree, not executed here.
