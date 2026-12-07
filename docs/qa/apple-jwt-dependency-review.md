# Apple JWT dependency review

PASS for the user-approved exact firebase/php-jwt7.2.2 dependency and focused crypto checks. QA independently verified all five candidate hashes, exactly one added package and119 unchanged existing package records. No prior package is removed or upgraded.

Independent execution against the actual installed library passes eight tests/38assertions in252ms. Tests generate transient RSA2048/P-256 keys, verify RS256/ES256 through actual JWK conversions and64-byte JOSE signing, reject tamper/wrong key/unknown kid/public-key HMAC confusion, reject exact-boundary expiry with zero leeway, and reject malformed JWK. Test clock/leeway is restored. No Laravel/database/provider is involved. [Execution log](evidence/apple-jwt-dependency-independent.log), [exact review](evidence/apple-jwt-dependency-review.json).

The coordinator's Composer audit is not clean:23 advisories affect four existing locked packages (Laravel18; Symfony http-kernel1, mailer2, routing2). No advisory was reported for the new JWT package. QA verified the raw audit hash and all packaged advisory IDs/counts; it did not independently rerun the network audit. Existing advisories remain an unresolved release/security gate. This dependency approval does not authorize unrelated upgrades or establish that those packages are safe.

A crypto library is only a primitive. Strict token JSON/types/claims, issuer/audience/subject/nonce, trusted keys/cache/algorithm policy, challenge replay/generation, provider code binding, atomic active-account/+500 registration, actual sessions and native Apple/Keychain/UI require later implementation evidence. These tests do not validate any real Apple token or enable an auth route.
