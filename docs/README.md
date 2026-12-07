# The Gaffer Apple game specification

**Baseline:** 7 December 2026. **Target:** complete iPhone, iPad and Mac player experience with close parity to the current web game. **Status:** specification and development plan; no Apple implementation has been built or validated by this update.

Start with the [full game specification](The_Gaffer_iOS_Game_Spec.md), then the [visual and match presentation specification](The_Gaffer_iOS_Visual_and_Highlight_Spec.md) and [delivery and acceptance plan](The_Gaffer_iOS_Delivery_Plan.md). The existing [migration assessment](../native-macos-ios-packaging-migration-plan.md) now links this pack and records which older assumptions it supersedes.

## Development team

The [agentic development team and working agreement](The_Gaffer_Agentic_Development_Team.md) defines the delivery manager, iOS developer, backend developer and independent QA roles, shared records, isolated working, handoffs, acceptance gates and milestone reporting. The [supplied original plan](reference/Agentic_Development_Team_Original.txt) is preserved verbatim. The delivery manager has been started on the first assignment, with an independent QA planning review. Developer implementation has not been started.

## Delivery backlog and coordinated assignments

Start with the [delivery manager's planning pack](delivery/README.md): [milestones](delivery/milestones.md), [requirements and source coverage](delivery/requirements.md), [testable delivery backlog](delivery/backlog.md), [coordinated role assignments](delivery/assignments.md), [first journey and QA plan](delivery/first-journey-and-qa.md), [decisions and risks](delivery/decisions-and-risks.md) and [status/evidence registers](delivery/registers.md). The [independent QA planning review](delivery/qa-planning-review.md) records review of the backlog, not verification of an app build.

The first assignment is now in delivery planning rather than merely documented for future dispatch. App implementation, runtime verification and release gates remain separate and open.

## Complete imported documents

- [Overall web product and technical specification](reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md), copied in full.
- [Current game manual](reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md), copied in full from the captured revision.
- [Original web implementation plan](reference/web-2026-12-07/web/docs/The_Gaffer_Web_Implementation_Plan_v1.0.md).
- [Full match engine specification](reference/web-2026-12-07/docs/match/MATCH_ENGINE_FULL_SPEC.md) and [European competition specification](reference/web-2026-12-07/docs/euro/EUROPEAN_COMPETITIONS_SPEC.md).
- [Source snapshot and provenance](reference/web-2026-12-07/README.md), including actual styles, renderer, gameplay services, imported world, API contract and selected regression tests.

The original documents remain unedited so they can be compared exactly. The new game specification reconciles historical proposals with current behavior. Its requirements plus the complete imported manual and visual specification form the Apple product baseline; reading the old web spec alone is insufficient.

## Source boundary

Source: `/Users/lukecampbell/GitHub/thegafferweb`, branch `feature/retro-match-engine`, captured HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`, with a clean recorded working tree. The baseline label was reconciled with the existing manifest during backlog QA; all 199 reference files retain their original captured bytes. Production deployment and remote branch freshness are not asserted. Source hashes and recorded status are in [manifest.json](reference/web-2026-12-07/manifest.json).

Destination: `/Users/lukecampbell/GitHub/thegafferios`. The web repository is a read-only source for this task. No commit, push, package conversion, store submission or deployment is part of this specification update.
