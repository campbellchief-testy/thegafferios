# European015 ordering correction: source-only approved

The original seven NEW paths remain exact; add a small explicit European-only order value inside the same Runtime/Support files. The original d7ebc14f scope and9e1e4753 verdict remain provenance; this addendum supersedes their mutator signatures/order ambiguity, not their source rule/capture/protection gates. No selected JSON/world/schema or persistence implementation changes, no runtime or actor edits by Architect.

## Actual persistence evidence

Immutable PHP3bb SnapshotCodec.encode19–66 calls writeCanonical before compression/checksum, just as canonicalBytes97–105 does. writeCanonical108–137 sorts associative keys with strcmp119, recursively; list order is retained. decode71–94 validates compressed bytes/checksum then json_decodes the actual encoded JSON, retaining its key insertion order. Thus a normal saved/reloaded european_competitions map traverses Cup Winners' Cup, European Cup, UEFA Cup. It is not merely a hash-only convention.

SnapshotService.commit65 uses encode; validatedState112–133 decodes then invokes migrators; load90 onward is the actual application load boundary. PlayMatchService's normal unkeyed branch81–83 loads via SnapshotService (keyed paths have their separately validated snapshot decodes). None of this authorizes inserting a new canonical-load boundary between arbitrary pure domain calls. Raw WorldB/factory source initializes European Cup, Cup Winners' Cup, UEFA Cup; initialize28–51 builds that fixed order, and direct initialize→advance96–142 without persistence retains it. Their fixture append/index order can differ although canonical prehashes match.

Native LocalJSONValue.object stores Swift Dictionary; its parser inserts keys but offers no ordered-map contract, and its canonical encoder sorts them. Swift dictionary iteration cannot stand in for PHP insertion order. Re-sorting raw PHP inputs solely to make an oracle fit Swift would conceal the defect.

## Minimal explicit value contract

Declare public `LocalEuropeanCompetitionState` with readonly `world: LocalWorldState` and `competitionOrder: [String]`. It is an ordinary pure domain value, not an account authority token. Explicit constructor validates unique order with EXACT existing european_competitions keyset; missing/null/empty map or PHP empty array requires empty order. Reject missing/extra/duplicate order rather than infer. No persisted world field, generic ordered-JSON framework or selected parser change.

Change only initialize, advanceCompletedStages and prepareNextSeason to accept and return that state value, as frozen in companion JSON. Other four APIs retain their world/fixture/tie inputs. Existing-state initialize repairs and advance iterate supplied order and preserve it. Fresh initialize writes the source fixed order EC/CWC/UEFA; advance's internal initialize must carry that new order through its remaining same-call loop. prepareNextSeason preserves order while changing entrants only. Private support carries world and order together; never traverse Dictionary.keys to determine semantic operation order.

For a genuine canonical-persisted input boundary, the caller/test adapter may explicitly supply canonical UTF8 order (strcmp equivalent for these source names), proved against actual source encode→decode. For raw factory or in-memory chaining, supply/carry actual source order. Do not add a default that silently changes boundary, auto-roundtrip between pure calls, or derive raw insertion order from already decoded LocalJSONValue. Unknown/source-valid existing competition names retain their explicit position; strict competition predicate still follows source. Canonical output hashes do not include order metadata and must never be presented as proof that order agrees.

## Required oracle distinction

Capture each original complete PHP world AND actual array_keys(european_competitions) before serialization; sidecar order belongs to the oracle/API input, not game schema. Retain raw serialized-input identity and canonical prehash separately. Include both custom0/nonzero actual contexts. Capture genuine SnapshotCodec.encode→decode outputs/returned keys with exact tool/codec/package pins; canonicalBytes followed by a convenient substitute is not the persisted-load proof.

Use identical declared completed-stage patches for raw direct API chaining and actual codec-reopened chaining, compare complete worlds and exact append/index order to their OWN actual source results. Raw initialize→advance without codec boundary must retain EC/CWC/UEFA; persisted reopen must use CWC/EC/UEFA. Include fresh advance with absent Europe (internal initialize), existing empty state no-opening, repeated initialize, order-preserving prepareNextSeason and duplicate/missing/extra-order negative adapters. Never sort expected fixture arrays or alter producer outputs. Shared context+declared patches still needs reconstruction/order/prehash verification. Full-world cap/fresh independent source replay/Swift parity and protected-source checks remain unchanged; runtime requires separate grant.

This resolves the concrete ambiguity and allows bounded source-only implementation in the existing seven paths after DM acknowledgment. It is not competition activation, save migration or parity acceptance.
