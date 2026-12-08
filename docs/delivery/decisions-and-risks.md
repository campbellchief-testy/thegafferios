# Decisions, assumptions and risks

**DEC-014 is current user authority:** all game logic runs locally in Swift. The [architecture contract](../contracts/local-swift-game-engine.md) supersedes the prior Laravel-authoritative option, remote gameplay receipts and remote credit-debit policy. The original register is preserved in the history manifest.


**Revision:** 1.0, 7 December 2026. This register separates settled baseline from future evidence-dependent choices. None of the open choices prevents production of this backlog. No question is being treated as a reason to abandon independent planning work.

## Recorded decisions

| ID | Decision | Current disposition |
|---|---|---|
| DEC-001 | Complete iPhone/iPad/Mac game, actual current rules and green Retro feel | Game/target scope retained; former Laravel authority superseded by DEC-014 |
| DEC-010 | Captured reference `3b755533297da1ef0e521a8fcea5e05cf6e9a49c` and all 199 immutable hashes | Preserve original snapshot; current PHP parity oracle is separately pinned `3bb0dc5` |
| DEC-011 | Real weekly and explicit contract/academy choices belong in the first complete journey | Retained, now implemented locally in Swift; no placeholder or queue bypass |
| DEC-013 | Initial native Apple-only identity, automatic eligible account activation and 500 starting credits once | Identity/product policy retained; local wallet/runtime and recovery terms now governed by DEC-014 |
| DEC-015 | Architect added as design authority; all production game mechanics and database/persistent data on-device; external calls only Apple identity/App Store services, no custom account API | Current user direction; five-role design/conformance workflow, prior progress preserved, runtime acceptance remains independent |
| DEC-014 | Explicit user clarification: translate underlying PHP game logic to Swift; all gameplay, AI, finances, progression, saves/loads and credits run on-device without gameplay APIs | Selected architecture; PHP is oracle only, old hybrid proofs historical, optional cloud sync not selected |

## Open decisions with owners and closure gates

| ID | Question / current assumption | Owner / due gate | Evidence needed; affected tasks |
|---|---|---|---|
| DEC-002 | Shell choice: reuse-first candidate versus fallback; no chosen production shell yet | Delivery manager; M1 exit, product owner for rewrite/material cost | Matched real-device renderer/auth/lifecycle/accessibility/plugin/build evidence; TASK-008/009 |
| DEC-003 | Minimum supported OS/devices, actual signing access and measured local startup/memory/simulation/save budgets | Delivery manager with QA/iOS; before corresponding spike/quality closure | Inventory and measured protocol including open hardware gaps; TASK-003 |
| DEC-004 | Local domain protocols, atomic save/wallet recovery and initial identity boundary | Architect with Swift/domain owners and QA; before dependent local integration | PHP-to-Swift rule inventory, local transaction/parity fixtures and offline tests; no gameplay API expansion; TASK-004/010–014 |
| DEC-005 | Store territories, product IDs/types/prices/terms, account association, refund/revoke/restore semantics | Product owner with backend/iOS; before M8 implementation/enabling commerce | Current official policy/product configuration reviewed at that stage, test environment and verified ledger contract; TASK-053–055 |
| DEC-006 | Mac App Store/direct/both, universal entitlements, update/coexistence/support policy | Product owner with delivery manager; before related packaging/commerce/release closure | Distribution/cost and signing/notarization/update evidence; TASK-003/008/053/060 |
| DEC-007 | Initial baseline/isolated ownership resolved: planning 27cd7e2 and separate role branches / worktrees are recorded, scopedintegrationcommits verified | Delivery manager; initial decision closed | Later baseline refresh/rollback/reproduction checks remain tracked under TASK-002; current source is no longer an uncommitted-only planning tree |
| DEC-008 | Legacy detail conflicts not restated in current summary: exact job interviews/mandatory bottom-League-Two dismissal, history cap/age99+, anti-resale, stadium duration and old pacing targets | Delivery manager + domain owner/QA; before affected item Ready | Compare actual captured code to historical assertions, record preserve/supersede/gap with exact expectation; no silent implementation from old prose. TASK-004/037/046/051/052/058 |
| DEC-009 | App wordmark/icon/data/club/player rights and actual distribution-ready presentation | Product owner; before release package approval | Rights/identity review of current supplied world and original art; older fictional-only policy does not authorize silently replacing current club identities. TASK-015/023/056/059/060 |

## Working assumptions

Local Swift authority and offline game/save/load are now selected, not a deferred alternative. PHP remains a read-only development oracle. Preserve the actual game, five sixteen-club playable divisions, complete feature scope and Retro feel. Optional cloud sync is not selected. The Architect checks significant native/interface/storage/trust/lifecycle designs with independent QA evidence kept separate. All production game data/database is local and external production calls are limited to Apple services; no custom account API or remote validation exception. Initial Apple identity and purchases are separate from gameplay; global reinstall/cross-device balance recovery, store policy, actual hardware and release remain owned open gates. The user authorizes scoped implementation, independent QA and local commits without repeated blanket approval.

## Historical environment observations

Root located Xcode at `/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer`: Xcode27.0 build27A5218g. `xcodebuild -version` and `-showsdks` succeed with an explicit `DEVELOPER_DIR`, including iOS27/macOS27 and simulator SDKs. The global selected developer directory remains `/Library/Developer/CommandLineTools`; a global switch is not required for per-command builds. Native compiler/SDK availability is confirmed. Coordinator later built the foundation Xcodeproject onMac (success38.1s) and ran its bundledWebKitreplay; this proof predates the full PlayerGame port and doesnot prove that newerclient runtime or anyiOS/device gate.

`simctl list` could not connect to CoreSimulatorService/access the applicable user-library paths under current permissions. Simulator runtime/device readiness and physical-device/signing/staging access remain to be established; do not infer that no simulator runtime is installed. Source portability, contract/fixture and QA planning work can proceed independently while the coordinator resolves execution access.

## Risks

| ID | Risk / impact / likelihood | Owner | Mitigation / gate / status |
|---|---|---|---|
| RISK-001 | Initial untracked baseline risk; high / observed then resolved | Delivery manager | Planning27cd7e2,isolated role workspaces and exact commits now exist; initial risk closed,continuing clean checkout/rollback checks remain TASK-002 |
| RISK-002 | Unknown mutation response duplicates debit/result/contract/accounts; critical / plausible | Backend+iOS | Fault-injection and free-refresh lock/reconcile contract; TASK-013/014/029/030/054; Open |
| RISK-003 | Devices/signing/staging unavailable leaves shell/lifecycle/purchase claims unproven; high / unknown access | Delivery manager | Inventory resource owner and keep device gate blocked instead of simulator substitution; TASK-003/008/057; Open |
| RISK-004 | Wrapper performs poorly with full sprite/crowd/cutaway/audio workload; high / unmeasured | iOS | Real report spike/full and three-match profile early; evidence-based shell choice; Open |
| RISK-005 | Old palette/credit clocks/postmatch flow or live simulation proposal leaks into implementation; high / observed source conflicts | Delivery manager+QA | Source precedence, full heading disposition, concrete AC and no independent client simulation; Open |
| RISK-006 | Rule-port gaps or concurrent source changes cause local parity drift; high / plausible | Backend | Versioned inventory/fixed snapshot, scoped gaps, compatibility tests and reviewed baseline refresh; Open |
| RISK-007 | Store/purchase/account-linking/refund rules invalidate product assumptions; high / not yet researched | Product owner+backend | DEC-005/006 before M8; Apple-verified purchases and durable local ledger/store testing; Open |
| RISK-008 | UI passes tests while visual/touch/VoiceOver/large-text state is unusable; high / plausible | QA | Matched gallery, actual input/accessibility matrix and device clips; TASK-057; Open |
| RISK-009 | Long-run world/finance/migration growth corrupts careers or stalls calendar; high / unmeasured | Backend+QA | TASK-052/058 deterministic/property/long-run/corruption recovery; Open |
| RISK-010 | First journey only routes to incomplete decision UI or defers account mutation; high / addressed in plan, unverified implementation | iOS+QA | TASK-030 genuine handlers and FIX-J02/04 required before TASK-031; Open until runtime evidence |
| RISK-011 | Earlier source label2584 conflicts with captured clean3b manifest; medium / found and corrected by root | Delivery manager | DEC-010 plus manifest/hash validation; planning correction recorded, not runtime test |
| RISK-012 | App/data branding rights or store presentation unresolved late; high / unknown review | Product owner | DEC-009 before release; do not replace current supplied identities without decision; Open |

Observed defects and executed bounded results now exist in the QA packet and current registers.md. Earlier planning statements about empty runtime registers are historical. No full connectedApplecareer/iOS/device/release acceptance is inferred.

## DEC-012 — Current sixteen-club world supersedes historical English counts

**Status:** source-parity correction independently confirmed by QA and approved for integration; full season/runtime acceptance remains open. **Affected promises:** G§4, TASK-015.AC3, TASK-034.AC2 and historical W§3.1 disposition. The user asked to preserve the current web game, not silently enlarge the database to an older narrative.

The captured `web/backend/resources/game-data/next-world-v1.json` declares `[16,16,16,16,16]`; its actual `clubs` dictionary contains16 names in each of Premier League, Championship, League One, League Two and Euro Super League,80 playable in total. Non-league pools contain15 English and81 European clubs. `WorldFactory::create` reads `repository->current()`, iterates the five DIVISIONS and actual bundle `clubs` entries (lines13,24–29), then builds division member lists from those clubs (lines134–143). Thus20/24 is not the current imported world.

`SeasonEngine.php` lines99–102 creates each lower-division play-off from indices2–5 (3rd–6th). `SeasonMovement::promotionCandidates` uses first/second/play-off winner. Its ordinary no-Euro-exchange case exchanges three clubs at each domestic boundary and one at LeagueTwo/non-league; Euro finalist exchange is required to preserve the recorded target sizes. QA demonstrated BUG-002 in the captured implementation: a lower-division finalist plus foreign Euro relegation can leave a domestic division short. The demonstrated defect is now fixed on isolated backend commit67c6370 with 23 independent cases/2112 assertions and boundary probes; original captured source remains unchanged, and no production deployment or malformed-old-save repair is claimed. Do not import a separate real-EFL rule table.

Bundle SHA-256: `81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d`. WorldFactory SHA-256: `b474f87023d7a14995d13d18eb153b2f12222349d68d7aaa2e960bbc110f80d6`. Coordinator receives `world-parity-evidence.json` with exact hashes for all four relevant source files. Archived files are unchanged. A future enlargement is a separate product/data migration decision rather than an accidental acceptance criterion.

## Current DEC-004 checkpoint — existing-cookie native route, implementation open

The team selected the bounded native URLSession/private cookie+Keychain/CSRF broker path using existing Laravel 13.37 core capabilities and actual bootstrap/login/me/logout routes. [Session contract](../contracts/SESSION-CONTRACT-004.md) remains the agreed detailed boundary if present in the integrated packet. No Sanctum or new bearer package or invented refresh endpoint is introduced. Real controlled HTTP43 checks passed on isolated probe43a9b78 and were independently source/evidence reviewed; native cookie parsing/Keychain/trusted main frame/actual connected UI remain active gates. Existing device/session listing/revoke-selected/logout-all functionality is not asserted as present.

See [current delivery registers](registers.md), [queue](dispatch-queue.json) and [next packet scopes](next-packets.md). Support/distribution/purchase/rights and legacyexactness decisions remain owned precondition gates at their affected slices; they do not globally pause ready code work.

## DEC-013 implementation risks and owned gates

- Backend/iOS: existing required email/password and native nonempty-email identity shape conflict with Apple missing-profile identities; migrate to an explicit Apple subject/profile contract, not fabricated email/password. Verify nullable/relay cases and unchanged web login.
- Backend: unique subject/transactional grant/challenge replay and stored-secret protection;500 must be once-only across callbacks/devices and rollback atomically. Minimal deletion deny-record/privacy retention must prevent resurrection without retaining deleted career data.
- iOS/root: real team/AppID capability/audience grouping, server Apple key and real provider/Keychain/device access are evidence/resource gates, not a repeat request for product approval. No invented TeamID, signing material or live acceptance.
- QA: prior password/fixture/native-wire passes are transport evidence only; test amended TASK010/011/014 and distinguish stub vs actual Apple. Preserve historical reviews/fingerprints.


## Local-engine risks requiring explicit closure

- Faithful port size: the pinned inventory covers 136 source files/21,512 whole-file lines; static dependency counts are upper bounds, not effort or minimum scope. Port the actual compatibility and spatial engines plus weekly/AI consequences.
- Numeric/RNG/report parity: preserve draw order, safe integer money, source date/rounding rules and report identity; independent fixtures compare real Swift execution.
- Durable local account/wallet/save atomicity: process interruption must not duplicate an initial grant, load debit, match or weekly settlement. Reinstall/cross-device recovery remains open without an approved protocol.
- Historical progress risk: prototype transport/UI tests and the old 44/183 or 9/183 counts are not local-native engine completion. Current criteria require reassessment.
