# NATIVE-JOURNAL-006A — durable load intent before any command enablement

**Owner:** iOS developer, independent QA. **Status:** root activated the bounded core; no network dispatch or client/native write unlock in this slice. Own new `app/apple/NativeJournal` source and standalone tests/runner/README, with project integration a separate coordinated handoff. Use existing Foundation/CryptoKit/core platform facilities, no new dependency.

## Intent, storage and crash rules

First supported family is **career-load only**. Record schema1, canonical configured application scope (scheme/host case and default port/trailing slash normalized, case-sensitive application prefix preserved), verified positive account ID, positive career ID, exact original UUID, canonical intent digest from [the shared contract](load-receipt-contract.md), local journal/attempt revision and phase. Load expected_version is not applicable. Do not accept create/match or arbitrary raw command bodies by pretending they have the same receipt model. Store no password/cookie/CSRF/credential or full save/report/body.

One pending intent per origin/account; a second intent cannot replace it. Persist a complete validated prepared record atomically before returning any future dispatch authorization. A failed/unavailable write means no dispatch. A later dispatched/unknown mark must also be durable before advancing that stage; a failure leaves the journal locked rather than silently proceeding. Schema/scope/digest/corrupt/truncated/unreadable records fail closed, with an explicit recovery error instead of deletion or empty success.

Use an app-private store with atomic replacement and appropriate restricted permissions/protection. Tests must exercise the real temporary durable-store implementation across fresh instances/processes, not only a mock. State exactly which failure/durability guarantees are tested; atomic file replacement is not a claim of physical-power-loss or device protection proof.

On restore, prepared is also unresolved: a process may have died around dispatch before recording it. Never auto-dispatch, auto-retry, generate a new UUID or clear the record during startup/login/logout/free GET. Account/server switching does not expose or discard another account's pending state; returning to the same verified account restores its lock. Local session reset may clear auth credentials but must preserve unresolved domain intent.

## Latest-receipt acknowledgement

The journal core may parse/validate a receipt supplied under a controlled adapter, but it does not issue HTTP or enable loads. Validate every required [receipt field](load-receipt-contract.md), strict numeric/boolean types, family and exact digest/UUID/account/career. Completed load effects are0/unlimited or1/limited; historical balance is not current balance.

Track observation generation and journal revision. Begin every new receipt observation by invalidating the old acknowledgement candidate. Missing/not_observed/error/malformed/stale/cross-account/cross-scope/wrong-key observations leave unresolved state. An explicit acknowledgement must bind the latest matching successful receipt and the same unresolved journal revision; it cannot accept an earlier success after a later failed/negative refresh. Ordinary saved-state GET is not a load receipt.

Persist confirmed resolution before exposing it to the eventual UI, and retain it until continuation is explicitly consumed. On crash after confirmation, resume the noncharging continuation rather than dispatching a new load. Clearing a resolved record is a distinct atomic operation; a failed clear does not permit duplicate dispatch. Known rejected/predispatch cases must be recorded distinctly, but no release of an unknown intent is inferred from absence or a user dismissing an error.

## Required tests and handoff

- Cross-language golden digest vectors, exact UUID case, positive integer/type/scope bounds and unsupported-family rejection.
- Real temporary-store write/read/replacement and a separate process restoration; failures before persist, before future dispatch, after uncertain dispatch, receipt confirmation and resolution consumption.
- One-intent exclusivity; stale journal/observation acknowledgements; failed refresh after positive receipt; negative/absent/invalid receipt; account/server switching and logout preservation.
- Store corruption/truncation/permissions/read/write/clear failure fail closed. No cookie/body/save/secret enters serialized journal or diagnostics.
- Confirmed receipt restored after a new process allows only explicit noncharging continuation; no network operation is dispatched by any core state transition.

Commit exact source/tests/docs and evidence before the next slice, using root metadata fallback when needed. Provide hashes, test counts/methods and open runtime/device limits. The next integration packet, after the actual backend receipt exists and is proved, connects one explicit native load path through this journal and real lookup; all create/match/commerce/unadapted write families remain denied. Keychain, WK trusted frame, custom-scheme crypto, GUI/iOS/device and full first-journey criteria remain separately evidenced.

Core-only scope clarification: known rejected/predispatch observations may be retained as a distinct phase/reason, but this packet does not add a cancellation release without a real dispatcher that proves no request was sent. Only a matching completed receipt and latest-observation acknowledgement resolves unknown intent here. Reject ambiguous URL prefixes/dot segments rather than merging distinct endpoints; test equivalent URL spellings cannot create parallel records while case-sensitive paths remain distinct.
