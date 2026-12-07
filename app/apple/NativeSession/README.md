# Restricted session core checkpoint (NATIVE-SESSION-004A)

This is a headless, unconnected core. It is not yet included in the Apple application target and exposes no WebKit bridge. The preview still has no configured server or credentials. All career writes and commerce remain denied.

`SessionConfiguration` requires an explicit application base and actual session-cookie name. Release accepts HTTPS only; DEBUG additionally permits explicitly requested loopback HTTP. Application prefixes are retained. Only the existing root bootstrap, login/logout, identity and approved career reads are allowed. Redirects are always denied, including redirects within the configured origin. Native frame policy requires the bundled main frame, matching view, exact custom-scheme document/origin and per-view binding; actual WebKit enforcement is the next slice.

`SessionHTTPClient` uses an ephemeral URLSession with no shared cookie store, cache or credential store, ordinary system TLS validation, fixed timeouts and a streaming response-size limit. `PrivateCookieJar` owns only the explicitly named session and XSRF cookies, checks origin/path/security/expiry, and decodes the XSRF value exactly once. Bootstrap HTML and Set-Cookie headers are never returned to script. No token, cookie or password is logged.

`NativeSessionBroker` serializes actions. Login requires both an actual boolean authentication reply and verified active identity. Only the session cookie is persisted, scoped to application base and account ID. Restore revalidates cookie attributes, bootstraps fresh XSRF and confirms the saved account. Keychain uses WhenUnlockedThisDeviceOnly, without synchronization; tests substitute a memory store. A dispatched authentication change with lost, malformed, server-error or unverifiable identity response locks further sign-in. Explicit local reset permits fresh intent and states that server revocation is unconfirmed. It does not acknowledge any domain transaction. Reads cannot release a domain recovery lock.

## Reproduce the bounded checks

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  ./app/apple/test-native-core.sh
```

The runner directly compiles the Swift sources with the installed SDK and executes 86 counted policy/cookie/session checks using actual Foundation URLProtocol and a mock secure store. It covers combined Set-Cookie/Expires parsing, HttpOnly round-trip, once-decoded XSRF, credential rotation/restore, account mismatch, persisted-cookie rejection, explicit 401/422 rejection, unknown POST outcomes (including normalized 500, malformed booleans/HTML/JSON/cookies and post-login identity failure), secure-store failure, local recovery, overlapping actions, stale account reads and response-size limits. Foundation URL.path omits a trailing slash even where URL.absoluteString retains it; the test oracle compares the configured URL.path rather than changing URL policy.

Actual Foundation HTTP against the controlled Laravel server, actual Keychain persistence/restore, WebKit bridge/frame behavior, custom-scheme crypto capabilities and iOS/device behavior remain unverified in this checkpoint. The backend's separate controlled HTTP evidence does not establish those native results. No default server, guessed production cookie name, new CSRF endpoint, bearer token or domain write is introduced.

## Controlled actual Foundation HTTP probe

`../test-native-live.sh --compile-only` builds the separate `build-native-tests/session-live-probe` executable. Without that flag it runs the probe. Use `DEVELOPER_DIR` as above. The coordinator starts the isolated backend `tools/test_real_session.py --serve` and supplies these variables directly to the child process:

- `GAFFER_PROBE_BASE`: explicit `http://127.0.0.1:<controlled-port>/`, with no query, credentials or fragment.
- `GAFFER_PROBE_COOKIE_NAME`: actual configured session-cookie name from the harness readiness JSON.
- `GAFFER_PROBE_PASSWORD`: ephemeral fixture password inherited through process environment only.

The probe uses only the harness's synthetic `alpha@session-probe.example.test` account. It performs bootstrap, incorrect-password rejection, login/identity, free career-library GET, session-only restoration using a fresh private URLSession, logout, original-session rejection and revoked saved-session replay. Authentication actions change only the isolated test session; no career creation/load/save or game command is sent. Standard output is sanitized JSON with check names and results; failures expose only a stage and fixed error code. Do not enable shell tracing or include environment/response dumps in evidence. Missing configuration fails closed. The root-controlled harness owns teardown and temporary data cleanup.

A successful run proves this core's actual Foundation cookie/CSRF/session behavior against that controlled HTTP backend. Storage remains a memory substitute, not actual Keychain. This probe does not exercise native stale-CSRF negatives, server fixture expiry/suspension controls, production TLS deployment, WebKit, SwiftUI or device behavior. Actual evidence is recorded separately by the coordinator; compiling this probe alone is not an HTTP pass.

Coordinator verification: the fresh-compiled live probe passed all **14 checks** against the isolated Laravel server (backend `fe6aa58`, native core `fbd50be`). The sanitized workspace evidence is `work/native-live-session-evidence.json`, with nine source fingerprints covering five core files, the probe/runner and two backend helpers. The coordinator supplied a generated password only through process environment; the server was stopped normally and temporary database/storage removed. Actual Foundation cookie/expiry parsing, native CSRF login, free reads, session-only restore and server-invalidated replay are verified for that explicit controlled loopback setup. Actual Keychain, WebKit and device gates remain open.

## NATIVE-BRIDGE005 implementation checkpoint

The Apple target now includes the native session core and restricted WebKit host. The default build has no configured server and sends no network requests. Configure explicit `GafferApplicationBase` / `GafferSessionCookieName` Info values for an approved server; DEBUG additionally accepts process-only `GAFFER_NATIVE_BASE`, `GAFFER_NATIVE_COOKIE_NAME` and `GAFFER_NATIVE_ALLOW_LOOPBACK=1`. DEBUG is explicitly set in the project. Release never reads these debug environment overrides and never permits loopback HTTP. No production URL or session-cookie name is assumed.

The native **Connection test** sheet uses native email/SecureField controls; password submission stays in Swift and is cleared from the form immediately. Explicit sign-in bootstraps and confirms identity through the same broker/Keychain owner used by WebKit reads. Restore, identity check, sign-out and local clear are deliberate actions. Native auth actions reload the bundled game so the previous account's UI is discarded. The host now preserves platform safe areas rather than applying the prototype's `.ignoresSafeArea`; device layout still needs actual verification.

`ReadOnlyWebBridge` installs a main-frame-only, per-view `gafferNative` wrapper. Every message checks the actual WKScriptMessage WebView, main frame, request URL and security origin plus binding. `ReadBridgeRequest` permits only bounded, exact-key status/read/secure-UUID messages; reads supply numeric account ID and epoch and cannot supply URL, method, headers, cookies or body. The private URLSession remains the only native cookie owner; WK uses nonpersistent website data. Main-frame navigation allows only the exact bundled index document (fragment allowed), subframe/remote navigation and popups are denied, and asset files are confined after resolving symlinks. A missing or rejected bridge keeps the game disconnected.

The client serializes read jobs, captures identity before enqueueing and rechecks before dispatch and after reply. Prior-account/epoch jobs and expired-session bodies are discarded; status updates unmount the game on sign-out. It never queues an authentication action, retries an operation, calls POST loads or acknowledges the career-transport recovery lock. Actual PlayerGame source/provenance remains unchanged, with its existing mutation/commerce guards.

The explicit asynchronous native UUID provider does **not** replace synchronous `crypto.randomUUID` or `getRandomValues`. Helper tests establish the native provider contract only; actual browser crypto capabilities at `gaffer://app` have not yet been measured or wired to the captured game call sites. Career writes stay blocked until that compatibility gate and transaction reconciliation are satisfied.

Current preparation checks: **103** native Foundation/policy/message checks, **211** client tests and production client build pass; full app source checks pass for Mac and iOS17 Simulator SDKs, and project syntax validates. The Xcode Beta `@State` macro initially attempted a forbidden nested sandbox process during headless compilation; ordinary ObservableObject/StateObject form state avoids that macro dependency without changing compiler security settings. These checks do not establish an actual WebKit message origin, native credential form, Keychain persistence, full Xcode project build, iOS safe-area behavior or connected game journey. The earlier 14-check real HTTP proof used a mock secure store and remains separately attributed.
