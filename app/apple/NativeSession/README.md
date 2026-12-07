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
