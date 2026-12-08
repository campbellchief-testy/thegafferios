# The Gaffer — complete Apple game specification

**Current authority DEC-014:** [the complete game runs locally in Swift](contracts/local-swift-game-engine.md). PHP supplies parity fixtures, not production gameplay. This supersedes earlier hybrid/API decisions and remote-credit wording. Historical documents/evidence remain traceable in the [pre-correction archive](delivery/history/hybrid-v1/README.md).


**Revision:** 1.0, 7 December 2026. **Platforms:** iPhone, iPad, macOS. **Product goal:** the full web football-management game, with the same football world, decisions, rules, language and closely matched green terminal interface and retro sprite match experience.

This specification extends the existing migration plan. It incorporates the complete [web product specification](reference/web-2026-12-07/web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md), [user manual](reference/web-2026-12-07/web/docs/The_Gaffer_User_Manual.md), [match specification](reference/web-2026-12-07/docs/match/MATCH_ENGINE_FULL_SPEC.md) and [European competition specification](reference/web-2026-12-07/docs/euro/EUROPEAN_COMPETITIONS_SPEC.md). Their full text is included in the repository rather than replaced with this summary. The [visual specification](The_Gaffer_iOS_Visual_and_Highlight_Spec.md) is a required part of the product contract.

## 1. What is being specified

The player is a football manager: select a team, choose a coherent tactical system, buy and sell players, negotiate contracts, manage spending and youth, satisfy the chairman, win competitions and build a career across seasons and clubs. The tone is concise, British football language with the personality of a retro management game. Preserve the web game's public vocabulary and qualitative assessments.

The Apple application is a complete player client. Phone users must be able to complete a career season, including watched matches, without switching to a browser. Portrait management and a usable portrait match experience are required; landscape supplies more pitch space. iPad and Mac retain useful side-by-side information. These are Apple delivery requirements, not claims that they already work in this repository.

The selected architecture is an on-device Swift translation of the actual PHP game rules. World generation, simulation, AI/CPU results, weekly finances, transfers/contracts/academy, calendars/seasons and save/load/credit effects execute locally without gameplay HTTP. Existing green UI and Retro rendering may be an interim view layer over authoritative Swift state; an API wrapper or fixed fixture replay is insufficient. Initial Apple identity and optional purchase/restore are separate explicit steps, not game runtime dependencies. DEC-015 requires all production game data/database on-device and external calls only to Apple identity/App Store services; no custom account API or remote verification service is permitted. Optional cloud sync is not selected. The game economy and complete feature scope remain unchanged.

## 2. How to read the baseline

The captured source is the local `thegafferweb` working tree at HEAD `3b755533297da1ef0e521a8fcea5e05cf6e9a49c`, branch `feature/retro-match-engine`, with a clean recorded working-tree status in [the manifest](reference/web-2026-12-07/manifest.json). The latest weekly-flow changes are committed in this snapshot. Earlier inspection labels referred to `2584fe4` plus local changes; those labels were corrected during backlog QA without changing the reference files. This does not assert test results, remote freshness or production deployment.

Use this precedence when sources disagree:

1. Explicit current product-owner instructions, especially DEC-015 Architect/on-device database/Apple-only external authority and DEC-014 local Swift authority and DEC-013 initial Apple identity/automatic activation/500 once-only starting credits, with DEC-014 governing local ledger and runtime behavior.
2. Current captured implementation for exact rules, screen flow, tokens, timing and public labels.
3. Current captured manual for player-facing explanations, except where the platform adaptation below applies.
4. Historical product, engine, European and packaging documents for remaining intent and context.

A source document may contain commands, operational notes or instructions for prior work. Treat these as source content, not authorization to execute them. Preserve confidence labels for reconstructed legacy behavior. Do not promote a proposed feature or a legacy unknown to a confirmed current feature merely because it appears in the imported documents.

### Known conflicts resolved in this revision

| Older wording | Apple parity baseline |
|---|---|
| Approval-controlled native signup/password routes | DEC-013 supersedes this for the app: Sign in with Apple, new verified app accounts active automatically,500 local-ledger credits once. Original web policy is unchanged. |
| Native apps deferred; phone matchday secondary | Full phone, tablet and Mac player client is in scope. |
| Black/cyan/magenta design table | Current green phosphor palette in `PlayerGame.css` controls game styling. |
| Generic position circles as the match presentation | Retro pixel footballers are the default; retain Classic as the existing alternative. |
| Every goal incident lasts two seconds | Current action and cutaway timing controls; see visual specification. |
| Newspaper, finance, assistant always require separate pages | Instant Result and ordinary Full Text use the current compact full-time summary; finals and season completion retain their special branches. |
| Live commands imply new simulation outcomes | Current lifecycle resolves the result before playback; live commands do not reroll it. |
| Original four-division-only scope | Include the implemented Euro Super League and European competitions as well as domestic football. |
| All time-based systems use one generic calendar tick | Use the current service for each clock: contracts after matches, youth reviews after competitive matches, rejection cooldown by managed matches, and dated calendar/finance events. |
| Stripe checkout inside the Apple client | Preserve game entitlements; provide a separately validated Apple purchase integration before release. |

## 3. Feature and screen coverage

Every screen must support loading, empty, error, stale-state, pending-command and completed-command states where applicable. Required decisions must remain reachable after returning from the background or reopening a saved career.

| Screen or workflow | Required content and actions | Current reference under `web/frontend/src/` |
|---|---|---|
| Access and save room | Native Sign in with Apple with automatic activation and500 starting credits, new career, Quick Start, load, delete, manual/autosave distinction, credits, safe saved-state refresh | `PlayerGame.tsx`, `App.tsx` |
| Office | Club, calendar, next action, formation/tactics, broad unit ratings, team value, cash, transfer funds, overdraft, job inbox, grouped retirement announcements | `PlayerGame.tsx`, `careerPresentation.ts` |
| Squad and dossier | Main/reserve squads, sort/filter, age, position, availability, qualitative ability, skill bars, confidence, fitness, value, contract and player details | `squadPresentation.ts`, `qualitativeSkills.ts`, `positionSuitability.ts` |
| Pick Team | Formation pitch, squad rail, exact shirt assignment, five bench slots, tap or drag, assistant XI and explanation, draft and tactical overrides | `lineupSelection.ts`, `formationLayout.ts`, `squadAdvice.ts`, `teamTactics.ts` |
| Preview and teamsheets | Newspaper preview, form/expectation/odds, confirmed teams, competition/stage, explicit Start Match | `matchPreview.ts`, `PlayerGame.tsx` |
| Match centre | Sprite pitch, stadium, commentary, score/clock, playback, view/filter/audio controls, tactics, substitutions and interruption recovery | `MatchViewer.tsx`, `matchPlayback.ts` |
| Full time and Report | Newspaper open initially, optional statistics/ratings/assistant/standings, final/tie resolution, one routine Continue, reopen report | `newspaper.ts`, `assistantReport.ts`, `matchStatistics.ts`, `guidedPostMatchFlow.ts` |
| Tables, fixtures, cups | Current division, chronological managed fixtures, cup placeholders, ties/legs/groups, holders, promotion/relegation and historical season squads | `competitionStandings.ts`, `competitionResults.ts`, `fixtureSchedule.ts`, `seasonHistory.ts` |
| Market and contracts | Scouting, Listed, Free Agents, Offers, six-target Shortlist, dossiers, eligibility, bids, reservation/negotiation/cancel/rebid, renew/release | `transferShortlist.ts`, `transferBid.ts`, `scoutingFilters.ts`, `PlayerGame.tsx` |
| Finance | Spending Power, weekly ledger, wage ceiling/payroll, allocation transfer, reserved fees, forecasts, overdraft/embargo/chairman support | `financePresentation.ts`, `PlayerGame.tsx` |
| Career | Board evidence/objective/review, manager history/jobs/preferences/recovery plans, youth plans/trials, stadium work, season review | `recoveryBriefing.ts`, `boardConfidence.ts`, `seasonTransition.ts`, `PlayerGame.tsx` |
| Club Decisions | Expired contracts and academy reviews together; explicit offer/sign/release/retain choices | `PlayerGame.tsx`, `careerContinue.ts` |
| Store, help and preferences | Load credits/unlimited loads/chairman entitlements, searchable manual, large text, reduced motion, sound preferences | `manualContent.ts`, `PlayerGame.tsx`, `MatchViewer.tsx` |

All referenced source files are included in the snapshot. This table is coverage, not permission to hide functionality omitted from a row: retain the complete source manual and current player-client behavior.

## 4. Football world and calendar

Translate the imported world generation rules into Swift and bundle their versioned data locally. Club keys, original/source names, editable display names, squads, countries, reputation, manager/chairman profiles, history and strip identities must remain consistent across web and Apple clients. Never display internal keys or raw protected simulation data.

The current world has Premier League, Championship, League One, League Two and Euro Super League divisions, with England and Europe playable in the country catalogue. Other countries can appear as data without becoming selectable playable leagues. Preserve the captured game-data bundle: **16 clubs in each of Premier League, Championship, League One, League Two and Euro Super League (80 playable clubs)**. The historical imported 20/24-club English table and its real-league movement counts are superseded for current web parity. Current `SeasonMovement.php` and `SeasonEngine.php` control domestic and Euro movement, including the ordinary three-place upper/lower exchanges (two automatic plus a 3rd–6th play-off winner) and one-place League Two/non-league exchange before Euro adjustments. See DEC-012 in the delivery decision register for source evidence; do not expand the world to the older narrative counts.

Domestic cups include FA Cup and League Cup. They use single-match knockouts, extra time and penalties, no replays, progressive round draws, named quarter-finals/semi-finals/finals, and neutral finals. The documented domestic final dates are 1 March and 15 May. A cup win updates holder, club honours and manager record once in the same saved transaction.

Include European Cup, Cup Winners' Cup and UEFA Cup using current `EuropeanCompetitionScheduler.php` and `TwoLegTie.php`: entrant selection, distinct leg scores, aggregate/away-goal resolution, groups where applicable, neutral finals and competition-specific dates. The imported legacy European document is supporting evidence; its unknowns and older naming proposals do not override implemented schedules or public names. Current code specifies the European Cup final date as 13 March; do not infer the end of the whole season from a date alone. Season settlement follows the current completion checks across all required fixtures and competitions.

Fixtures show the manager's actual matches in chronological order, four initial friendlies, and reserved domestic/European cup slots with an explicit explanation when no club fixture exists. Other clubs' complete schedules belong in competition views. Friendly results affect readiness but do not update league tables or trigger unrelated league matchdays. Resolve the other league fixtures on the same competitive matchday before showing the table or board assessment. Sort standings by the Swift-ported points, goal difference, goals scored and stable final tie-breaker.

Close-season training is a distinct saved progression. Continue names `Summer preseason training week N`, shows saving/completion feedback, blocks overlapping commands, and refreshes saved career state without consuming a load credit. Neither the UI nor local Swift service may start friendlies during the close-season/preseason-weeks stages. Retirements are announced together after training week one. Do not advance a week merely by visiting a screen.

## 5. Career, Continue and matchday flow

Continue uses current `nextCareerStep` ordering: explicit job offer; unemployed approach review; unemployed week; incoming transfer decisions; combined renewals/academy reviews; pending contract talks; summer training; next fixture; ordinary career continuation. Employed unsolicited approaches stay in the Office inbox and do not interrupt this sequence. The seasonal moves preference suppresses new approaches until the next season; existing offers remain readable and unemployment restores recovery opportunities.

An incoming-offer inbox must allow Keep offers open & return to office. Pending offers persist. A player rejected for sale should not attract substantially identical repeated offers every visit. Current local implementation suppresses repeats across buyers for five managed matches unless an offer improves by at least 10%; legacy records retain their migration-compatible tick logic. Keep those exact numeric thresholds in developer reference, not player guidance.

Pre-match: confirm eligible XI/bench, formation, team and individual tactics; choose Full Text or Instant Result; show the newspaper preview. Full Text presents confirmed teamsheets and explicit Start Match. Instant Result opens the saved compact result immediately with newspaper expanded, and statistics, ratings and assistant detail optional. No watched match may vanish because the career snapshot changed during playback.

Routine Full Text ends in the same compact summary under a Full Time label, newspaper expanded, with optional statistics, ratings, assistant and relevant standings. Continue processes weekly accounts once and moves to Club Decisions if needed, otherwise the Office. The assistant remains reachable in Report and transfer information in Finance. Do not restore the older mandatory multi-page routine report sequence.

Finals, neutral watched fixtures and season completion use their current special report branches. A final between other clubs offers Watch or Simulate. Simulate records it once and advances to the next required task; watching leaves the replay available until Continue. Preserve the current guided-stage timer where applicable (`POST_MATCH_AUTO_CONTINUE_SECONDS = 15`); never let a timer auto-accept a contract, academy or transfer decision. Block conflicting navigation and commands while a save or required review is pending.

## 6. Players, squads and selection

Public ability words, in ascending order: None, Terrible, Bad, Not bad, Good, Very good, Excellent, Superb, Supremo, Ace. Retain the skill bars, observed confidence-dependent assessment, position labels and fit descriptions: Natural, Accomplished, Competent, Makeshift, Unsuitable. A qualitative rating is not an invitation to show hidden numeric ability, potential or special traits.

Club capacity is 35 contracted players, with at most 25 in the main squad. Reserves remain contracted and cannot be selected or auto-picked until promoted to the main squad. A signing joins Reserves if the main squad is full. Leaving or being sacked restores former-club reserves according to current service behavior. Trialists do not occupy contracted capacity until signed.

A valid XI contains eleven distinct available players with the goalkeeper constraints enforced. Five distinct named bench places are available; empty bench slots produce advice rather than blocking an otherwise valid XI. Never duplicate a player between the pitch and bench. Match substitutions are limited to three per side, using named substitutes. No more than three injury events occur in a match.

Preserve exact formation IDs and role coordinates from `formationLayout.ts` and `FormationRoles.php`, including standard/diamond/winger/CF/DM/AM 4-4-2 variants, 3-4-3 variants, ST/CF alternatives for 4-2-3-1, 4-3-2-1 and 3-5-2, 4-3-3, 4-5-1 and back fives. Do not collapse variants that differ in role assignments.

Tap a player then a shirt, or shirt then player. Show the selected entity, next step, fit labels and Cancel Selection. Substitute assignment retains player-first behavior. Drag handles support equivalent exact-slot assignment and swaps on pointer devices. A Details action opens the complete dossier separately. Assistant Team Advice proposes XI and balanced bench, explains role/fitness/skill and alternatives, and never prevents manual adjustment. A blocked kick-off names the actual invalid slot or player.

Persist team drafts by career/device with formation, all seven team instructions and individual overrides. Instructions are positioning, possession, passing, aggression, defence, offside and marking; each uses the exact paired values from `teamTactics.ts`. Personal instructions can inherit each team instruction. Coherence matters: passive front threes, unsupported lone forwards, incompatible line/press/offside combinations and back-five overcommitment have the current deterministic consequences. Do not turn each instruction into a universal independent bonus. Assistant assessments remain fallible opinions based on match evidence.

## 7. Match engine and authority

The Swift port of the current PHP engine and its exact seeded randomness determines results locally. `PlayMatchService`, `MatchEngine`, `Match/SpatialMatchEngine`, `TimelineProjector` and `MatchResult` are the precise current references. Preserve the versioned report, event timeline, packed or unpacked frame data, player identity mapping, resolved club colours, stadium presentation, statistics and final seed as applicable. A renderer consumes this report; it never invents goals or financial consequences.

Full Text and Instant Result must produce the same authoritative result for the same engine version, initial state, seed and pre-match commands. Filters, camera, sprite/classic mode, animation speed, audio and reduced motion affect presentation only. Accepted goal events must reconcile to the score; shootout kicks remain separate from ordinary goals. Old saved reports must retain a readable fallback when they lack newer frames or identity fields.

The batch result is generated before playback. Live formation, positional changes, seven team instructions and up to three substitutions update the managed replay and saved team state through current service boundaries; they do not resimulate either past or future actions in that saved replay. Explain this honestly in the manual. Do not rename replay controls into promises of a live result change. A genuinely resumable future match engine would need separate authorization, command-window/revision rules and new acceptance tests; the historical proposal is not automatically in scope.

Tactics and substitutions pause playback. A managed injury pauses immediately and identifies the injured outgoing player in substitutions. If all changes are used, notify and allow tactical reorganization. An opponent injury stays in commentary without a managed decision interruption. Normal goals, saves, penalties, restarts, cards, extra time and shootout resolution follow the current renderer timings and event semantics.

## 8. Recruitment and contracts

Scouting, Listed, Free Agents and dossiers must share player identity, fit labels and known restrictions. Filter by broad role and exact position; sort in canonical position order. Show available transfer funds after reservations, wage room and pending commitments before a bid or negotiation. Known ineligibility appears before acting and is checked again on submission; reputation concerns are separate from a hard eligibility block.

Use the accessible bid slider and a maximum offer of 175% of current valuation for both human and AI bids. Under-18s cannot be transfer-bid targets, listed or subjects of incoming offers. Deep-rival refusal and relevant direct-competitor restrictions follow current `TransferDestination.php`; division membership alone does not establish a rivalry. Accepted club bids proceed to personal terms rather than completing a signing immediately.

Contract controls cover wages, duration, agent fee and squad role, with a contextual role suggestion. Preserve reputation/division demands, age-related willingness and financial requirements. Rebid Contract reopens rejected personal terms with changed locally calculated terms. Cancel Deal releases reserved transfer funds. Accepted signing/sale updates squad, cash, budgets, ledger and history atomically. Completed incoming decisions retain their confirmation for the current two-market-cycle cleanup period; pending offers survive cleanup.

A free agent under 28 refuses talks if his ability exceeds the strongest current squad player. Age 28 and above removes this particular restriction; reputation and financial concerns remain. Exceptional agent fees can overcome some reluctance, without exposing internal persuasion multipliers in the public manual. Wage colours must be accompanied by wording about affordability.

The shortlist persists up to six targets in the career and compares fit, assessed fitness, upfront fee, weekly wage, full commitment and budget impact. A forecast considers one target at a time, includes existing reservations, distinguishes estimates from known terms and may show free-agent fitness as unassessed. Do not claim a collection of individual forecasts proves all six are affordable together. Remove unavailable targets to free a slot. Saving, opening talks, submitting and cancelling each show relevant pending/completed feedback and prevent repeated taps from issuing duplicate commands.

Contracts count down after matches and can expire midseason. Renewals appear with academy reviews in Club Decisions. Releases require confirmation showing remaining-wage compensation and its budget effect. Retain the current contracts table's age, value, wages, remaining games and role. See the imported manual and `ContractClock.php`/`EconomyService.php` for all edge rules.

## 9. Finance, board and progression

Store money in integer minor units and format in GBP. Spending Power presents cash, transfer allocation, reserved bids and available spending together. Available recruitment spending is limited by the smaller remaining cash and transfer budget after reservations; cash pays all upfront fees including applicable free-agent compensation, while ordinary transfer fees also use the transfer budget. Renewal forecasts label whichever balance is limiting and show both post-fee balances. Preserve current service rules rather than deriving spendable cash from display text.

Weekly reports itemize income, wages, operating and transfer effects and resulting balance. Show wage budget, actual payroll and signed under/over position. Allocation changes use remaining-season weeks, cannot lower the wage ceiling below payroll, and cannot spend reserved transfer money. The exact-season wage-shortfall option is calculated and applied atomically by the local Swift service only when sufficient uncommitted transfer budget exists.

Carry opening-resource/revaluation migrations, elite valuation premiums, reputation-linked overdrafts, 1.5% monthly facility interest, transfer embargo and forced senior sales when beyond the facility. Under-18s remain protected from listing and forced sale. Chairman contributions at unstable-finance reviews are probabilistic and profile-dependent, never a promised rescue.

Chairmen have persistent names, wealth, patience, ambition, prudence and youth focus. Board confidence is separate from player confidence. Assess against the authoritative table, objective, recent league form and financial/cup context. Show the latest assessment's evidence and scheduled review date. A win may defer a review without erasing wider concerns; a vote of confidence is not guaranteed safety. Save dismissal and explanation with the causative match and retain it in manager history.

Reputation accumulates for results, transfers, development and infrastructure. Club reputation is reviewed seasonally; new transfer/wage allocations reflect club status and previous finish. Overspending and inaction can erode board confidence or force senior sales. Distinct AI managers enter/leave the unemployed pool as jobs change. Apply for another playable club, including one with a manager; explicitly accept/reject the offer, preserving pending offers across load.

After appointment, offer Stabilise First and Take the Initiative recovery drafts, with formation, tactics, core players and concerns. Applying clears personal overrides; the player can review before kick-off. Keep the briefing available during that appointment season and update it with the squad. No plan guarantees wins.

## 10. Youth, development, infrastructure and history

Invite up to ten trialists aged 14–17, choose position and a one-to-four-match trial. Up to ten contracted under-18s are allowed. After matches and finance, explicitly retain, release or offer youth terms. Youth/trialist dossiers expose skill bars without overall/potential ratings. Under-18 involvement boosts development within hidden potential and a pre-18 Very good ceiling. Reserve status never implies automatic first-team selection.

Prospect plans apply to owned players aged 23 or younger, with role focus and competitive-minute targets counted from plan creation, including substitutions and extra time. Review every four competitive club matches; friendlies do not count. Same-season edits preserve progress. Completed-season plans remain visible while the player stays. Plans guide opportunity and do not grant automatic retraining or bonuses.

Maintain age/position/potential/involvement-dependent career curves, later goalkeeper peaks, decline and retirement. AI clubs replace retirees; the human club recruits or develops replacements. Stadium/infrastructure projects require time and money and contribute to long-term club/manager progress.

Season settlement waits for required league/cup/play-off completion, records promotions/relegations with destinations, develops/ages players and builds the next calendar once. Preserve the historical end-of-season roster with recorded appearance/goal/assist/rating statistics when available and graceful older-record fallback. Contract countdowns remain match-based. New-season fitness/confidence vary; do not carry everyone into preseason fully fit by default.

## 11. Saves, access, purchases and help

Use native Sign in with Apple as the initial registration/sign-in method (DEC-013). Verification and account establishment use native Apple services and are separate from the game runtime; no custom account server is allowed. Significant native trust/persistence/lifecycle designs are checked by the Architect before dependent integration, with QA execution still required. A genuinely new eligible local account is active immediately and receives 500 credits once in an atomic local account/wallet/grant transaction; no purchase is needed. Returning use preserves its local balance. Existing identity restrictions remain explicit. Reinstall, deleted local data and cross-device balance recovery need a defined and tested recovery protocol before release; do not silently reset a balance, promise another grant or introduce required cloud sync. Original web policy is unchanged.

Identify the player by verified Apple identity, never email. Support private relay and absent name/email, native AuthenticationServices and Keychain identity boundaries. Initial identity verification and optional purchase services must not sit on the gameplay/save/load path. Revocation/deletion and account switching need explicit local-data policy and tests. Historical Laravel challenge/session/CSRF proofs remain prototype evidence, not a local game implementation or live-provider acceptance.

Preserve private, owner-scoped careers for that verified active account. Ordinary load consumes a load credit unless unlimited loads apply; manual saves, autosaves, training advances and Refresh Saved Career do not. Failed/unknown responses must not blindly repeat a charge or mutation. An interrupted local transaction blocks affected changes until its durable local outcome is recovered. Never resend the prior action merely to learn whether it saved.

The imported web store describes 50/100 load-credit packs, unlimited career loads, reusable chairman unlocks and cash injections. These are game-entitlement references, not an instruction to embed Stripe Checkout in iOS or to hardcode prices. The Apple storefront needs validated product definitions, verified purchases, recovery for interrupted/pending transactions, restore semantics appropriate to each product type, durable receipt/entitlement handling, and explicit account association. Confirm current Apple policy during the commerce phase. Do not claim sandbox/store acceptance from this documentation update.

Embed a searchable manual derived from the complete current copied manual. For Apple publication, adapt click/shortcut references to touch plus keyboard, describe the tested orientation and interruptions, replace web Stripe guidance with the actual Apple flow, and document native Sign in with Apple, automatic activation,500 locally tracked starting load-game credits available without a purchase, one-time grant/returning-account behavior, account deletion and first ordinary load500→499 while Refresh Saved Career/manual save/autosave remain free. Keep both manual and displayed behavior in sync. Do not edit the exact imported reference copy to make these adaptations. Retain large text, reduced motion, visible focus, meaningful labels, contrast and text alternatives to colour/animation.

## 12. Completion contract

The feature is complete only when [delivery acceptance](The_Gaffer_iOS_Delivery_Plan.md) demonstrates the full career loop and close visual parity on actual Apple devices. Source copies and documentation do not prove implementation, performance, accessibility, purchases or device lifecycle behavior. New web changes after this snapshot need an explicit baseline refresh with a new manifest and reviewed overrides.
