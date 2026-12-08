# Explicit local club choices

Pure value APIs return a NEW LocalWorldState, published only after success through the domain-neutral local Store. The input is untouched on throw. Rejected renewal is a successful state mutation, including attempts/increased demands; it must be committed, not retried silently. No gameplay API/account/receipt dependency exists.

LocalContractDecisions.quote returns the actual six renewal fields for an owned expired senior. renewExpired requires explicit weeklyWage/years/signingFee; terms are validated before target/business logic, matching source app guards. Low wage must not hide invalid years. Re-read current quotes after rejection; production never raises terms automatically. Agreement charges the source fee once and extends the contract; the third expired rejection and explicit release create the actual free-agent/history records. Normalization is reused through the single access-level change to existing LocalWeeklyEconomy.ensure; no rule copy/command gateway is introduced.

LocalAcademyDecisions.continueTrial/signYouth/releaseTrial require a pending review and the versioned country catalogue. Real Living.ensure executes first after target validation. Continue requires remaining matches; sign checks under18/ten-youth/35-total limits, creates the complete new RESERVE player and source25000 wage/contract, preserving original trial attributes even when assessment_seed changes. Release removes only the chosen trialist. No automatic choice fakes an empty queue.

LocalOfferReview.keepOpen requires the exact entire current unreviewed pending batch1...10. Missing reviewed is false; present nonbool is invalid. Every raw key/target/buyer is validated before flags change. Offers stay pending and no sale/decline/fee/clock occurs. Zero is explicitly unsupported by the source app/local boundary although the lower-level PHP batch method alone accepts zero on an empty queue.

Run test-native-local-club-choices.sh against the separately captured actual choice oracle. It binds source/context/input hashes, compares complete committed states and source quotes/outcomes, and verifies error copies are discarded even when raw PHP normalization mutated before throwing. Fixtures are test inputs/expected outputs only, never a production rules implementation.

No general transfers/jobs/stadium actions, complete career progression, Store once-only choice integration, offline UI or device acceptance is claimed by this component slice.

## Developer actual parity

First focused Swift compile/run passes1,750,388 checks across20 actual source cases:12 committed mutations,18 guarded rejections and four raw-mutating PHP errors whose attempted copies are discarded. Complete successful worlds, all published hashes, exact six-field quotes and outcomes match fixture `dab62971f071ebdb3343b2f98252ec52890151929c4b088bcd67b0744a0f46de`. No compiler/value correction, oracle edit or expected-state normalization was needed.

Coverage includes rejection→new quote→explicit agreement/fee; three rejections with final release; release preserving prior attempt; four academy choices; youth/overall limits; complete missing/false offer flags and stale/empty/incomplete/>10/corrupt guards; app terms validation before business rejection. Internal renewalDemand/renewalSigningFee are unrestricted calculations for projections; public quote/actions remain owned/expired-only. Weekly.ensure changes access only.

Independent source/copied parity QA and Architect significant interface/integration review remain separate gates. Production externalcalls are Apple/AppStore only; PHP is development parity only. These modules make no external calls. Store once-only integration, end-user UI, complete progression and device acceptance are not claimed.
