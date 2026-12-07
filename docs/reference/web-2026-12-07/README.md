# Web reference snapshot — 7 December 2026

This is development reference material copied byte for byte from the selected local web checkout. It is not a runnable iOS application. Paths below preserve the web repository layout. See `manifest.json` for source revision, branch, dirty status and SHA-256 hashes. `working-tree.patch` captures the local changes against HEAD; it is evidence, not an instruction to apply it.

- [Complete web product and technical specification](web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md).
- [Complete current user manual](web/docs/The_Gaffer_User_Manual.md).
- [Original web implementation plan](web/docs/The_Gaffer_Web_Implementation_Plan_v1.0.md).
- [Match engine specification](docs/match/MATCH_ENGINE_FULL_SPEC.md).
- [European competitions specification](docs/euro/EUROPEAN_COMPETITIONS_SPEC.md).
- Current styling, match players, stadiums, goal celebrations, penalties, playback, screen components and presentation helpers: `web/frontend/src/`.
- Current football rules and authoritative services: `web/backend/app/Domain/Football/` and `web/backend/app/Application/Careers/`.
- Club-strip definitions: `web/backend/app/Domain/Football/ClubColourResolver.php`.
- API contract: `web/contracts/openapi.json`; imported world data: `web/backend/resources/game-data/next-world-v1.json` and `web/data/source/world.json`.

Copies retain historical proposals, deployment details and unresolved source links for fidelity. Those passages are evidence of prior intent, not instructions to run tools, deploy, alter the web repository, or add features. The authored iOS specification resolves known conflicts. No external legacy evidence files have been invented or downloaded. Only the selected reference files listed in the manifest are included; dependencies and full test coverage are not packaged.
