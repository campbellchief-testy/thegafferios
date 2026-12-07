# NATIVE-LOAD-PORT009 — restricted private native transport

This packet implements `LoadSessionPort` against the existing private `NativeSessionBroker`. It adds no app UI, WebKit message, generic POST proxy or PlayerGame command. `domainWritesEnabled` remains false. The existing general/native-WebKit read allowlists remain unchanged: their `/loads` POST and receipt path are still denied.

## Typed request and ownership

`NativeLoadTarget` validates positive safe account/career IDs, current epoch and the exact 8-4-4-4-12 hexadecimal UUID. It has no URL/header/body fields. A separate native URL builder retains application prefix and exact UUID casing. The broker constructs only:

- POST `<application-base>/api/v1/careers/<career>/loads`, JSON containing only the original `idempotency_key`.
- GET `<application-base>/api/v1/careers/<career>/loads/<exact-key>` for the public receipt.
- Existing GET `<application-base>/api/v1/careers/<career>` for free continuation.

The adapter derives the canonical journal scope from the actual configured broker/application base and verified account, using the same normalization as `JournalScope`. No default server or credentials are supplied. The session broker stays independent of journal/LoadFlow types; its native-only authorization callback is implemented by `NativeCareerLoadPort`.

## Last predispatch checks and separate uncertainty

The broker holds actor admission across local cookie/CSRF/body preparation and authorization. The adapter then checks the current verified scope/account/epoch and reads the **actual durable journal file**, requiring dispatched phase, exact intent and permit revision. It consumes the one-use permit with those current values. The broker rechecks its account/epoch after the callback and starts one HTTP attempt. It does not accept a cached revision or recreate permission on restart.

Private request purpose now distinguishes read, authentication and career load. Only authentication sets `authDispatched` or turns an error into uncertain authentication. Domain response loss, HTML/malformed JSON, invalid response cookies, server500 or invalid load-result types leave the domain outcome unresolved through LoadFlow/journal. A definitive normalized401 may clear auth credentials/epoch without deleting that journal. Known rejection stays retained according to the current core limitation; it is not a retry permit.

The load success body is checked for actual `loaded: true`, integer balance and boolean unlimited fields, but it is never treated as an acknowledgement or exposed as a fabricated career state. Receipt responses are unwrapped to their exact data object; the journal validates all nine fields, scope/identity/UUID/digest/effect/time and latest observation generation. Explicit acknowledgement remains separate. Saved-career GET returns only after current identity/epoch checks; LoadFlow validates career/version/state and rechecks the durable continuation before returning it.

The same private ephemeral URLSession, cookie jar, once-decoded XSRF, normal TLS, redirect denial, request/reply limits and safe header handling apply. There is no authentication-refresh retry, automatic resend, new UUID or cookie/token/password in JavaScript. Actual Keychain is not exercised by the focused test store.

## Focused preparation checks

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  ./app/apple/test-native-core.sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  ./app/apple/test-native-load-port.sh
```

Run compilers sequentially on the coordinator's slot. The103 broker compatibility checks passed after the purpose refactor. The new suite combines actual Foundation URLProtocol/private cookie handling with real temporary journals. It checks exact load/receipt routing and UUID body, durable dispatched state before the request, auth/domain separation, loss before/after simulated commit, malformed/500/401/402 outcomes, stale revision/epoch and duplicate permit rejection, invalid newer receipts, explicit acknowledgement and free continuation counts. It is **not** real backend HTTP or actual ledger evidence.

After code/QA commit, a separate controlled Foundation HTTP probe must exercise paid success and before-forward/after-commit loss, with real API008 receipts, real temporary journal, independent fixture scopes, request/ledger/head counters and restart continuation. The current backend `--serve` only seeds accounts; it needs a guarded fixture mode for an owned career/opening balance and an allowlisted pass-through fault relay for the broker's fixed origin. No public test-control endpoint is needed. Passwords remain process environment only; outputs contain only sanitized counts/hashes/IDs/results.

The backend's corrected99 HTTP receipt proof and Swift receipt decoding are prerequisites already attributed separately. They do not establish this port's real native HTTP behavior. App target integration, real Keychain/WebKit/crypto, connected Mac/iOS UI, physical-device behavior and the following PlayerGame native load/resume hook remain separate gates. Existing PlayerGame `openCareer` and hash hydration still cannot send commands through the read-only bridge.

Developer code checkpoint: **103 broker compatibility checks and66 focused port checks pass**, compiled/executed sequentially. The first focused positive-fixture run failed because its request-body oracle read only `httpBody`; Foundation delivered the body through `httpBodyStream`. The bounded stream-aware test reader fixes that oracle and verifies the exact original UUID body. No production transport change was needed for that failure. SDK/independent QA checks and the later real HTTP/fault proof remain separate until recorded.

Review correction: an error dictionary alone is insufficient to classify a known rejection. The native domain path now requires a bounded nonempty string code and message, with exact `unauthenticated` for definitive401 and `load_credits_exhausted` for402. Empty/numeric/blank-message/wrong-code401 maps remain domain-unknown and do not clear verified identity. Focused fixtures use the actual endpoint codes/messages. After this correction, **90 focused port checks and103 broker checks pass**, and release Mac14/iOS17 Simulator source checks pass, all run serially. The first66-check result above is historical; independent review uses the corrected candidate.
