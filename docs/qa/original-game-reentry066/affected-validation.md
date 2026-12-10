# Original game reentry066 focused native QA

The corrected focused `--game-reentry` suite passed **88 assertions** on the accepted source tree. The C shim, 124-Swift compile/link, five private-constructor access controls, native runtime and wrapper all exited 0. Compile and runtime stderr were empty. The runner completed once from a physical read-only archive snapshot; it was not retried.

The executed tree was `56e21b68e8457ded40a6b383642fa6f54a285bcc`, shared by QA branch `d67b92b3544b65fdb168346fa76634ed633b5420` and accepted main `a45b1579ae70ef73813fa0b03b5fb168c1e8569e`. All 131 accepted production/resource pins matched before execution and the independently recomputed post-run manifest was byte-identical. The ten test/runner/C inputs retained exact post-run hashes.

The suite exercised original create/save intent through pre-reserve denial, unchanged-source retry, completed-but-final-reply-denied recovery, retained and cold pending/staged recovery, legitimate `saveNamed` nesting, competing heads/different pending commands, and authorize-callback perform/Finish/load/delete reentry rejection. It used genuine generated careers and disposable Mac SQLite/DATA claims. It did not run the match kernel, weekly/AI engine, wallet500, PHP comparisons, live profiles, Keychain, migration, app UI or a device.

The earlier first selected run exited 133 because the competing-intent no-write test observed state before an allowed Store witness recovery completed. Test-only correction `d67b92b` captured the coherent current Store state first and retained both the competing manual pending command and original in-memory attempt. No production source or expected operation behavior changed.

This result accepts the bounded recovery066 native behavior only. It does not establish frontend064, linked host065, WK/native UI, restart, production protection, physical-device or release acceptance.
