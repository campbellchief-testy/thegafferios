# Signed simulator fixture — Apple authorization is simulated

This is controlled test infrastructure, not a live Apple provider or production sign-in bypass. The app factory exists only under `DEBUG && targetEnvironment(simulator)`. It requires all explicit fields below, the existing opt-in insecure-loopback configuration, HTTP loopback with an explicit port/root path, and the actual preview bundle/client. Mac and Release cannot select it. Absent fixture fields keep the real Apple provider; partial/wrong fields reject configuration before a broker is created.

The visible header and account panel always show **SIMULATED APPLE PROVIDER — no Apple Account** while selected. The native authorizer signs the actual challenge nonce text digest with an in-memory RSA2048 PKCS#1 DER key using Security.framework RS256. The token has exactly iss/aud/sub/nonce/iat/exp, current whole-second iat and exp=iat+120; the compact JWT is also the test-only one-use code and stays within the frozen1024-byte bound. Only the separately marked backend fixture accepts it. No public signing/control endpoint, arbitrary issuer/audience/subject/key selector, game API or broker policy is added.

Fixed values:

- Client/bundle: `uk.co.thegafferfootballgame.preview`
- Mode: `signed-loopback-v1`
- Subject/native provider ID: `native.fixture.player`
- Kid: `fixtureAppleRSA`

The owning parent launches backend `--serve-apple-native` and supplies its private inherited `GAFFER_APPLE_FIXTURE_KEY_FD` pipe. Backend writes one ASCII base64 PKCS#1 DER line and closes the descriptor. Parent strips that LF without printing and passes the value only through the simulator launch process environment, never arguments/configuration/preferences/files/Keychain:

```text
SIMCTL_CHILD_GAFFER_NATIVE_APPLE_FIXTURE_MODE=signed-loopback-v1
SIMCTL_CHILD_GAFFER_NATIVE_APPLE_FIXTURE_SUBJECT=native.fixture.player
SIMCTL_CHILD_GAFFER_NATIVE_APPLE_FIXTURE_KID=fixtureAppleRSA
SIMCTL_CHILD_GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER=<private pipe value, never print>
```

Also map the public application_base/session_cookie_name/client_id to existing `SIMCTL_CHILD_GAFFER_NATIVE_BASE`, `SIMCTL_CHILD_GAFFER_NATIVE_COOKIE_NAME`, `SIMCTL_CHILD_GAFFER_NATIVE_APPLE_CLIENT_ID`, with `SIMCTL_CHILD_GAFFER_NATIVE_ALLOW_LOOPBACK=1`. Native ProcessInfo uses these names without SIMCTL_CHILD_. The actual authorization still sends the real bootstrap/CSRF/challenge/exchange/me/wallet requests through the private broker. Actual app Keychain and durable load journal are unchanged. Server registration grants500 atomically; the fixture login listener creates one real owned career without helper credits. Returning sign-in must preserve balance/career count.

Restore in this mode reports simulated authorized only for the exact fixed subject; another saved ID is notFound and cannot become this fixture account. The real AS credential-state API/revocation notifications are not claimed or mixed into this simulated provider. Native controls still check their real anchor/presentation/account/epoch and use the existing private session lifecycle. No key, code, JWT, raw nonce or state is bridged to JS or persisted. Only the necessary native provider ID/session enter the existing scoped Keychain record.

Developer checks:33 standalone tests pass for fixed configuration/partial/remote/wrong bundle/audience/subject/kid rejection, private DER/2048-bit enforcement, actual Security signature verification and tamper failure, exact claims/nonces/120-second TTL/1024-byte code and redacted descriptions. Initial synthetic SecKeyCreateRandomKey setup returned NSOSStatusErrorDomain/-50 in this host; test setup now generates foreign PKCS#1 DER through OpenSSL memory pipes without key arguments, stdout logging or files. The app uses Security.framework import/sign only and has no OpenSSL dependency. The standalone `GAFFER_FIXTURE_TEST` flag exposes only the signer/configuration helper to that test host; it never enables the app factory.

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer ./app/apple/test-native-apple-fixture.sh
```

Complete iOS17 Simulator DEBUG(source includes fixture), iOS17 Simulator Release(excludes fixture), and Mac14 DEBUG(excludes fixture) host source graphs typecheck without diagnostics. Project references and diff checks are in the handoff. Actual parent-key/native-to-Laravel interoperability, current-target fixture badge/sign-in/Office, real Keychain restart/journal, scene/frame controls and live Apple/device/capability acceptance remain separately recorded runtime gates. A synthetic provider success must never be labelled live Apple authorization. Keep a fixture alive during native relaunch tests; a newly reset synthetic database at the same origin/IDs needs explicitly owned test-container/journal isolation, never an automatic production journal reset.
