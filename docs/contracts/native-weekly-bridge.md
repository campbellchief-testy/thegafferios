# Native weekly accounts bridge v1

Uses the existing trusted bundled-mainframe envelope with exact `version:1,binding,action,accountID,epoch,careerID`. Account/career IDs are positive safe integers; epoch is nonnegative. Whole structured WebKit numbers are validated as integers; booleans, fractions, strings, unsafe values and extra keys are rejected. Begin<=8KiB encodedUTF8; other actions<=2KiB. Native alone resolves the witnessed per-career source and generates one operation UUID. No URL, method, headers, UUID, digest, receipt or credits are accepted from JavaScript.

| action | Additional exact keys |
|---|---|
| careerWeeklyStatus | none |
| beginWeeklyAccounts | expected_version: integer1..9007199254740990 |
| checkWeeklyAccountsReceipt | none |
| confirmWeeklyAccounts | confirmationID |
| resumeWeeklyWithoutSubmission | none |

Confirmation is canonical unpadded32-byte base64url (`^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$`), native-created and latest-observation/account/epoch/view-bound. It is never restored or minted by status.

All replies have EXACT common8: accountID,epoch,careerID,phase,reason,canCheckReceipt,canContinue,canResume. reason is null or a fixed safe code. phase is empty|due|unknown|confirmed|unavailable. Empty/due/unavailable have all capability flags false; due permits the existing explicit Process accounts action, never automatic dispatch. Unknown has canCheckReceipt=true/canResume=false. Only a completed latest explicit Check reply adds confirmationID and canContinue=true. Confirmed has only canResume=true. No other keys except the Resume result below.

When this career has no weekly intent/retained outcome or earned due/settled match source, status is empty even if a match/load is unresolved. A staged-only match handoff has not earned weekly authority. This lets existing match/load recovery remain reachable; actual weekly mutation admission still rejects every conflicting pending family. Earned weekly unknown/confirmed/due stages keep their precedence.

Resume adds EXACT `result:{resultingVersion,accounts}`. resultingVersion is the retained completed weekly receipt's original expected_version+1; accounts is its actual strict12-field effect. Effect fields: source_match_operation_id,opening_market_tick,closing_market_tick,opening_balance_minor_units,closing_balance_minor_units,entries,transfer_budget_minor_units,wage_budget_minor_units,weekly_payroll_minor_units,wage_variance_minor_units,chairman_warning,computer_transfers. Ticks/budgets/payroll are nonnegative safe integers; balances/amounts/variance signed safe integers; closingtick=opening+1; variance=wagebudget-payroll. Entries1..260 are exact tick,category,amount_minor_units,balance_minor_units,description and validate their ordered balance chain. Transfer rows0..1000 are exact player_name,position,from_club,to_club. Category<=100UTF8bytes, description/warning<=2048, transfer strings<=256; nonempty strings, warning nullable. No raw snapshot, inferred forecast or repeated financial command.

Native backend POST is `/careers/{career}/matches/{sourceMatchUUID}/weekly-accounts`, body EXACT `{operation_id,expected_version}`; receipt GET appends `/{operationUUID}`. Both source and operation retain exact UUID bytes/case. Source comes only from the durable witnessed match binding. The original UI expected_version must equal a fresh owned career read and cannot precede the match result. No409 version rewriting/retry.

POST200 is itself the completed11-field receipt; normal one-action continuation still requires a matching latest free receipt and fenced native acknowledgement. A lost/malformed/failing/cancelled/context-changed response stays unresolved until explicit Check/Continue. Preparation persists under shared admission before POST. Pending load/match/weekly states block conflicting domain dispatch. The completed weekly receipt is retained per-career before journal acknowledgement; the actual acknowledgement witness is persisted before marking the match source settled or replacing the global weekly journal. Restore/status may repair only that exact already-durable local acknowledgement, never POST or acknowledge an unknown outcome.

Weekly reply HTTP envelopes are capped at16MiB by a dedicated private purpose. Configured generic reads remain8MiB by default. Per-career weekly records have an explicit32MiB cap covering a<=16MiB receipt through two unescaped base64 envelopes plus bounded metadata; match sources retain256KiB and ordinary journals8KiB. The pure decoder cap is not permission to increase generic bridge limits.

Resume brackets current owned career reads around the immutable receipt and rejects changed versions. Weekly's result checkpoint replaces the old match version for current hydration; it never rewrites historical match identity. Current load-credit wallet remains a separate free read. Future decision stages must supply their own latest acknowledged checkpoint rather than force old weekly/match version equality. Club Decisions and all other domain commands remain unavailable in this packet.

Safe failure codes: weekly_forbidden,weekly_busy,weekly_context_changed,weekly_unresolved,weekly_unavailable,weekly_stale_confirmation,weekly_version_changed. Safe status reasons: weekly_receipt_ready,weekly_other_career_pending,weekly_check_saved_accounts,weekly_acknowledgement_required,weekly_source_unavailable,weekly_other_command_pending. Error promises reject; they never fabricate empty/success.
