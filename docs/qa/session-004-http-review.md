# API-CSRF-004B — real HTTP session evidence review

**Result:** bounded real local HTTP session behavior passed in the coordinator's execution: 43 checks, exit 0. Independent QA inspected every sanitized result, verified all ten recorded source fingerprints against the candidate, and independently ran the corrected cookie-parser self-check. [Coordinator HTTP results](evidence/session004-coordinator-http.json), [independent source/evidence review](evidence/session004-independent-source-review.json). The earlier independent attempt stopped before HTTP readiness and remains recorded separately; it is not relabelled as a pass.

The actual local server ran Laravel13.37.0 under APP_ENV=local with a fresh isolated SQLite database and database sessions. Real CSRF middleware was enabled; no Sec-Fetch-Site same-origin bypass header was supplied. Existing bootstrap/login/me/logout routes worked without a new CSRF endpoint or runtime backend change.

Missing/wrong/stale/cross-session CSRF headers returned419. Active login accepted the once-decoded encrypted XSRF cookie; invalid, pending, suspended and nonexistent credentials returned the same generic422 error. Login invalidated the old anonymous identity; stale pre-login CSRF could not logout the authenticated session. Logout cleared authenticated identity and invalidated replayed prior session/CSRF. Two accounts stayed isolated. Session-cookie-only restore obtained fresh CSRF through bootstrap and revalidated identity. Direct local expiry/revocation/suspension fixture controls caused401, with both sessions rejected for all-session revoke/suspension.

Observed local cookies are host-only127.0.0.1, path/, SameSite=Lax and approximately120-minute expiry. The session cookie is HttpOnly; XSRF is not. Secure=false is deliberate explicit localhost HTTP fixture configuration, not an assertion about production HTTPS cookies. Committed evidence contains attributes/statuses and source hashes, no passwords, cookie/CSRF/session values or response bodies.

## Harness correction caught by execution

The first coordinator run reached bootstrap200, then the initial CookieJar attribute accessor missed lowercase Symfony SameSite attributes. The final harness parses original Set-Cookie headers with stdlib SimpleCookie, preserving all original HttpOnly/SameSite/domain/path/secure/expiry assertions. QA independently ran lowercase/title/mixed-case and absent-HttpOnly self-checks; the final real run verified actual attributes. This was a test-oracle defect corrected before acceptance, not a Laravel login defect.

## Open gates

These results prove existing backend behavior over controlled local HTTP. They do not prove native URLSession cookie parsing, actual Keychain persistence, WK main-frame bridge trust, production TLS/configuration, public password-reset endpoint behavior, native UI login, cold-process unknown-command recovery, session/device-management features or any career mutation. Revocation/expiry/suspension were injected through resettable local controls using the actual service/database, not public account-management flows. Native default remains unconfigured and career writes remain denied pending their own proof.
