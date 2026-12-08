# Native signed simulator fixture review

PASS for the eight-file frozen slice. Independent exact-copy SDK compilation/execution passed 33 checks (exit 0). Candidate and dependency hashes matched before and after execution.

The app factory is compiled only for DEBUG simulator; the standalone test flag exposes the signer helper without enabling the app factory on Mac or Release. Selection requires explicitly enabled HTTP loopback with a port/root path, exact preview bundle/audience, fixed mode/subject/key identifier and canonical bounded base64 private DER. The signer verifies actual RSA2048 private-key import and exact exported representation, produces six nonce-bound claims, a two-minute TTL and a bounded RS256 credential/code. Tests verify the actual Security signature, tamper rejection and configuration/description redaction using foreign PKCS1 DER from memory-only test key setup.

Host integration keeps the existing broker/driver, uses the fixed synthetic subject for simulated credential state and displays a badge in the header and account panel. Real Apple revocation notifications are not mixed into this simulated mode. No key or token is passed to JavaScript, preferences or logs by the reviewed paths. Developer complete iOS Debug/Release and Mac Debug source graphs remain attributed checks.

No actual native-to-server signature interoperability, visible badge/sign-in, Keychain persistence, connected Office or live Apple authorization is accepted by this source/test review. These require separate current-target runtime evidence.
