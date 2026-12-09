# CPU020 derived fixture-subset cup boundary

APPROVED within the existing labelled derived-input scope. No new API, production change or runtime authorization.

Immutable CupScheduler.php:15–28 always calls refreshEntryRounds first. Lines49–81 recreate FA Cup and League Cup entry_rounds even when cups initially equals an empty array. Therefore cups=[] is not a source-supported scheduler-disable switch.

Setting each retained supported cup's fixture_indexes to the explicit empty array is a genuine input-state boundary: isset is true, so normal repair methods still execute; repairUnplayedOpeningDraw:89 and repairActiveRoundDates:162 return for empty indexes, and repairLegacyFinalRound:140 returns unless there is exactly one indexed fixture. advanceCompletedRounds:178 still calls the real ensure, then its strict empty-index branch:182 skips participant aggregation/scheduling. Entry refresh remains observable in the complete expected world. Do not clear or suppress that real effect.

Conditions: declare every fixture subset/reindex and per-cup empty-index patch, retain exact input world/prehash and original named-stream seed identity by final fixture index, and describe these cases as derived reduced-fixture worlds. Preserve real cup metadata rather than claiming a naturally reached active cup state. No mocked scheduler, expected-world clipping or full-play authenticity claim. Both genuine full-home and full-unmanaged positive contexts retain active cup data; a separate nonvacuous managed case proves cup advancement occurs after the fixed candidate loop and newly appended fixtures are not immediately simulated. Unmanaged genuinely does not call cups; its full input must still retain cup state, with complete unchanged cup data verified unless another real reached rule changes it.

No issue found in this precise boundary. Complete authored capture/tests/frame admission, genuine first capture/replay and independent parity remain open. Architect inspected source only and ran no PHP/Swift/domain/app operation.
