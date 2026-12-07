# SESSION-CONTRACT-004 — reuse the existing Laravel session through a native HTTP broker

**Superseded for final app login by DEC-013:** [APPLE-AUTH-014](../delivery/apple-sign-in-contract.md) requires native Sign in with Apple, verified new-app autoactivation and500 once-only server registration credits. Email/password login and manual approval below describe historical/test transport only; keep their evidence intact. The private cookie/CSRF/Keychain/epoch owner may be reused after a verified Apple exchange. No Apple provider/grant acceptance is implied.


**Recommendation:** implement a bounded native `URLSession` cookie/CSRF broker behind the bundled WebKit game. Reuse the actual Laravel web session guard and current routes. Do not add Sanctum, invent bearer endpoints, weaken CSRF, or rely on direct cross-origin JavaScript fetch from `gaffer://app`.

**Status:** implementation recommendation/contract for coordinated review, not an observed working native login. Installed Laravel framework is13.37.0. The source checkout remains clean at the captured3b baseline; isolated BUG-002 fix and API-contract changes are not deployed by this decision. The root has proved the bundled Mac WebKit prototype builds/runs, not that account/network integration works.

## Why this is the smallest complete route to test first

Actual `routes/web.php` owns `/api/v1/auth/login|logout|me` and all player routes under web session/CSRF middleware. Login uses active account credentials and regenerates the session; logout invalidates it/regenerates CSRF. `EnsureActiveAccount` revokes inactive-account sessions. `PasswordResetService` and administrative password/email changes call `SessionRevoker`, which deletes the user's database sessions and clears remember token. `config/session.php` defaults to database storage,120-minute lifetime, HttpOnly session cookie and SameSite=Lax; actual deployment settings must be verified rather than assumed.

The prototype serves trusted bundled code at a custom scheme. Direct `fetch` from that scheme to the site is a different origin and is not evidence of same-origin cookies/CORS/CSRF behavior. A native URLSession broker controls one fixed server origin and a private cookie store and can reuse the session without opening cross-origin browser credentials or adding a token dependency. This is a design inference from inspected source and platform APIs; it needs the tests below.

## Wire contract: existing routes only

Use an explicitly configured HTTPS application base (including `/game/` where configured) and API base `<application-base>/api/v1/`; never hardcode a new endpoint into production. Development loopback HTTP can be an explicit debug-only configuration, never a blanket production ATS exception.

| Step | Actual request | Required handling |
|---|---|---|
| Bootstrap | `GET <application-base>/` through native session | Receive matching session and encrypted `XSRF-TOKEN` cookies through current web middleware. If actual deployment cannot issue them here, stop and name the backend gap; do not silently invent `/sanctum/csrf-cookie`. |
| Login | `POST api/v1/auth/login` JSON `{email,password}` with current `X-XSRF-TOKEN` | Native layer injects the current cookie-derived CSRF value and handles regenerated session cookies.422 generic invalid credentials is not an approval-status enumeration. No password persistence. |
| Confirm identity | `GET api/v1/auth/me` | Parse actual numeric user ID, email/role/account_state. Show connected player only after active identity confirmation; compare account before hydrating cache. |
| Player reads/commands | Actual route/method/body from agreed inventory | Preserve numeric career IDs, expected version and operation identities. Inject cookies/CSRF natively; transport remains no-auto-retry and recovery lock remains specific-command reconciled. |
| Logout current | `POST api/v1/auth/logout` | On confirmed success clear native private cookie jar/Keychain, app-specific data/cache and pending UI. If offline, local credentials can be cleared but UI must not claim server session revoked.401 can also clear local expired credentials. |
| Reopen | Restore only eligible session credential from Keychain, bootstrap/confirm identity | A stored cookie does not prove an active account/session. Expired/revoked state returns to sign-in. Never use saved password to silently relogin. |

The backend response envelope/error formats remain actual current `ApiResponse`, with defensive handling for HTML419/maintenance/proxy/5xx/non-JSON. Mutation response loss is still unknown; a subsequent successful saved-career GET is not enough to prove which operation committed. Keep the IOS-TRANSPORT-002 explicit saved-state reconciliation gate. Logout/login and account switch must not clear unresolved domain uncertainty by pretending the command failed; preserve non-secret command identity under the correct account for reconciliation.

## Native ownership and trusted boundary

- Use an ephemeral URLSession configuration/private in-memory cookie store; disable unrelated shared caches/credential stores. Persist only the allowlisted session cookie material required for restart in Apple Keychain, keyed by configured origin/account and device-only accessibility appropriate to foreground gameplay. Do not persist passwords or expose session/XSRF cookies to JavaScript, logs, crash data, UserDefaults or ordinary web storage.
- Validate host, port, scheme, application/API prefix, exact route patterns/methods, payload/body bounds and allowed content types. Reject URL credentials, arbitrary hosts, path traversal, arbitrary Cookie/Authorization/CSRF headers, and server redirects outside the configured origin. Use normal system TLS validation; no accept-all certificate callback or fake `Sec-Fetch-Site` header.
- The broker handles only trusted bundled main-frame requests. Validate actual `WKScriptMessage.frameInfo` main-frame/origin/request URL and a per-view binding; remote navigation, iframe or another window cannot acquire bridge privileges. Reject external web navigation or open approved external links outside the privileged WebView. Test this actual custom-scheme origin; do not assume a Swift source check proves the trust gate.
- Keep browser and native transports distinct. Browser mode uses its explicit same-origin dev/proxy session; native mode supplies request results through the broker and manages CSRF itself. It must not read `document.cookie` or receive native cookies. Any CSRF placeholder in the JS adapter is ignored/overwritten by native request assembly, never trusted or advertised as a token.
- Broker reply: request ID plus actual HTTP status, bounded response body and safe headers such as Content-Type/X-Request-ID. Never forward Set-Cookie or secret headers to script. Timeouts/cancellation after dispatch are unknown outcomes, not automatic resend. Actor/task cancellation must not imply the server rolled back.
- Session/XSRF rotation is implemented from actual cookie responses and current domain/path constraints, matching the web client's once-decoded XSRF header behavior; test actual server cookies rather than assuming Foundation parsing/percent decoding. The broker is the sole native cookie owner; do not create a divergent WK cookie jar and URLSession jar.

This selection does not create short-lived bearer access tokens, rotating refresh-token APIs, device listing or universal idempotency. The session's actual expiry/renewal is the existing Laravel session behavior. If validated cookie transport cannot satisfy required controls, reopen the decision with concrete failures rather than silently choosing a weaker policy.

## Explicit remaining full-product session gaps

Current logout covers this session. Password reset/suspension/admin changes revoke all database sessions. There is no current player device/session-list, revoke-selected or logout-all API. These remain required follow-on work; the cookie broker does not close TASK-010/011 alone.

Prepare a small scoped backend extension using existing session records/SessionRevoker and no new dependency: owner-scoped session/device metadata, safe public session reference rather than exposing reusable session credentials, revoke-selected and revoke-all/current behavior with CSRF and active-account authorization. Exact route names, public reference encoding, bounds/privacy fields and response semantics must be agreed before code; this paragraph does not document a proposed URL as existing. Follow existing app structure/rules, add meaningful authorization/revocation tests and retain existing web behavior. No refresh token table/package is needed merely to rename a cookie session.

## Bounded next packets

**NATIVE-SESSION-004A (iOS):** implement broker/Keychain and injection boundaries plus request validation using URLProtocol-controlled responses and Swift tests; preserve the read-only preview default and add a dedicated explicit connection test screen. Do not mount unrestricted mutating full game until trusted transport/identity/unknown-write behavior is exercised against a controlled local or staging account. Keychain/package targets and Xcode project changes are owned by iOS; root coordinates native UI builds to avoid simultaneous project edits.

**API-CSRF-004B (backend):** after OpenAPI omissions packet, verify actual GET bootstrap/session/XSRF/login/me/logout behavior under real CSRF middleware and resettable test database; current PHPUnit feature tests disable CSRF by default and cannot prove this path alone. Provide actual sanitized request/response/cookie attributes and rejection/rotation/revocation results. Implement only demonstrated existing-route gaps. Keep live-web source unchanged; use the isolated authorized worktree.

**QA-SESSION-004C:** test local broker origin/method/header/redirect denial, secret nonexposure, Keychain restore/clear, generic login errors, expired/revoked/suspended sessions, two-account isolation, reconnect/process death and unknown-write lock. Record exact HTTP/native environment; do not count mocked transport as actual ledger/session integration. Device/session-management closure remains separately tested when implemented.

## Official references checked alongside installed source

- [Laravel13 CSRF](https://laravel.com/php/docs/csrf): encrypted XSRF cookie/header handling; current local `PreventRequestForgery` confirms token fallback when same-origin metadata is absent.
- [Laravel13 authentication](https://laravel.com/php/docs/13.x/authentication): session logout/invalidation behavior. Actual local controllers/services determine supported capabilities.
- [Apple URLSession configuration](https://developer.apple.com/documentation/Foundation/URLSessionConfiguration) and [ephemeral sessions](https://developer.apple.com/documentation/foundation/urlsessionconfiguration/ephemeral): ephemeral storage is in memory rather than persisted by default; explicit Keychain persistence is an app responsibility.
