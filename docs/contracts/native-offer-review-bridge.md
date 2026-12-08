# Offer-review023 tiny native bridge proposal

Reuse exact existing origin/account binding and UX017 positive-action admission.
Five distinct actions: careerOfferReviewStatus, beginOfferReview,
checkOfferReviewReceipt, confirmOfferReview, resumeOfferReviewWithoutSubmission.
Common exact request keys: version=1, binding, action, accountID, epoch, careerID.
Begin adds only expected_version. Confirm adds only confirmationID. No extra keys;
strict safe integers/strings and existing bounded2KiB request parser. No JS operation
UUID, source/weekly ID, offer keys/descriptors, endpoint/URL or digest selector.
Only explicit Keep offers open & return to office dispatches begin, never timer,
entry, navigation or stale confirmation. Native creates the original UUID once.

Client displays a current coherent inbox from the same acknowledged source and
saved version as its expected_version; stale epoch/cache generation/version disables
the button. Native revalidates account/career/binding and source weekly witness,
loads fresh owned saved/economy data, derives the entire pending unreviewed batch,
and confirms it belongs to the displayed expected generation. Economy currently
has no version field: use existing versioned read-composition/final saved-version
check, not an invented projection version or a JS supplied hash. If another writer
changes generation, fail stale without retrying/rekeying. Server remains final CAS
and exact batch/flag-only authority. Displayed-current does not mean a transaction
lock across network reads. Fail closed on mismatched/malformed raw/public keys,
non-bool present reviewed flag, zero or >10 unreviewed offers, or required source
provenance absent. Offer descriptors/order are native-captured and journal-bound.

Reply uses the existing eight common scope/phase/reason/check/continue/resume keys,
with only the existing optional native opaque confirmation and typed result pattern.
Exact result has only resultingVersion (positive safe integer) and review (the
strict public six-field review effect). No raw receipt or whole saved projections
are added. Follow the existing coherent seven-read hydration/current-wallet bracket
at resultingVersion; stale/mismatched hydration remains unresolved/free recovery.
No Keychain/cookies/provider/session secrets. Parser rejects wrong
scope/source/digest/descriptor/order/count/version and nonterminal not_observed.
Normal original positive POST+strict latest owned receipt can native-acknowledge
within the live click (UX017); uncertain/lost/restarted outcomes require explicit
Check/Confirm/free Resume. No flag/balance-only attribution or automatic resend.

Current review completion is durable and tied to its original financial predecessor.
Fourth begin at review.result must validate review.source/weekly/expected=result of
that predecessor while retaining the current reviewed state. A newer weekly takes
priority over historical review only with exact predecessor/witness provenance;
all-family pending outranks either. Later Decision at review.result uses original
weekly context. Test both directions and fresh-process/same-install continuation.
No new general cycle/writer framework, recursive scan or generic JS POST capability.
