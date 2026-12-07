# Proposed API-CONTRACTS-003 — close the eight observed OpenAPI omissions

**Readiness:** exact scope prepared; requires the coordinator's assigned isolated live-web worktree before edits. This document makes no live-web change. It reuses current routes and does not add native authentication, change the engine or deploy anything.

## Target repository and files

`/Users/lukecampbell/GitHub/thegafferweb`, in a new isolated worktree at the agreed inspected baseline, preserving concurrent work:

- `web/contracts/openapi.json`: add the eight existing player operations listed below, with actual validation bounds/enums/required fields and current error envelopes.
- `web/frontend/src/api/generated.ts`: regenerate using existing `web/tools/generate_openapi_types.py`; do not hand-edit generated types.
- `web/backend/tests/Feature/Api/V1/ApiContractTest.php`: add focused route-to-contract coverage for the selected real operations, so an actual route missing from the contract fails visibly. Reuse the existing HTTP feature tests for business behavior rather than inventing redundant implementation tests.
- Other files only if a demonstrated generator limitation requires a separately reviewed small change. No dependency additions or database migrations are expected.

| Existing operation | Request/schema source | Expected success/error contract |
|---|---|---|
| GET `/api/v1/career-setup` | `CareerSetupController` | `data.countries,leagues`, active approved session |
| POST `/api/v1/careers/{career}/loads` | `LoadCareerRequest` | UUID idempotency key; `data.loaded,balance,unlimited`; 402 credit exhaustion; ownership/auth/validation |
| POST `/api/v1/careers/{career}/matches/live-management` | `LiveMatchManagementRequest` | UUID operation + expected version/fixture/minute/formation/lineup/tactics/substitution fields; current replay-only management response; 409 rejection |
| GET `/api/v1/careers/{career}/economy` | `EconomyController::show` | Current economy projection; ownership/auth |
| POST `/api/v1/careers/{career}/economy/commands` | `EconomyCommandRequest` | Exact operation enum and conditional money/player/contract fields; UUID/version; current economy projection and 409 rejection |
| GET `/api/v1/careers/{career}/living-career` | `LivingCareerController::show` | Current living-career projection; ownership/auth |
| POST `/api/v1/careers/{career}/living-career/commands` | `LivingCareerCommandRequest` | Exact operation enum and conditional development/trial/stadium/job/preseason fields; UUID/version; current projection and 409 rejection |
| GET `/api/v1/commerce/orders/{order}` | `OrderController::show` | Owned `data.order` representation; nonowner/missing resource 404 |

Where a response contains a versioned expanding read model, preserve its known envelope/core fields and explicitly allow additional fields rather than pretending an empty object is a complete schema. The generator currently supports objects, arrays, references and primitive/enumerated values; do not promise unsupported union/null semantics without a bounded generator change and meaningful tests. Correct actual current routes first; hypothetical future bearer endpoints stay out.

## Required checks and handoff

1. Check current package/framework versions and applicable live-backend instructions in the assigned worktree. Confirm the actual route list with the existing Laravel tools in a non-production test environment.
2. Existing code generation is deterministic: `python3 web/tools/generate_openapi_types.py`, then the frontend's existing formatter/build and `contracts:check` behavior. Record any source drift relative to the frozen iOS snapshot instead of silently refreshing it.
3. Run the focused API contract feature test and relevant existing `CareerSetupControllerTest`, `CareerLoadControllerTest`, `MatchControllerTest`, `EconomyControllerTest`, `LivingCareerControllerTest` and commerce ownership coverage when touched. Test databases must be isolated; never load a production `.env` or connect a production save.
4. Confirm the generated client exposes all eight operations and still compiles. Auth/CSRF, server-authoritative results, load-credit effects and public error codes must remain unchanged.
5. Handoff the actual diff, source revision, changed operation IDs/schemas, test/build results and any unresolved typing gaps. Commit the slice with a descriptive subject/body before starting the next scoped change.
