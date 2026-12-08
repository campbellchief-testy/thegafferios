# Local Living career rules

These pure Swift rules translate the pinned PHP `LivingCareerEngine` ensure, trial advancement and contract-expiry closure. Manager identity/name generation, country draw pools, youth intake, restored manager/job repairs, AI coverage/recovery and Living-reachable season narrative are computed locally. No expected world or report is read by production code.

`LocalLivingCareer(world:catalogue:)` owns a private value copy. Call `ensure()`, `advanceTrialistsAfterMatch()`, `advanceClock()` or `processExpiredContracts()`, then `snapshot()` for a new `LocalWorldState`. Unknown world fields are retained. Trial advance repeats ensure just as the source does. Expiry independently ensures the contract clock.

Run `app/apple/test-native-local-living.sh`; `GAFFER_LIVING_ORACLE` may name the reviewed actual PHP component capture. The tests generate new Swift worlds and apply declared input mutations. The explicitly derived restored-state input is labelled in the oracle. Complete ordered-step values, types, array order and canonical state hashes are compared. Selection-only cases belong to the separately owned selector module.

This checkpoint does not integrate friendly aftermath, weekly economy, persistence, the renderer or app host, and is not an offline-playable acceptance claim.

Developer validation: first compile and actual-oracle run passed **1,548,771 checks**, four Living cases and eleven ordered steps, using fixture `0db933be2f125ec494ecb16a466fed94e4d341bc16b311c1f9877b80412b0a51`. Full nested keys/types/arrays and complete canonical state hashes matched. No compiler, production-rule or oracle correction was needed during that run. Fresh seed 78123 is an independent computation/control, not an extra PHP parity case. The fixture records zero float paths for these states; this is not general floating-point coverage.

The unchanged source country resource is derived from ICU 78.3, not device locale. This test does not exercise every possible restored employment or narrative combination; the independently captured restored case and all reached initialization/expiry paths are compared without normalizing state.
