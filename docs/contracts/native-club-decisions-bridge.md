# Native Club Decisions bridge v1

Exact common request envelope: version:1,binding,action,accountID,epoch,careerID. IDs positive safe integers; epoch nonnegative. Structured whole numbers are validated as integers; no bool/fraction/string coercion. Encoded begin<=8KiB, other messages<=2KiB. Reject extras. JavaScript never supplies source match UUID, weekly UUID, operation UUID, digest, receipt, URL, headers or arbitrary backend command.

| action | Additional keys |
|---|---|
| careerDecisionStatus | none |
| beginClubDecision | expected_version,decisionAction plus exact target/terms below |
| checkClubDecisionReceipt | none |
| confirmClubDecision | confirmationID |
| resumeDecisionWithoutSubmission | none |

decisionAction is renew|release-expired-player|sign-trialist|retain-trialist|release-trialist. Renew adds player_key>=0,weekly_wage_minor_units>=1,years1..5,signing_fee_minor_units>=0. Release-expired-player adds player_key only. Academy choices add trialist_key exactASCII `[A-Za-z0-9._-]{1,50}` only. All numeric values safe; expected_version1..9007199254740990. No action-inapplicable keys. The web release-player seam maps only an actual owned expired senior target to release-expired-player; generic releases stay blocked.

Native preflight brackets current economy/living reads with owned career GETs at the original UI version. Public economy selection_key maps to command player_key. Contract targets must be owned, age>=18 and renewal.expired=true; academy targets must have review_pending=true, with remainingtrial>0 for retain. Native validates these conditions before minting an operation UUID or preparing a journal. Native never chooses an offer/academy action or predicts acceptance.

Replies have EXACT common8 accountID,epoch,careerID,phase,reason,canCheckReceipt,canContinue,canResume. reason null or fixed safe code. phase empty|due|unknown|confirmed|unavailable. Empty/due/unavailable have all capability booleans false. Due permits explicit eligible choices only. Unknown has canCheckReceipt=true; only a completed latest explicit Check adds confirmationID and canContinue=true. Confirmed has canResume=true only. Confirmation is native-created canonical32-byte base64url (`^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$`), bound to current account/epoch/view/intent/latest revision. Status/restore never mint it.

No earned Decision intent/source means empty, including earlier unresolved match/weekly or staged-only weekly records. This preserves earlier-family Check recovery. A pending Decision has priority over acknowledged history. Final mutation admission remains strict across load/match/weekly/decision; empty is not dispatch permission.

Only Resume adds result EXACT `{resultingVersion,decision}`. decision is the actual fixed17-field effect, with all inactive fields explicitnull: source_match_operation_id,weekly_operation_id,action,cash_before_minor_units,cash_after_minor_units,ledger_entries,expired_contract_count,pending_academy_review_count,player_key,player_present,contract,contract_outcome,trialist_key,trialist_present,trialist,new_player_key,academy_outcome. Core decoding validates strict signed-safe money,0/1 actual signing-fee entry, exact saved presence/outcome and inactive-null branches. Contract snapshot has weekly_wage_minor_units,expires_tick,renewal_status,renewal_attempts,youth_contract. Outcome has status,attempts,attempts_remaining,minimum_weekly_wage_minor_units,minimum_signing_fee_minor_units,agreed_weekly_wage_minor_units,agreed_contract_years,agreed_contract_games,message,player_name. Academy trial snapshot has trial_matches_remaining,trial_matches_completed,review_pending. The committed backend/core contract defines exact limits and consistency; no alternate flattened result.

Rejected renewals are completed saved business outcomes and receive the same exact receipt acknowledgement as agreement/release/academy choices. No automatic new offer, silent target/terms change or retry. A final failed expired renewal can release the player under the actual server rules; native reports the actual saved result.

Private POST `/careers/{career}/matches/{nativeSourceUUID}/club-decisions` body is original expected_version/action-specific fields plus native operation_id and weekly_operation_id. Receipt GET appends exact operation UUID. Source IDs come only from the witnessed per-career match/weekly chain. Canonical identity uses committed DecisionIntent vectors; no expected-version replacement after409. A positively received typed completed POST200 still requires its matching latest receipt under the same live action before acknowledgement. Lost/malformed/failing/cancelled replies use explicit Check/Continue, never resubmission.

Full completed outcomes are retained per-career/per-operation BEFORE journal acknowledgement. After the actual durable acknowledgement, publish that operation's witness, then atomically advance the per-career latest index. Previous acknowledged outcome/index remain intact while a new offer is pending. Global journal replacement requires the retained witness/index. Restore repairs only exact already-durable acknowledgements; no GET-alone resolution or automatic POST. UUID filenames hash exact bytes so case-sensitive identity survives case-insensitive filesystems.

Resume reads the latest acknowledged per-career outcome and immutable server receipt, verifies current career/economy/living projections at that result version, and checks actual cash/remaining queues. It never requires old match/weekly equality. Resolved actual queues lead to the existing saved Office flow; the backend snapshot commit supplies save authority. Current load-credit wallet is a separate free read. An unrelated/unresolved advance rejects hydration rather than replaying a prior choice.

Purpose-specific HTTP envelope128KiB, raw receipt64KiB, per-operation file256KiB with two unescaped base64 envelopes, per-career index8KiB. Generic configured8MiB and weekly16MiB limits remain unchanged. All files use private atomic/checksummed storage and shared admission; no file lock across await/network. Provider/identity/fresh-wallet readiness and actual trusted mainframe/view/document checks apply before the typed bridge.

Safe errors: decision_forbidden,decision_busy,decision_context_changed,decision_unresolved,decision_unavailable,decision_stale_confirmation,decision_version_changed,decision_target_changed. Status reasons decision_receipt_ready,decision_other_career_pending,decision_check_saved_outcome. No arbitrary server/provider text, secret body or fabricated success is returned.
