# Combined 070A–072 independent smoke QA

Accepted base: `5096a0984bacf1707e259dfbf00f5c21469d19f5`. QA authoring: `6b2d332`. Production was not edited.

The corrected pinned native run is retained at `/private/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend072-build.bLHyG4`. It ran from `2026-12-10 20:40:40–21:04:10 UTC`: protected C compile 0, Swift compile 0, runtime 0, runner 0, `PASS072 cases=2 assertions=92 noPHP/no-live-profile`, and postpins `ALL EXACT`. The input-pin file contains 146 paths and has SHA-256 `e0c1472c0586ac3e95ec475d3d4558bd14098fe61a0b4a2de5c232e8e6d1daec`; controller SHA-256 is `c9d6501845d77509720837c08b993cb7baaef53dd32db4eca8e37383bce52a90`.

This is a bounded smoke gate, not full family acceptance. It executes real rejected transfer/free-agent negotiation state transitions, ordinary renewal/release, one budget allocation, trialist addition, development-plan creation, cap39, final exact economy/living projections, and stale/foreign fences. It does not prove successful transfer/free-agent completion, `reallocateLocalWageBudget`, full-trialist/candidate-negative capability transitions, or the complete ownership/duplicate rejection matrix.

Focused client request-shape files for 070A, 070B, 071 and 072 all passed: 4 files and 8 tests. The additionally affected V2 fixture suite failed 7 of 17 tests (10 passed), so the combined command result was 4 files passed / 1 failed and 18 tests passed / 7 failed. The V2 test now requires cap39 but reads the older `backend-managed064-public.json`; its decoded native snapshots remain pre-070 capability shape and are rejected as malformed, cascading into `readUnavailable`. This is a stale accepted fixture/evidence integration blocker, not a request-shape failure. No fixture or production correction was attempted.

The first QA-only compile attempt is retained at `.../gaffer-backend-frontend072-build.2qactx`; it stopped before runtime on an optional-unwrapping error that was corrected in the authored suite before the passing pinned run.

No PHP comparison, broad frontend064 rerun, live profile, Keychain, migration, WK/device, wallet500, network or user-data action was performed.
