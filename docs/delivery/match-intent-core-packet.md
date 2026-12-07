# MATCH-INTENT-CORE-010 — accepted match identity, source-only bounded packet

**Owner:** backend developer in the assigned isolated backend-live branch; independent QA reviews the representation and later bounded checks. Root activates after the frozen fixture checkpoint is preserved. During simulator/cache contention, edit/read source only; no test/build/benchmark until the coordinator grants the serial slot.

**Deliverable:** one pure accepted-intent canonicalizer, shared golden data and focused unit/codec-compatibility test source. This removes an identified future match-attribution ambiguity while native load wire work proceeds independently. It adds no route, request field, match writer, snapshot/head ordering, app permission or dependency. Existing engines, stored reports and immutable source references remain unchanged.

## Canonical command identity

Pure helper input is server-known authenticated account ID, owned career ID and a parsed match input. It is not authorization; future callers still require the existing Gate, FormRequest, roster and fixture checks. First implementation lives in the existing football match domain or career application area, following neighboring conventions. Do not create new base folders or a generic command framework.

For the future operation_id-bearing path only, integers must be actual non-boolean integers within JavaScript-safe bounds. Account/career/expected_version are positive; fixture_index is at least-4; player keys are nonnegative. XI is an ordered11-item list, bench an ordered list of at most5. Preserve supported formation spelling and valid playback mode. Existing unkeyed callers and their numeric-string compatibility are not changed by this helper.

UUID uses the actual current8-4-4-4-12 hexadecimal shape, preserving exact case/bytes, without inventing version/variant restrictions. Known team/personal tactic values follow the current request enums. Team omissions normalize with actual TeamTactics defaults; unknown nested keys, null wire tactic values and invalid enums reject for this strict helper. Optional compatible mentality may be validated, but is excluded from identity: the current controller ignores it and derives engine mentality from tactics.

The canonical value is this **positional JSON array**, never a map with implementation-dependent key ordering:

```text
[
  "career-match", 1, accountID, careerID, exactOperationUUID,
  expectedVersion, fixtureIndex, playbackMode, exactSupportedFormation,
  orderedStartingEleven, orderedBench,
  sevenNormalizedTeamValues,
  numericallySortedIndividualRows,
  originalOrderedSubstitutionPlanRows
]
```

Seven-field order is exactly positioning, possession, passing, aggression, defence, offside, marking. Defaults are stay-back, keep-ball, short-passes, avoid-injury, half-pitch, play-safe, zonal.

Each individual row is `[playerKey, sevenKnownOverrideValuesOrNull]`. Sort player keys numerically, not lexicographically; accept only canonical nonnegative integer keys (`0` or decimal without leading zeros), with no duplicate after key conversion. Empty map/list means no rows. A present empty player override remains a row of seven nulls; explicit instruction equal to the team default remains explicit rather than collapsing into inheritance. Wire null is not accepted: null is only the canonical absent-field sentinel. Player applicability/eligibility remains with the existing domain validator.

Each substitution plan row is `[outgoingKey,incomingKey,earliestMinute,newFormationOrNull,newSlotOrNull]`; retain original plan order and current max3/minute1–120/slot0–10 bounds. Absent optional fields become null only in canonical bytes, not in the effective selection passed to existing code. Preserve XI/bench order. Do not independently default-fill personal overrides or sort plans.

Digest preimage is ASCII `career-match:v1\n` followed by compact JSON of that array, followed by one final newline. All permitted tokens are ASCII, numeric values are integers and nested containers are arrays. Use ordinary JSON encoding without spaces, escaped slash changes or floating-point rendering. SHA256 is lowercase hex. [Shared vectors](match-intent-vectors.json) include exact arrays/preimages/digests and input-equivalence/change expectations. A malformed raw request is not made valid by canonicalization.

Return normalized effective selection alongside canonical bytes/digest so a future writer cannot hash one set of defaults and simulate another. Effective selection uses the same actual team defaults, retains only allowed personal overrides and omits absent optional plan properties. This packet does not execute it or replace existing roster/fixture validation.

## Exact bounded implementation scope

- A small pure helper in an existing appropriate namespace; no Laravel/HTTP/database/global clock in the canonical computation.
- Shared fixture data, byte-identical to the agreed vector file (or a copy with recorded hash), and focused unit tests for every golden relation plus strict bool/fraction/string/overflow, key/order/default/null/enum boundaries.
- A separate small compatibility test showing current SnapshotCodec encode/decode preserves an optional top-level envelope member and existing state migration sees only state; no production codec/migrator/schema alteration or save bump. If inspection disproves compatibility, record it rather than changing the writer unreviewed.
- A concise contract/handoff note with exact files, source/provenance, interpretation and open future writer/receipt gates. Follow applicable backend instructions and commit the source slice only after its scheduled relevant checks; root metadata fallback applies.

The vectors are synthetic request-shape examples, not playable XI/bench eligibility or match outcome fixtures. Test code should validate invariants, not mirror its own generated expected output.

## Future attribution design — not implemented in this slice

Optional operation_id can preserve the old unkeyed path. A proposed indexed key `match-intent-v1-<exact UUID>` stays below100chars and retains admin match-% counting. The existing checksum-protected snapshot envelope can carry per-operation metadata atomically with one match/head generation, avoiding a second receipt snapshot or a new table if compatibility is confirmed. Later ordinary commits must not inherit another operation's receipt.

Before any future writer change, agree the exact owned receipt GET, accepted payload digest, expected/result generation, committed timestamp and compact report identity. Read the immutable matched envelope directly, not head-repairing SnapshotService.load. Check row kind, exact raw key/case, family/account/career/digest/generation and checksum; manual/legacy namespace collisions cannot become completed receipts.

Use the existing head transaction/lock order and inspect nonce identity under lock before simulation/conflict handling. Do not globally reverse SnapshotService's version-before-key behavior. Legacy/manual key collisions, a changed accepted payload under one nonce, case-fold SQL collisions and competing nonces must fail closed without a false completed receipt or second result.

A duplicate opted-in POST must not fabricate the original full frames, which compact history does not retain. Proposed narrow behavior is409 match_rejected plus an exact completed receipt lookup, never simulation reroll or automatic resend. Missing/deleted/legacy/corrupt receipt remains unresolved. Desired match state and report-local action IDs alone do not attribute a concurrent writer. Final response-loss replay presentation, terminal negative fencing and native journal support require later explicit packets; none is enabled here.
