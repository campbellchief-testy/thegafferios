# NATIVE-LOAD-WIRE-010 — real native load and interrupted-response proof

**Purpose:** prove the committed private native load port, durable journal and flow against actual controlled Laravel/API008. This is a CLI/Foundation integration proof, not app UI, a generic command proxy or game-write enablement.

**Prerequisites:** PORT009 corrected strict response handling independently reviewed and committed; API008 capability/proof pinned; fixture/relay packet below committed. Coordinator executes heavy compilation/native HTTP serially on the8GB Mac. Simulator retries remain separate, one controlled device at a time.

## API-NATIVE-LOAD-FIXTURE-009 — backend test-only prerequisite

**Owner:** backend developer in the named isolated backend-live worktree. Preserve its existing runtime capability and all43/72/85/recovery/99 modes and historical evidence. Add an explicit opt-in native-load serving mode; do not change the existing `--serve` empty-library fixture behavior.

Create resettable synthetic active accounts with actual owned careers and known credits through existing fixture/services. Each scenario has independent account/career/key/journal state. A synthetic service-created career is a fixture prerequisite, not proof of native create or a new public endpoint. Existing CSRF/session middleware, private SQLite/storage, random per-run credentials in process environment and loopback-only binding remain mandatory. No production environment/save/network use.

The current one-request fault relay is insufficient for a native session. Add a bounded **fixed-upstream allowlisted passthrough relay** so the native client can bootstrap, sign in, confirm identity and read through the same configured application origin before its targeted load fault.

Allowed routes/methods are only the scenario's actual bootstrap GET, auth login/logout POST and identity GET, owned library/current credits GET, exact owned saved-career GET, exact load POST and exact receipt GET. Scope them to the fixture's expected careers/UUIDs. Deny arbitrary hosts/URLs, absolute-form requests, query/path traversal/encoding ambiguity, unsupported methods, bodies/headers beyond bounds and redirects. Reject unsupported chunked/hop-by-hop behavior rather than extending into a general proxy. Forward necessary cookies/CSRF only in private request memory; never log values, credentials, bodies or raw saved state.

Arm faults only through the in-process coordinator's private state, not public HTTP control routes. Target exactly one expected career/UUID POST:

- **Before forward:** read/validate the request, close its socket without forwarding or sending status/headers/body. Backend state remains unchanged; later receipt is not_observed.
- **After commit:** forward exactly once, receive the actual committed upstream response completely, withhold all response bytes and close the native caller socket. Later receipt identifies the exact original load.

Ordinary authentication and reads pass through the same relay, not a second direct origin. Record sanitized logical native calls, actual relay caller attempts, upstream forwards, statuses/withheld lengths and independent backend effect counts. Observe Foundation's actual behavior: one logical request is not proof that URLSession made only one wire attempt. Any unexpected resend is an explicit gap/defect, not a silently ignored attempt.

Provide exact application/API base and cookie name, fixture account/career identity, scenario/key, clean reset/serve/stop command and evidence destination to iOS/root. Preserve a fixed upstream and safe per-run cleanup. Commit test infrastructure/runbook before its native consumer; no runtime route/service/business change in this packet.

## Native proof cases

**Owner:** iOS developer's standalone probe, coordinator execution, independent QA source/evidence review. Use the real private native session/load adapter and a real temporary durable journal. A mock session-secret store is acceptable only with that limitation stated; it does not prove Keychain.

1. **Ordinary paid load:** fresh actual sign-in/identity; one intentional native load; exact completed receipt; deliberate latest acknowledgement; free continuation and fresh current-wallet read. Assert one debit, no career-head/snapshot advance from loading, matching saved career, no new load during continuation.
2. **After-commit response loss:** one logical native load meets the armed relay; journal remains unknown. Exact public receipt, not balance/DB controls, resolves the specific key. Explicit acknowledgement/free continuation produces one debit total; no automatic retry/new key/version or synthetic POST success.
3. **Before-forward response loss:** no upstream load; native journal remains unresolved; exact public not_observed receipt cannot be acknowledged and cannot enable free continuation or another paid attempt. Failed/malformed/changed-account receipt reads also do not revive an older positive candidate.
4. **Process interruption/resume:** use an explicit journal directory and original UUID across separate native processes at unknown and confirmed/consumed boundaries. A fresh process may deliberately reauthenticate the same synthetic account instead of claiming credential persistence. Unknown resumes by receipt observation; confirmed/consumed resumes through free GET without another paid POST. Auth/session persistence is separate from journal process durability.

Private database controls verify wallet/ledger/head/operation effects only after public recovery decisions; they are never a client recovery API. Include current wallet versus historical receipt balance checks and account/scope/epoch identity. Count actual calls across restart and preserve the same key; do not reset the database mid-scenario to make effects look idempotent.

## Handoff and gates

Freeze exact source hashes, server capability/fixture commits and commands before coordinator execution. Commit only sanitized counters/statuses/digests/results; no credentials, cookie/session/CSRF values or raw saves. QA independently reviews the corrected source, result provenance and public receipt/journal rules; clearly attribute actual HTTP/native execution to its actor. Repeat only the changed/failed checks, not every unchanged historic suite.

No native UI button, PlayerGame write policy, generic bridge method or other operation family changes here. After actual proof and QA commit, the next app-facing slice adapts the real saved-career Load and noncharging resume hooks, preserves fresh wallet display and bypasses legacy hash/UUID/POST charging during resume. Mac/iOS UI, actual Keychain, trusted-frame enforcement, secure randomness, device performance and the full watched-match/accounts/decision journey remain open until executed.
