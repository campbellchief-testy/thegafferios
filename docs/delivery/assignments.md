# Current assignments — local Swift game

[DEC-014](../contracts/local-swift-game-engine.md) supersedes remote gameplay authority. The [full lower-level engine, typed local API and SQLite programme](../contracts/local-engine-programme/full-local-api-and-sqlite-programme.md) is the current assignment, preceding final frontend contracts/work. The existing local-first-playable harness is preserved; in-flight012 QA and owned pure013/014 work may finish safely. Historical assignments are preserved byte-for-byte in [the v1 archive](history/hybrid-v1/README.md).

| Role | Current concrete responsibility | Acceptance boundary |
|---|---|---|
| Architect | Check significant native design, offline/Apple-only trust boundary, local database/persistence, lifecycle, performance and UX; record concise decisions | Design authority, not independent runtime acceptance or product release authority |
| Delivery manager | Rebaseline architecture/backlog, own exact scopes/isolated checkouts, integrate independently reviewed local slices | No repeated blanket permission; no push/deploy/release |
| iOS / Swift developer | Complete the remaining authoritative Swift domain/local API families and native SQLite primitives, semantic persistence and copied migration gates; preserve the current harness | No SessionBroker/gameplay HTTP; actual local simulation, not canned replay |
| Backend / domain developer | Maintain the full source-family and command inventory, supply actual deterministic parity captures and complete bounded rule/API translations | PHP is test oracle only; do not expand production gameplay API/receipts |
| Independent QA | Independently verify full-family parity, SQLite/file semantic traces, copied migration, durability/protection and local API workflows before final frontend/device acceptance | Old hybrid tests are historical; no native engine credit without real Swift execution |

All five roles refer significant designs and material changes to the [Architect](../contracts/native-architecture-governance.md). No custom production account/game/save API is permitted; all production game data/database remains on-device. Available concurrent slots are shared sequentially.

Freeze each packet's exact files/inputs/source hashes before implementation. Commit complete source/tests/resources/docs and bounded fixes after relevant independent QA. Preserve immutable references and existing saves/journals/fixtures. Parallel source prep may proceed; serialize heavy tests and actual watched playback. Initial Apple identity and explicit purchases stay separate from offline game execution. Reinstall/cross-device balance recovery and full-game systems remain open until their defined tests pass.

## Current engine and persistence ownership

SQLite S1/S2 and European015 completed their bounded unselected source and independent-QA commits. PlayerDevelopmentPlans018 has completed its seven-path source and independent PHP/Swift QA gates. The backend/domain developer now owns CPUCompetition020 in `gaffer-localcpu020`, with seven new paths and 538 protected existing inputs. The Architect reviews its actual source and prepares SQLite S3 read-only copied-importer design; S3 implementation and live adoption are not authorized. Independent QA follows actual source-generated capture and Swift parity under serialized runtime windows. No frontend/native-screen assignment is active. See [current core status](local-backend-api-status.md). The delivery manager freezes scopes, integrates each completed source/QA slice and activates the next reviewed owner without a routine approval bottleneck. The current app, file store, wallet and profiles remain unchanged.
