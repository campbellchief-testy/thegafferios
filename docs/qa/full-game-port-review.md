# IOS-FULL-GAME-003 — bounded source-port review

Independent QA reviewed a frozen copy of the iOS developer candidate, before integration. [Exact provenance](evidence/full-game-candidate-provenance.json) records the candidate path, base revision, each file hash and QA copy; this is not an integrated-revision or full-game runtime acceptance.

## Independently executed

All 191 unit/regression checks in 12 files passed, and the full production build passed. [Regression output](evidence/full-game-independent-regression.log), [build output](evidence/full-game-independent-build.log). Dependencies were copied from the coordinator's clean locked install after lockfile equality; independent QA does not claim a separate clean install.

All 60 manifest source/runtime pairs were independently hashed against the frozen source: 59 unchanged, only PlayerGame adapted. The complete PlayerGame dependency graph plus original global index.css and unused captured generated types are included. [Adaptation diff](evidence/full-game-adaptation.diff). Original game styles and renderer remain byte-identical. This demonstrates preservation of source, not measured native visual parity.

## Code and boundary findings

The actual component wraps the injected provider with the read-only policy; a raw provider cannot bypass it. The default connection fails closed and does not mount PlayerGame. Allowed reads exclude paid career loads, order polling, absolute URLs and query/path variants. All non-GET requests and GET bodies reject before the provider. The port has no implicit saved-career GET acknowledgement of the typed transport lock; an explicit cross-helper fault test retains unknown outcome after free refresh.

Stripe mount-return polling/checkout redirection is removed; Store purchase controls are disabled with truthful unavailable/reference-price copy. The original manual is available offline and identified as web reference. The separate fixture mounts the actual SaveRoom/Store; it supplies no fake Office or accepted full journey.

No blocking code finding remains for this bounded disconnected/read-only port. Coordinator browser observations for default connection, manual, SaveRoom/Store and old payment-return URL still need separate evidence. CLI browser, full native journey, physical devices, commerce, authenticated native requests, visual geometry/performance and operation reconciliation are not accepted here.

## Native004A — unresolved secure-context prerequisite

PlayerGame retains nine crypto.randomUUID call sites and secure random seed generation through getRandomValues. Availability in the real gaffer:// WKWebView custom-scheme context has not been observed; the previous Mac runtime smoke covered MatchViewer. This is an unverified platform prerequisite, not a confirmed defect. Before enabling career creation/load/commands, verify these APIs in the actual native host. If unavailable, provide an injected platform UUID/secure-random implementation; do not substitute Math.random. Localhost tests and a copied source graph do not close this gate.
