# Next coordinated delivery packets

**Checkpoint:** 7 December 2026. Current iOS baseline `97c1408`; native broker core and API match-input correction are active in isolated owner workspaces. Continue ready work under the existing authorization and commit every slice. These packets do not unlock all source-client writes.

## NATIVE-BRIDGE-005 — trusted native identity and read-only full client

**Owner:** iOS developer, followed by independent QA. **Depends on:** NATIVE-SESSION-004A reviewed and committed, role worktree synchronized to the integrated candidate. Root coordinates Xcode project changes so GUI/build work does not race the developer.

Use the existing full PlayerGame port, existing transport and one private native URLSession/cookie/Keychain owner. Do not rebuild game screens as a gallery or introduce bearer endpoints/dependencies. The native default remains unconfigured; a controlled development connection must be explicit and cannot become an arbitrary URL proxy.

Acceptance and handoff:

1. Accept privileged requests only from the trusted bundled main frame and its active view binding. Enforce origin, route/method, header, payload and redirect policy. Deny remote pages, iframes, unknown paths and JavaScript-supplied cookies/authorization/CSRF credentials. Never expose native session/XSRF material to script, storage or diagnostics.
2. Exercise actual bootstrap → login → current-user identity and read-only PlayerGame through the broker against the controlled local API. Preserve generic invalid-credential behavior, account/cache isolation and source labels. Only confirmed active identity can mount owned reads. Logout, restore, expiry and revocation follow the agreed current session contract; failed/offline logout never falsely claims server revocation.
3. Continue rejecting all career business mutations and commerce in this packet. A free saved-career GET is a read, not authorization to clear an unknown-command lock. The newer transport requires explicit operation-specific reconciliation; copied legacy UI cannot bypass it.
4. Before enabling any later create/load/command path, verify real custom-scheme `crypto.randomUUID` and `getRandomValues`. If unavailable, inject a secure native UUID/random helper with meaningful tests; never use Math.random. Until actual custom-scheme execution is possible, keep this compatibility gate open rather than assuming success or failure.
5. Record native policy/unit checks separately from actual HTTP/browser/native observations. Produce exact commit and source hash, bridge request/response contract, enabled read paths, denied paths, safe cookie attributes and open Keychain/process-death/device/production-TLS limits. No secret values in evidence. QA independently reviews the exact candidate; root can perform attributed native GUI checks when the Mac is accessible.

This is a bounded identity/read integration slice. Ordinary credit-consuming career load, match submission and settlement remain later controlled commands after API-CAREER-PROOF-005 and durable reconciliation evidence.

## API-CAREER-PROOF-005 — real owned career and load-credit contracts

**Owner:** backend developer in the isolated backend-live branch, followed by independent QA/source-evidence review and coordinator execution where host binding is restricted. **Depends on:** API-INPUT-004 reviewed and committed. Preserve the default 43-check session harness; this is an opt-in extension, not a replacement for prior evidence.

Reuse actual Laravel HTTP, real CSRF middleware under APP_ENV=local, a fresh temporary SQLite database/database sessions and synthetic owned fixture accounts. Do not load a production environment, connect a user save, add public test-control routes or change runtime business rules. Initial precise scope is the existing two harness files plus runbook and sanitized evidence; any proven business defect is a separate regression/fix slice.

Acceptance and handoff:

1. Controlled active owner creates a real career through the current validated request, then lists/shows it through actual controllers. Verify numeric IDs, source data/version, private ownership and saved head/version fields using sanitized fixture statistics. No invented success envelopes or domain-only reports count as this proof.
2. Repeated free GET saved-state refresh and manual save do not debit load credits. Exercise a named save and its same-key duplicate plus stale-version rejection; verify actual head/generation/ledger effects rather than inferring from HTTP success.
3. Seed a known two-credit opening balance through existing CreditService and a synthetic factory administrator, recording the opening ledger entry as a fixture control rather than a public admin endpoint. Ordinary loads consume two → one → zero; repeating the same load key never double-debits. Further loads return the actual 402 exhaustion state, repeated failure does not change wallet/ledger/head, and free refresh/manual saves remain available.
4. A second active account cannot list/read/load/save the owner's career and cannot alter either wallet/ledger/head. Unknown IDs/ownership failures use actual current status/body rules; do not invent a different response solely for the test.
5. Reset returns exact expected account/credit/career state in an isolated run. Preserve real CSRF negative cases and session renewal. Evidence contains statuses, counters, hashes and assertions, never passwords/session tokens/cookie values or private saves. If a command response is lost, do not infer universal idempotency: add only a precisely evidenced reconciliation case; full unknown-write/ledger recovery remains open until tested.
6. Independently review harness/source/results and run the opt-in real HTTP proof through the coordinator when required. Commit the slice and evidence before the next packet, recording actual source revision and limitations. Frozen 3b fixtures remain reproducible from their pinned source; isolated world/contract fixes do not silently refresh them.

## Subsequent queue after these slices

Continue one bounded packet at a time: actual save-room load/read selection with proven credit semantics; local lineup/tactical draft and safe confirmed submission; immutable watched match; genuine weekly settlement and explicit renewal/academy decisions; then remaining market, finance, competitions and living-career paths. Before enabling each mutation family, test unknown outcome and durable operation-specific reconciliation, including process interruption. Native store capabilities remain behind their actual verified-purchase contract.

Missing GUI/device evidence blocks its own criterion and is tracked with an owner. It does not pause unrelated code, contract, fixture or CLI work. Full M0–M9 scope and final owner-authorized submission remain unchanged.

## Dependency interpretation

Preparation and proof-of-concept work may advance against an explicitly agreed interface/fixture handoff while a whole-task device or production gate remains open. This does not waive dependencies, select a production shell or enable unproved live writes. Record the narrow handoff used and keep the corresponding acceptance/production promotion gate blocked until its actual evidence exists.
