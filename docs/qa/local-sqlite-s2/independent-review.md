# SQLite S2 independent QA

PASS for corrected, **unselected** candidate `de6ad61b29fd10fd497137c580100efc5473ffb2ceca0eefec172ba15c1ec159`. Exact9 source files,85 protected entries,69 support entries and2 resources were verified in actor and new independent copy before/after (94 unique files). No app/profile/Keychain or production source edits.

| Actual independent run | Outcome |
| --- | --- |
| Corrected unchanged S1 runner,13985 | EXIT0,72 checks; full semantics/FULL/CAS/SIGKILL, probe/seam exclusion and both iOS SDKs |
| Corrected S2 `--basic`,37302 | EXIT0,114 checks; constructor/factory negatives, normal-seam exclusion, probe and both affected SDK graphs |
| Normal-production-graph persisted-corruption harness,5425 | EXIT0,36 cases/104 assertions:4 positives+32 negatives, stderr empty |
| Prior93b5 S2 `--all`,52570 | EXIT0,1169 checks; PRE-correction supporting evidence only |
| Prior affected S1,57182 | EXIT1,unexpected cannotOpen; retained first failure |

The sole production correction adds an existing-lstat final-symlink→invalidInput guard before SQLite open. Physical-parent validation and NOFOLLOW remain. Ten bounded semantic assertions cover live/dangling final links under all three primitive policies and claimed-Store rejection; other changed files are tests/README only. The original S1 expectation was preserved. Independent57182 was uninstrumented; separate developer diagnostic98404 confirmed the final-component symlink boundary before cannotOpen. Source review identified the category mismatch, and the unchanged full runner passed after correction.

The QA-only harness SHA `18e8282c58b865a4797751a38dae077d2dec54f3aab2dcf0207cb7937bd45cd5` compiled72 normal production Swift files plus one QA entry point/header, without test flags. It uses genuine disposable S2 state with synthetic persisted-row corruption and injected memory claims. Raw public SQLite handles close before Store reads; each negative baselines all3 logical tables and oldclaim/writecount AFTER tampering. Hash/checksum/revision, semantic ledger/balance/pending, metadata/FK, witness/predecessor/transition and finished/staged candidate corruptions all rejected precisely without logical rewrites or claim advancement. Controlled matching hashes/witnesses reached deeper semantic checks. Missing unstaged candidate correctly returned nil; healthy reads, exact genesis repair and valid direct-successor witness-only recovery passed. No historical completed commanddigest was invented.

Prior52570 reached generated-world canonical differential, actual500debit wallet, fault/concurrency and bounds/head-growth coverage: candidate29491943bytes; prospective head stopped at238careers/1045293wrappedbytes. These results belong to93b5. The reviewed one-guard delta required the affected checks above; the long trace was deliberately not repeated. Counts overlap: separate basic/fault modes repeat failuresAndBarriers, whereas --all dispatch invokes it once;1169 is the actual count, not a summed developer total.

Raw commands/PIDs/start/end/exits/stdout/stderr and hashes are retained in workspace evidence. Portable log applies display-only path aliases and trailing whitespace removal. Compiler/SDK/header pins and complete source inventories are in the JSON. Swift6.4, SQLite3.51.0, SDK27; no phone-latency claim from desktop timings.

OPEN: selected backend/controller/API adoption, importer/migration/pointer, actual native UI/lifecycle/Keychain restore and device protection-before-bytes/locked state, hardware powerloss, retention/growth/performance and broader domain/frontend gates. Armed SIGKILL and fixed32page FULL are bounded synthetic controls. This packet activates no live storage.

Exact9 source commit: actor `f6902effdb4a2f752b78eb499797d6e4b8191a46` → main `0ebb0685719fe3888a6652c2b82e12b9764f318f`, reported by coordinator after independent checks; no rerun.
