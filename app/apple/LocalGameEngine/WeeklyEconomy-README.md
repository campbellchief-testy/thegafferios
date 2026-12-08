# Actual local weekly economy

`LocalWeeklyEconomy.processWeeklyTick(world:inout LocalWorldState)` ports the pure source EconomyService transition at3bb0dc5. It returns ten source finance fields and mutates the complete world. It uses no SnapshotService, Living engine, game API, account/wallet or database; club finances are distinct from local load credits. The temporary local value accumulator keeps player arrays mutable without repeatedly rebuilding all3520 players on every field update.

Source order is preserved: normalize contracts/history/budgets and fund any new-season allocation before sampling opening cash; advance market tick/cooldowns/pruning; sample payroll; enforce wage budget (possibly sale); post wages/gate/TV/costs/interest/support; enforce overdraft; actual AI transfers/history; incoming interest; enforce overdraft again. Source payroll is deliberately sampled before a possible forced sale. Entries retain running balances and the last260 rows. AI managerInvolved=false avoids writing human manager transfer histories. All source named streams, candidate ordering and conditional draws are local and deterministic.

Five implementation files separate weekly orchestration, club funding, pricing/destinations, AI transfers and incoming interest. Existing source-backed RNG, clock, skill/wage/financial-standing helpers are reused; opening financial budget is not multiplied after truncation to approximate current transfer budget. No remote controller/command/offer-decline interface or new gameplay framework is introduced.

Run `app/apple/test-native-local-weekly-economy.sh`. It loads the pinned actual D oracle only as a TEST boundary: complete captured post-match worlds are the component inputs; Swift must compute every full post-weekly field and returned finance value. Production code never reads fixtures. Tests compare complete typed objects/arrays/scalars and canonical hashes, immutable match/calendar fields, deterministic fresh-input repetitions and actual interest primitives. A second call on the same world advances another weekly tick; local once-only admission/atomic persistence is a later integration requirement.

Initial full parity target is three D cases with actual3/1/3 AI transfers, including the expiry/free-agent input. Monthly interest due, chairman-support decisions, wage-deadline forced sale, overdraft auto-sale, old financial-model migration and every incoming-interest branch need a later small actual PHP-derived capture before those branches are parity-closed. Their source logic is present but normal-D parity must not be relabelled complete branch coverage.

The complete fresh-world→actual local match→aftermath→weekly chain, explicit player choices, atomic save/load/credits/restart, offline renderer/UI and device performance remain open integration gates.

## Developer parity evidence

First and final focused actual Swift runs both exit0:437,296 checks, all three complete post-weekly worlds and exact ten-field finance results, seven actual AI transfers. Full canonical hashes and every nested scalar/type/order match D4fae. No compiler or value mismatch, fixture normalization, expected-state edits or source finance-rule workaround occurred.

Between successful runs, source self-review corrected optional isset/null guards and made calendar/table/statistics/board metadata reads direct, avoiding reconstruction of the full player array just to inspect metadata. The final affected three-case runner passed unchanged expected outputs. This is an implementation efficiency correction, not a measured device-performance claim. Rare-branch parity and all application/store/UI gates above remain open; independent source/parity QA is required before integration.
