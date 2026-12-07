# IOS-FULL-GAME-003 — port the existing player client, not a second game UI

**Activate after:** IOS-TRANSPORT-002 is independently checked/committed and merged to the role worktree. SESSION-CONTRACT-004 defines the intended native transport boundary; full native authentication remains its own execution gate. This packet can begin source reuse/build work while the broker/backend handshake are proved.

**Owner/repository:** iOS developer in isolated thegafferios worktree. Own `app/client` and app documentation; coordinate any native project changes separately with root. Do not edit captured source or live web. Commit the bounded slice and required tests/docs, with immediate root metadata fallback if necessary.

## Outcome

Bring across the full current `PlayerGame.tsx` player-client dependency graph and actual styles/helpers/manual into the Apple client, preserving the green web layout, game flow and existing match renderer. Do not recreate Office, squad, transfer, finance, youth or career screens as gallery examples. The existing foundation gallery/replay stays a separately labelled development view.

## Scope and acceptance

1. Identify the complete runtime import graph from captured `PlayerGame.tsx` (including remaining helpers/manual/generated types), copy original modules with per-file source hashes, and distinguish unchanged source from deliberately adapted integration points. Avoid importing the web administrator app or creating a second authoritative domain engine. Preserve original current source behavior and record any necessary differences.
2. Mount actual PlayerGame through a small explicit platform/request boundary. The existing module-local request/CSRF/browser assumptions must delegate to injected configured HTTP behavior rather than global fetch monkey-patching. The native mode cannot read cookies from document or claim a fictional bearer endpoint. A disconnected/unconfigured bridge fails closed with a labelled connection state; it never fabricates a successful career, balance or login.
3. Keep unknown-write protection across actual copied command callers. Existing real report, pending-command/uncertain-state and free-refresh logic must not be bypassed by the new wrapper. Route the six versioned command families through the agreed transport contract as safely possible, preserving endpoint-specific decoders/identities; do not turn every arbitrary GET into automatic recovery acknowledgment. If not all command families are wired in this bounded slice, explicitly disable unadapted mutations and name them for the next packet.
4. Gate Apple commerce integration: copied web Stripe checkout/return handlers may remain documented reference behavior but must not execute in native mode. Display a truthful native-commerce-not-yet-available state until TASK-053–055; no silent checkout redirect or fake entitlement. Do not remove reusable in-game chairman/finance data.
5. Produce a real-player-client build and focused tests for platform injection, unconfigured failure, absence of unintended requests, numeric IDs, safe fresh/unknown recovery routing and native-commerce denial. Reuse relevant existing source tests instead of writing tests for every copied line. Import/provenance/build success is not full screen/device/first-journey acceptance.
6. Demonstrate actual save-room/account/screen routing against deterministic request fixtures or the controlled backend connection when available. If fixtures are used, label them as API fixture tests, not server transaction proof. Do not populate an illustrative gallery and call it a delivered Office/career.

## Handoff

Give exact commit, copied/adapted file list/source hashes, tests/build output, request paths enabled versus safely gated, actual app entrypoint/how to run, observed screen evidence and remaining session/transaction/native limits. QA independently reviews complete import/build and critical boundary behavior. Next packet then proves the real approved-account → owned save/create → Office/selection workflow using actual controlled Laravel state, followed by the existing watched match/accounts/Club Decisions vertical journey.
