# PORT009 — independent typed native load-port review

**Bounded PASS:** QA froze 21 source/test/runner/document/dependency files, verified the final changed-code handoff hashes and independently passed 90 focused Foundation/URLProtocol/private-cookie/real-journal checks and 103 changed-broker compatibility checks. Release source typechecks passed for Mac14 and iOS17 simulator SDKs. All checks ran serially after the simulator was stopped; no prior journal/client suites were repeated. [Exact candidate/results](evidence/native-load-port-candidate.json), [focused output](evidence/native-load-port-independent-run.log), [broker compatibility](evidence/native-load-port-independent-broker-compatibility.log), [Mac source check](evidence/native-load-port-independent-macosx-typecheck.log), [iOS source check](evidence/native-load-port-independent-ios-typecheck.log).

## Dispatch and outcome boundaries

A typed target binds safe numeric career/account IDs, session epoch and exact UUID. The native-only builder retains the configured origin/application prefix. Generic read policy, SessionAction and WebKit bridge remain unable to dispatch loads or receipt lookup; no arbitrary URL/method/header/body is introduced. The broker holds admission across cookie/CSRF/body preparation and the adapter's fresh verified-context and real durable journal checks. Dispatched phase, original intent and actual journal revision must match before the one-use permit is consumed. Stale revision/epoch and duplicate permits produce no extra simulated wire attempt.

Private request purpose now distinguishes read, authentication and domain load. Only authentication controls uncertainAuthentication. Domain response loss, server errors, malformed replies/cookies and invalid load success leave domain recovery unresolved through the journal. A definite unauthenticated reply can clear auth while retaining domain intent. Normalized exhaustion remains a distinct retained rejection, not permission to retry. Received POST 200 still requires separate latest receipt observation and explicit acknowledgement. Receipt data is validated by the journal; free saved-career continuation is account/epoch checked and validated by LoadFlow before exposing transient state.

The existing ephemeral private cookie jar, once-decoded XSRF, normal TLS, redirect denial, response/body bounds and safe headers are reused. No actual server, credentials, journal directory or load UI is configured by this packet. domainWritesEnabled stays false for the app.

## Pre-freeze source correction

QA source review found initial 401/402 classification accepted any error dictionary, including missing/wrongly typed fields, while fixtures used a generic invented error code. The corrected source requires bounded nonempty code/message and the actual unauthenticated/load_credits_exhausted codes before those outcomes count as normalized. Added malformed-map cases remain unknown and preserve active auth. These changes passed the independent 90 checks. This finding was source-reviewed before the final freeze; no independent red execution or production failure is claimed.

## Open proof

This packet adds the native-only network implementation but tests it through Foundation URLProtocol, not actual backend HTTP. Separate controlled wire/fault proof must join real API008 receipts and journal persistence, with exact attempt/ledger/head counters and before-forward/after-commit independent cases. Separate-process journal restoration with fresh authentication must not be labelled Keychain restore, and no credential files may be used to simulate it. Actual Keychain, trusted WK behavior/crypto, connected UI, iOS/device flow and full game journey remain open. No app mutation or generic command retry is enabled here.
