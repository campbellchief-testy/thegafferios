# Current assignments — local Swift game

[DEC-014](../contracts/local-swift-game-engine.md) supersedes remote gameplay authority. The [local first playable](local-first-playable-assignment.md) is the active vertical goal. Historical assignments are preserved byte-for-byte in [the v1 archive](history/hybrid-v1/README.md).

| Role | Current concrete responsibility | Acceptance boundary |
|---|---|---|
| Architect | Check significant native design, offline/Apple-only trust boundary, local database/persistence, lifecycle, performance and UX; record concise decisions | Design authority, not independent runtime acceptance or product release authority |
| Delivery manager | Rebaseline architecture/backlog, own exact scopes/isolated checkouts, integrate independently reviewed local slices | No repeated blanket permission; no push/deploy/release |
| iOS / Swift developer | First exact RNG, lossless data/catalogue and local state foundation; then actual PHP-equivalent WorldFactory, match/AI/spatial engine, weekly rules and local transactions | No SessionBroker/gameplay HTTP; actual local simulation, not canned replay |
| Backend / domain developer | Read-only PHP service inventory, deterministic parity captures and rule/algorithm translation support | PHP is test oracle only; do not expand production gameplay API/receipts |
| Independent QA | Local-code parity, zero-gameplay-network offline tests, interrupted local saves/loads/ledger and actual Retro/device verification | Old hybrid tests are historical; no native engine credit without real Swift execution |

All five roles refer significant designs and material changes to the [Architect](../contracts/native-architecture-governance.md). No custom production account/game/save API is permitted; all production game data/database remains on-device. Available concurrent slots are shared sequentially.

Freeze each packet's exact files/inputs/source hashes before implementation. Commit complete source/tests/resources/docs and bounded fixes after relevant independent QA. Preserve immutable references and existing saves/journals/fixtures. Parallel source prep may proceed; serialize heavy tests and actual watched playback. Initial Apple identity and explicit purchases stay separate from offline game execution. Reinstall/cross-device balance recovery and full-game systems remain open until their defined tests pass.
