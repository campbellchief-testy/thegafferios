# QA-SESSION-004C — native broker and real HTTP session checkset

Status: preparation for NATIVE-SESSION-004A and API-CSRF-004B; no execution pass is implied. Candidates and evidence must identify exact commit or base revision plus file hashes. Default game connection and all career writes remain gated. Coordinator Mac GUI is currently unavailable; available direct SDK and real local HTTP checks continue separately.

## Native boundary

| ID | Check | Expected result / evidence boundary |
|---|---|---|
| N004-01 | Default/unconfigured broker and missing explicit configuration | No request, credential prompt or invented successful identity. |
| N004-02 | HTTPS origin, credentials/fragment/query, application path, release HTTP and explicit debug loopback | Only exact configured origin/base accepted; no production HTTP exception. |
| N004-03 | Every allowed route/method plus lowercase/unsupported methods, path traversal, encoded delimiters, paid loads, order polling, writes, oversized/non-JSON bodies | Reject before network outside bounded allowlist. |
| N004-04 | Caller Cookie/Authorization/CSRF/Host and unknown headers | Native assembly owns credentials; no caller-controlled secret header passes. |
| N004-05 | Same-origin and cross-origin redirects, ordinary TLS | Fail closed; no credential forwarding or accept-all certificate behavior. |
| N004-06 | Bundled main-frame, iframe, remote navigation, another view/binding, invalid request URL | Bridge accepted only from bound trusted bundled main frame. Source/mocked checks do not prove actual WKFrameInfo behavior. |
| N004-07 | Session/XSRF cookies with wrong domain/path, secure flag, expired/removed cookie, percent-encoded encrypted XSRF | Scope/expiry enforced; current CSRF decoded exactly once and injected natively; cookie deletion removes old secret. |
| N004-08 | Reply/error/diagnostic payloads and bounded bodies | Only safe response headers/status/body; no cookies, password, Keychain material or secret logs. |
| N004-09 | Persist/restore/clear, failed storage and malformed stored cookie | Persist only eligible session credential; active identity rechecked before connected state. Mock-store tests remain distinct from actual Keychain runtime. |
| N004-10 | Overlapping login/logout/bootstrap/read and account switch with delayed prior response | No wrong-account hydration or stale session replacement; one session owner. |
| N004-11 | Lost response, abort, offline logout/restart and unknown domain command | No automatic domain retry, successful GET does not acknowledge uncertain command, local clearing does not claim server revocation. |
| Native004A | Secure random APIs at actual gaffer:// native origin | Observe crypto.randomUUID/getRandomValues in actual host before enabling creation/load/writes, or use injected secure platform implementation. Not closed by localhost. |

## Actual local HTTP middleware

| ID | Check | Expected result / evidence boundary |
|---|---|---|
| H004-01 | Bootstrap through real server with fresh cookie jar | Actual session and encrypted XSRF cookie attributes recorded without values. Local attributes are not production guarantees. |
| H004-02 | Login missing/wrong CSRF and valid encrypted-cookie-derived header | Real middleware rejects invalid token; valid existing route succeeds. No testing-environment CSRF bypass. |
| H004-03 | Invalid credentials, pending/suspended account, active account | Generic rejection preserves account privacy; only active identity accepted. |
| H004-04 | Authenticated me and logout, stale token/session after rotation | Actual identity and session rotation/invalidation, subsequent me rejected. Token rotation expectations follow observed source; do not assume login regenerates CSRF unless verified. |
| H004-05 | Two isolated cookie jars, suspension/revocation and expiry | No cross-account identity leakage; revoked/expired session rejected. Database/session fixtures remain resettable and local. |
| H004-06 | Origin/fetch-metadata request variants | Native request without forged browser headers still exercises token validation; do not accidentally satisfy same-origin metadata bypass. |

Record failed attempts as well as passes. Never save raw cookie jars, reusable session identifiers, login credentials, encrypted CSRF values or unredacted response bodies in committed evidence. HTTP probes prove current backend session behavior; they do not independently prove URLSession cookie parsing, WK bridge trust, actual Keychain, native sign-in UI, cold-process unknown recovery or full game journey.
