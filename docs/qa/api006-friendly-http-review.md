# API006 — real friendly/report HTTP review

**Bounded PASS:** coordinator completed85 actual local HTTP checks:43 session,29 career and13 friendly checks. Independent QA read the source/oracles and all sanitized results, verified25 runtime/harness source hashes, and checked the saved-head/ledger/report invariants. [Coordinator output](evidence/api006-coordinator-http.json), [independent review](evidence/api006-independent-review.json). No independent HTTP execution is claimed.

The real existing match endpoint resolves fixture-4 in full mode from the owned version3 career, producing a2–0 spatial_v1 report,33 unique timeline actions,489 packed frames and23 identity records. The harness crosschecks actual public fixtures/squad against engine-extracted11 starters/five bench players, public goal counts, kit/stadium fields and packed identity references. That extraction is fixture-only setup, not a public selection endpoint or native lineup UI.

The career/head advances exactly3→4 with one snapshot; load credits/ledger remain unchanged. Free read retrieves the persisted compact report with matching score, clubs, date, competition, engine/seed, kit/stadium/statistics and ordered action identities. Public full report and persisted compact report intentionally have different representations/hashes; compact reports omit packed frames and transient positions. Duplicate free reads preserve exact saved state.

Missing CSRF rejects before resolution. Repeating the completed fixture returns its exact409 already-completed reason; the next legal friendly at stale expected_version3 returns its exact version409 and leaves head/report/state unchanged. Cross-owner match resolution returns opaque404; neither account's ledger/state changes. A final free read equals the saved match state exactly.

These checks prove one real controlled backend friendly/report transaction, not native rendering, live substitutions, lost-response/process-death reconciliation, full-time/accounts/decision/Office journey or season completion. Native career commands remain gated. Existing pre-fix and earlier session/career evidence is preserved at its original pinned revisions.
