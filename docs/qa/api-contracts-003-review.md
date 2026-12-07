# API-CONTRACTS-003 — independent contract review

The isolated backend-live candidate extends captured OpenAPI and generated types to eight already-existing operations; no runtime route/controller change is part of this slice. [Exact five-file fingerprints, base revision and semantic checks](evidence/api003-candidate-review.json).

Independent execution passed all 26 actual framework controller cases / 184 assertions and seven TypeScript compiler cases. [Controller output](evidence/api003-independent-feature.log), [compiler output](evidence/api003-independent-types.log). Independently regenerated and formatted output matches the checked-in types exactly. All previously described operations are unchanged; only the existing ErrorCode schema is extended among prior schemas.

The reviewed response shapes preserve numeric career IDs, required nullable order fields, optional nullable job approach IDs, string expired-contract keys, seven required response tactic fields, optional request tactic overrides, and club-name-keyed finance maps. BUG-004 identified and corrected the initial finance-array mismatch before commit. Known core response fields are typed; intentionally extensible state rows retain additional properties.

The bounded contract packet is ready for commit. Generated request types do not encode operation-specific conditional requiredness from OpenAPI allOf; real server validation remains authoritative and is tested. Framework actingAs/controller checks do not establish native cookie/CSRF integration, purchases, full journey, deployment or operation-recovery acceptance.
