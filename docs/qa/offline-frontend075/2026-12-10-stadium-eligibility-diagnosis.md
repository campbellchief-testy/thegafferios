# Stadium admission diagnosis

Read-only source diagnosis after `E1NmVC`:

`requestStadium` is enabled only for an ordinary non-legacy record whose continuation is exactly `office`, whose manager status is `employed`, whose stadium capacity is a positive platform `Int` no greater than `Int.max - 20,000`, whose stadium project is absent/null, and whose world-economy cash is at least 85,000 minor units. The request must then carry a target strictly above current capacity and no more than current +20,000. The living domain recomputes exact cost as `(target-current) * 85,000`, requires that cost not exceed current world cash, debits it once and installs one project; an existing project rejects a duplicate.

The harness derived capacity from a public snapshot but never asserted `capabilities.requestStadium == true`, the persisted continuation/status, absence of a project, or current cash before declaring the call expected-success. The final rejection therefore remains a fixture precondition failure, not evidence of a production/frontend defect. Minimum `+1` proves only the cheapest request; it cannot establish the other admission predicates.

The smallest credible follow-up would first establish and assert an eligible disposable data-only world (office, employed, no project, sufficient cash) before calling the real Controller, or select a generated career only after its fresh native snapshot advertises `requestStadium`. If a fresh snapshot advertises the capability true and the same-revision `+1` request still rejects, that would be a production inconsistency. Historical adapted fixtures are insufficient to make that claim.
