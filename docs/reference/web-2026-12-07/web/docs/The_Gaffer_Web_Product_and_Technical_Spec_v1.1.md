# The Gaffer Web

## Retro web game product and implementation specification

**Product title:** The Gaffer Web Edition — For Football Fans Everywhere

**Document status:** Product/technical specification v1.1

**Baseline date:** 20 October 2026
**Primary target:** Self-hosted web application on a single Linux VPS  
**Source design:** *The Gaffer Next* specification v0.9 and current implementation  
**Visual reference:** Early-1990s DOS football-management interfaces, especially *One-Nil Soccer Manager*  

---

## 1. Product statement

The Gaffer Web is a single-player football-management career game delivered in a browser. It preserves the depth and long-career simulation designed for *The Gaffer Next*, while replacing the ZX Spectrum Next implementation constraints with a maintainable, self-hosted web architecture.

The game should feel like a newly discovered 1992 management game that has been made unusually pleasant to use on a modern computer. It is information-dense, keyboard-friendly, fast and colourful. It does not imitate a modern analytics dashboard, use photorealistic assets, or conceal the simulation behind glossy cards and large empty spaces.

The product is an homage, not a remake. It may borrow general interface ideas—monospaced typography, split panes, strong colours, inverse-video selections, rating bars and persistent key legends—but must use original names, code, data, layouts, copy and artwork.

### 1.1 Player promise

- Start at any playable club and build a career with no fixed retirement date.
- Make meaningful choices without excessive administration.
- Learn players through qualitative evidence rather than exposed numerical ratings.
- Experience a football world which continues around the manager.
- Complete a season quickly, but retain enough depth for 20+ memorable seasons.
- Lose a job without losing the career.
- Save safely and resume from any supported browser.

### 1.2 Product principles

1. **Dense, not cluttered.** A screen should show enough information to make a decision without several round trips.
2. **Fast by default.** Common actions take one or two inputs; animation never delays an impatient player.
3. **Numbers underneath, football language on top.** The simulation may be precise, while the UI remains qualitative.
4. **One simulation truth.** Interactive and instant matches use the same engine.
5. **Consequences create stories.** Transfers, injuries, boards, finances and ageing intersect rather than existing as isolated minigames.
6. **Retro is a system, not a filter.** Typography, layout, motion, controls and sound all support the period character.
7. **Long-career integrity.** Determinism, migrations, validation and bounded histories protect saves for years.

---

## 2. Scope

### 2.1 Launch scope

- One human manager per career.
- Email/password accounts with administrator-controlled access.
- A private save library containing only the signed-in user's careers and save slots.
- Registration approval, administrator invitations and user management.
- An initial allocation of 50 load game credits for every approved account.
- Payment-ready save-credit packages and optional chairman/cash-injection unlocks.
- 92 playable fictional clubs across four divisions.
- Lightweight National League pool beneath the playable pyramid.
- League, FA Cup and League Cup.
- Promotion, relegation and play-offs.
- Four pre-season friendlies and optional post-cup friendlies.
- Persistent players, contracts, transfers, youth, ageing and retirement.
- Team selection, formations, tactical choices and substitutions.
- Six-phase statistical match engine with a continuous full-match 2D presentation, detailed rolling action highlights and instant result.
- Club finances, board expectations and stadium development.
- Manager dismissal, unemployment, applications, approaches and career history.
- Autosave plus named manual save slots.
- Desktop and tablet layouts; usable mobile layout for administration, not the preferred match-day experience.

### 2.2 Explicitly deferred

- Multiplayer and shared online worlds.
- Real-world licensed clubs or players.
- User-generated database uploads.
- European competitions.
- A physics-authored or individually intelligent simulation of 22 footballers. The launch renderer shows all 22 players continuously, but their movement visualizes the authoritative statistical match timeline rather than creating a second match engine.
- Native mobile applications.
- Microtransactions, advertising and live-service mechanics.
- Public leaderboards until anti-cheat and privacy requirements are defined.

---

## 3. Football world

### 3.1 Divisions

| Division | Clubs | Promotion | Play-offs | Relegation |
|---|---:|---|---|---|
| Premier League | 20 | — | — | Bottom 3 |
| Championship | 24 | Top 2 | 3rd–6th, one winner | Bottom 3 |
| League One | 24 | Top 2 | 3rd–6th, one winner | Bottom 4 |
| League Two | 24 | Top 3 | 4th–7th, one winner | Bottom 2 |

The National League pool retains relegated clubs and supplies two promoted clubs each season. Its clubs need identity, squad-strength and history data but do not require full economic simulation until promoted.

### 3.2 Competitions

- The league is the board's highest priority.
- The FA Cup is a single-leg knockout competition containing playable and generated non-league clubs.
- The League Cup is a single-leg knockout competition for the 92 playable clubs.
- Drawn knockout matches use extra time and penalties; there are no replays.
- Finals use a neutral venue and create permanent club and manager honours.

### 3.3 Calendar

Time advances in dated fixture slots. A slot may contain no human fixture, one fixture, or multiple fixtures during congestion. World transfers, recovery, contracts, construction and AI results advance from calendar ticks, never from arbitrary page visits or the number of human matches.

Every new career begins with four friendlies against equal or weaker opposition. A board may later arrange a replacement friendly after early cup elimination. Friendly results affect fitness, form, confidence and injuries but not competitive records or board assessment.

---

## 4. Core game loop

```text
Review inbox and dashboard
        ↓
Inspect squad, opponent, finances and market
        ↓
Select XI, bench, formation and tactics
        ↓
Play or instantly resolve next fixture
        ↓
Read report; process injuries, form and board reaction
        ↓
Advance calendar and simulate the football world
        ↺
```

The player can leave this loop to negotiate contracts, bid for players, answer job approaches, request stadium work, review competitions or save the career.

### 4.1 Pacing targets

- New career to first meaningful choice: under 60 seconds.
- Dashboard to confirmed team: under 30 seconds for an unchanged XI.
- Instant match resolution: under 500 ms at the API level.
- Full animated match: configurable approximately 6–20 minutes, with pause, speed control and skip-to-next-action options.
- Routine week advance including the world tick: under 1 second at p95 on the production VPS.
- A season should be comfortably playable in 3–6 hours depending on match presentation choices.

---

## 5. Simulation rules

This web version inherits the reconciled gameplay rules from *The Gaffer Next* v0.9 unless this document replaces a hardware- or presentation-specific rule.

### 5.1 Players

Each player has a stable identity, club, age, natural position, natural foot, hidden adaptability, ability, potential, position-relevant attributes, form, confidence, fitness, injury and suspension state, contract, wage, value, squad role and career statistics.

Player valuation follows a base age-and-ability curve. The public qualitative rating supplies the minimum ability band used by valuation so stale or imported hidden ability cannot price an elite-rated player at the generic market floor. Excellent, Superb, Supremo and Ace assessments then receive progressively stronger scarcity premiums so elite transfer values remain proportionate to the budgets available at leading clubs; tiers below Excellent remain on the base curve.

Launch positions:

- Goalkeeper
- Left/right full-back
- Centre-back
- Sweeper
- Defensive, central and attacking midfielder
- Left/right midfielder
- Left/right winger
- Centre-forward
- Striker

The player never sees raw ability values. Skills and overall assessments use
this ordered ten-level scale, from highest to lowest:

> Ace · Supremo · Superb · Excellent · Very good · Good · Not bad · Bad · Terrible · None

These ten words are the complete canonical player-facing skill vocabulary.
Every visible skill, comparison, scouting report and accessible label uses the
appropriate word; no alternative synonym is introduced and the UI never
substitutes a number, fraction, percentage, letter grade or star count. `None`
means that the player has no effective capability in that skill, rather than
missing or unknown data. A segmented bar may reinforce the word visually, but
it is secondary, must carry the same verbal label for assistive technology and
must never be the only expression of the skill.

Visible assessments include a small stable scouting error plus restrained form and confidence modifiers. Reopening a profile must never reroll an assessment.

### 5.2 Repositioning

Any player may be assigned to any role. Effectiveness is derived from a directional conversion range, hidden adaptability and stable player variation. It is deterministic for a player/role pair and cannot be rerolled by moving the player repeatedly.

The team-selection pitch uses explicit named roles rather than selection order alone. The manager selects a pitch shirt and then assigns or swaps a player into it. Every shirt and player choice shows a word-based, colour-coded suitability of Natural, Accomplished, Competent, Makeshift or Unsuitable. The word remains visible so colour is never the sole signal. Assigned roles affect the match calculation while leaving the player's natural position unchanged.

Selecting a player from the team picker opens a compact selection dossier before changing the eleven. It shows the colour-coded overall qualitative skill, the complete named-skill bar breakdown and suitability for the currently selected shirt. A separate, explicit `Add to {position}` control confirms the assignment; browsing players never changes the lineup by itself.

An `Auto Select` control chooses the strongest available eleven for the current formation. It ranks positional suitability before qualitative overall skill for every shirt, and excludes injured, suspended or otherwise unavailable players. The selected eleven remains an editable draft.

Formation roles determine which team-strength unit receives each player's suitability-adjusted contribution. Defensive roles, including the goalkeeper, feed defence; DM, CM, AM, LM and RM feed midfield; LW, RW, CF and ST feed attack. Consequently a winger-based system deliberately shifts more contribution toward attack than a standard midfield four, while the individual player's suitability still modifies that contribution.

The UI reveals natural position and foot, then teaches suitability through coach language, match events and ratings. It never exposes the proficiency percentage.

### 5.3 Development and retirement

- Young players improve through age opportunity, potential, minutes, performance, coaching and fitness.
- Physical skills decline earlier than technique and positioning.
- Outfield players can retire from 30 and must retire at 36.
- Goalkeepers use a curve shifted two years later and must retire at 38.
- Retirement checks are deterministic for a saved simulation seed and calendar event.
- Retirements feed a controlled regeneration/youth process so the population remains stable.

### 5.4 Match engine

Regulation time contains six 15-minute simulation phases. Extra time adds two further phases. Each phase evaluates:

- Goalkeeping, defence, midfield and attack contribution.
- Ability, role suitability, foot and repositioning proficiency.
- Fitness, fatigue, form and confidence.
- Formation, mentality and tactical match-ups.
- Home advantage, score state and momentum.
- Cards, dismissals, injuries and substitutions.
- Controlled seeded randomness.

The engine produces territorial control, chance frequency, chance quality and conversion. It does not select a score directly.

#### Formation-aware tactical coherence

Team instructions are evaluated both individually and as a complete system in the selected formation. A tactic is therefore not an unconditional bonus. Contradictory instructions reduce the affected players' defensive, midfield or attacking contribution and may also reduce control or prevent a promising possession from becoming a shot. An exposed defensive system improves the opponent's chance quality.

The launch coherence model includes these interactions:

- A front three becomes isolated when the supporting lines stay back. Combining that shape with patient short passing compounds the loss of service.
- A lone central forward without wide attackers is a poor target for repeated long passes.
- Keeping the ball conflicts with a long-passing route through the team.
- A deep defensive line cannot execute a coherent full-pitch press or offside trap.
- An advancing team loses pressure and attacking support if it only defends over half the pitch, while playing safe leaves its high attacking line disconnected from a retreating defence.
- `5-3-2` and `5-4-1` are defensive shapes: a compact half-pitch low block strengthens their back five, while pushing it forward reduces attacking support and increases exposure.
- Man-to-man marking can pull a three-player back line apart.
- An advancing back three without a defensive midfielder is vulnerable in transition.

These effects are cumulative but bounded. The engine records one diagnostic tactical profile containing defence, midfield, attack, control, chance creation, defensive exposure, coherence and explanatory notes. Unit effects are applied to the selected players, while chance creation and defensive exposure affect the authoritative attempt calculation. The values are internal calibration data and are not exposed as exact ratings to the manager.

For the calibration example, a `3-4-3-standard` using stay back, keep the ball and short passes must perform materially worse than the same players in a supported, coherent front-three system over an identical seeded sample. This is an engine invariant, not a protected or scripted match result.

Launch tactics:

- Formation: the standard, diamond, winger, holding-midfielder, attacking-midfielder and centre-forward 4-4-2 variants; 4-2-3-1 and 4-2-3-1 CF; 4-3-2-1 and 4-3-2-1 CF; 4-3-3; both 3-4-3 variants; 3-5-2 and 3-5-2 CF; 4-5-1; 5-3-2; or 5-4-1.
- Mentality: defensive, balanced or attacking.
- Later expansion may restore cautious, all-out, tempo, pressing, directness, line and time-wasting after the base engine is balanced.

Interactive and instant resolution call the same pure simulation service. Interactive mode exposes the phase/event stream; instant mode consumes it without presentation and lets the assistant make required changes.

#### Full-match timeline

Before presentation begins, the authoritative match engine expands every 15-minute phase into a deterministic timeline of possessions, transitions and action points. Ordinary passages may be compressed, but the clock progresses through the entire match and the pitch always contains both complete teams.

The graphical playback interpolates continuously between deterministic action points. All outfield players shift as a compact role-aware team shape toward the ball, while the active player moves within realistic positional bounds. Goalkeepers remain anchored inside their own penalty areas, make only short goalmouth reactions to shots and saves, and never follow an ordinary action into midfield. Playback speed scales both event timing and movement duration; reduced-motion mode removes interpolation without changing the result.

The timeline contains:

- Possession changes and territorial zones.
- Build-up direction and passing chains.
- Carries, overlaps, crosses, through balls and clearances.
- Pressing, interceptions, tackles and loose-ball recoveries.
- Shots, blocks, saves, rebounds, goals and restarts.
- Fouls, advantage, cards, injuries and stoppages.
- Corners, free kicks, penalties, throw-ins and goal kicks.
- Offside decisions.
- Substitutions and tactical changes at legal decision points.
- Period boundaries, added time, extra time and shoot-outs.

Each action has a stable identifier, match-clock position, participating player IDs, pitch zones, outcome, commentary template data and presentation importance. The same seed, lineups and manager decisions must produce the same timeline and final state.

#### Presentation contract

The renderer receives the immutable resolved action stream in small buffered windows. It turns each action into paths, animation states, ball movement, camera framing, sound cues and commentary. Presentation may interpolate or embellish movement but cannot alter possession, participants, injuries, cards, score or the next authoritative action.

All 22 footballers are visible whenever the camera framing permits. Off-ball players continuously reposition according to formation, team shape, ball zone, mentality, marking responsibility, stamina and current action. These movements are deterministic visual staging: they make the match readable and coherent without running an independent physics or tactical AI simulation in the browser.

The presentation layer may shorten low-importance circulation, but it must not jump directly from major event to major event in normal full-match mode. A player watching at normal speed sees sustained play between highlights, including failed attacks and midfield contests. Faster modes increasingly compress uneventful passages.

#### Action-point detail

Important sequences become rolling highlights rather than isolated cut-scenes. A highlight begins early enough to explain how the chance arose and may include several linked actions, for example:

```text
MIDFIELD RECOVERY → DIAGONAL PASS → OVERLAP → CROSS → HEADER → SAVE → CORNER
```

The side panel updates line by line as actions occur. Commentary names the responsible players, describes the football action and reflects visible conditions such as fatigue, pressure, weather, confidence or a player operating out of position. It must not reveal hidden ratings or protected narrative flags.

Highlight importance levels:

- **Routine:** circulation, low-risk challenges and harmless clearances.
- **Promising:** entry into the final third, overload, dangerous set piece or counterattack.
- **Major:** clear chance, one-on-one, last-man tackle, injury or dismissal incident.
- **Critical:** goal, penalty, red card, decisive late save or shoot-out kick.

Players can filter routine commentary without removing the corresponding pitch movement.

#### Tactical intervention

In the current batch implementation, formation and tactics submitted with the confirmed team are authoritative for the complete generated result. The browser then plays back that immutable result. The live tactics and substitution controls persist the manager's revised shape and position the players correctly in the replay, but they cannot retroactively change actions that the server has already resolved.

The following is the target resumable-simulation behaviour. It requires the command-window/session-state work described by the full match-engine specification:

The manager can pause at any time. Changes submitted during live play are queued and become authoritative at the next legal simulation boundary, normally the next dead ball or 15-minute phase boundary. The UI clearly states when a queued instruction will take effect.

`Stop at next interval` remains available. Injuries, dismissals and unavailable goalkeepers force an immediate decision pause. A team may make no more than three substitutions in a match, and the match may contain no more than three injury events in total. Substitutions become visible on the pitch at the restart. If a managed player is injured after all three changes have been used, the manager is notified and may open tactics to reorganise the available players.

#### Playback modes

- **Full match:** sustained whole-game presentation with routine play.
- **Key actions:** compress routine play and show promising, major and critical sequences in full.
- **Critical only:** show goals and the most consequential incidents.
- **Instant result:** no intermediate rendering; uses the identical engine and assistant decisions.

Live controls include pause/play, 0.5×, 1×, 2×, 4× and maximum speed, skip current sequence, jump to next promising action, commentary detail and camera mode. Speed affects only playback time, never simulation calculations.

#### Presentation acceptance rules

- A replayed saved match timeline renders the same actions in the same order.
- The displayed scorer, assist, card, injury, substitution and clock always match the match report.
- No player teleports during a visible active sequence except after an explicit cut or restart.
- The ball always has a visible owner, is visibly in flight, or is clearly out of play.
- Team shape remains recognizable when possession changes.
- A goal sequence visibly begins before the final shot and ends with restart or period end.
- Skipping, changing speed or disabling animation cannot change final state.
- The renderer can recover from refresh by resuming at the latest authoritative action boundary.
- While full-match playback is in progress, ordinary club navigation and the save room are unavailable. The navigation area exposes only match-relevant destinations such as the live action, tactics and team/substitution controls; normal navigation returns at the final whistle.

### 5.5 Narrative outcomes

Rare protected giant-killing or run-ending outcomes may exist, but must be seeded, auditable in development builds, exceptionally rare and constrained to eligible matches. They affect result class while the ordinary engine still constructs a plausible event story. They are never disclosed in the player UI.

### 5.6 Transfers and contracts

- The global market advances once per configured calendar tick.
- Listed players are easier and usually cheaper to buy.
- Unlisted players require a premium.
- Submitted bids reserve available transfer cash.
- An accepted club bid opens a separate player-contract negotiation; it never signs the player immediately.
- The contract summary shows weekly wage, term, promised squad role, signing-on fee, agent fee and the complete up-front cost before confirmation.
- The initial promised-role selection is server-recommended from the candidate's ability relative to the managed club's existing natural-position coverage. Ace players always default to First team; other candidates default to First team, Squad player or Prospect from that comparison. The manager may override the recommendation.
- Agent fees are server-calculated and posted separately to the immutable finance ledger. Transfer, signing-on and agent fees must all be affordable before registration changes atomically.
- Identical rejected bids do not receive repeated random rolls.
- Players judge sporting level, reputation, wage, role, prospects and ambition.
- Signing far above the wage hierarchy can unsettle the squad.
- Contracts last one to five seasons and may be refused for sporting reasons regardless of wage.
- A rejected transfer or free-agent contract can be reopened explicitly. Each reopening raises the minimum wage, signing-on fee and agent-fee demands before another offer is permitted.
- Pending or rejected personal talks can be cancelled explicitly. Cancellation removes the backend negotiation record atomically and immediately releases any transfer fee reservation; it does not sign or remove the player.
- Completed negotiation records remain visible for confirmation during the current market cycle and are removed when the next cycle is processed.
- AI clubs use bounded transfer power and squad-need rules; human players never see AI resources.
- Anti-exploit rules prevent same-window resale and repeat-action rerolls.
- The active human manager controls a main squad of up to 25 players and a reserve squad, with a combined club limit of 35 players. AI-managed clubs do not expose or retain this reserve-squad distinction.
- The manager can move registered players between the main and reserve squads. Reserve players remain under contract but are unavailable for manual selection, saved lineups, substitutions and every automatic best-team calculation until returned to the main squad.
- A completed signing joins the reserve squad automatically when the main squad already contains 25 players. No signing may take the combined main and reserve population above 35.
- When the human manager is dismissed or otherwise leaves a club, every reserve player at the former club returns to its ordinary main squad before AI control resumes.

### 5.7 Club finance

The human club has a live ledger with exact integer currency units:

- Gate receipts and modest friendly income.
- Recurring wage and operating costs.
- Transfer fees, compensation and signing costs.
- Chairman investment.
- Stadium capital commitments.
- Overdraft warnings, embargoes and corrective board sales.

AI clubs use a lighter model sufficient to preserve believable transfer and squad behaviour. The interface must never imply that invisible AI transfer power is a public bank balance.

### 5.8 Board and career

Board confidence considers results against squad/stadium-derived expectation, recent form, league/cup priorities, finances, morale, youth and infrastructure. Hidden patience, ambition, wealth, loyalty and volatility make clubs behave differently.

Club reputation is always described to the player with one of these ordered
words, from highest to lowest:

> World · Continental · National · Regional · Local · Obscure · Minnow

The underlying simulation may store an integer value for progression and
comparison, but that value is never shown. Club choice, board screens,
transfers, job approaches, scouting and commentary use the reputation word.
Changes in reputation are gradual and deterministic, with the displayed word
changing only when the underlying value crosses a defined band.

Finishing 24th in League Two causes mandatory dismissal. Other dismissals are expectation-based. The manager can become unemployed, apply for named vacancies and complete a three-stage interview before appointment. Successful employed managers periodically receive deterministic unsolicited approaches which they can accept or decline. Pending interviews and approaches are surfaced by Continue, remain bounded in long careers and record their outcomes without exposing internal club identifiers.

Human season detail retains the most recent 20 completed seasons. Lifetime counters remain permanent and saturating. Manager age displays `99+` after 99 and has no gameplay effect.

### 5.9 Stadium development

Expansion is requested in 1,000-seat blocks. Approval depends on demand, finances, board character and existing commitments. Construction takes 10–15 home matches, temporarily disrupts capacity, opens at a home fixture and changes future revenue and expectations. Sensible expansion improves infrastructure reputation; vanity construction can damage both finance and career standing.

---

## 6. Information architecture

### 6.1 Primary navigation

Outside live matches, a persistent **Continue** control identifies and opens the next required decision. It prioritises unresolved incoming transfer offers, then accepted bids awaiting contract terms, then preparation for the next fixture, and finally general career progression. The label states the destination before activation. Continue is not rendered during live-match playback and becomes available only after the final whistle.

The persistent command line exposes:

`HOME` · `SQUAD` · `TEAM` · `MATCH` · `COMP` · `MARKET` · `CLUB` · `CAREER` · `SAVE`

Desktop shortcuts should be stable across screens. Suggested defaults are number keys `1–9`; screen-local actions use mnemonic letters where they do not conflict. All actions are also operable by pointer and assistive technology.

### 6.2 Screen map

| Area | Required screens |
|---|---|
| Career | New career, club choice, dashboard, inbox, vacancies, interview, approach, history |
| Squad | Squad list, player dossier, contract, registration, youth/trialists |
| Team | Formation board, player picker, tactics, opponent preview |
| Match | Preview, live match, interval decisions, substitution, report |
| Competitions | Table, fixtures, results, cup tree/round, statistics, honours |
| Market | Listed players, free agents, club browser, player search, bid, negotiations, offers |
| Club | Finance, board, objectives, stadium, records |
| System | Saves, preferences, accessibility, help, credits |

### 6.3 Dashboard

The dashboard answers five questions without scrolling on a typical laptop:

1. Who and when is the next opponent?
2. Is the team valid and are any players unavailable?
3. What demands attention now?
4. How are results, board confidence and money trending?
5. What is the single primary action?

Recommended layout: club/status header, next-fixture panel, compact league form/table, inbox, finance/board strip and a prominent `PLAY NEXT MATCH` command.

The club/status header displays the managed club's public display name returned by the career read model. This is a global interface rule: every heading, fixture, table, selector, transfer, report, notification, commentary line, accessible label and error message uses the team name, never a team or club ID. Internal database identifiers, roster indexes and generated placeholders such as `Club 22` must never appear in player-facing copy. If a display name is temporarily unavailable, the managed club uses `My Club` and any other club uses `Unknown Club` while recording a client/server diagnostic; the UI never synthesizes a name from an ID.

### 6.4 Player dossier

Use a dense two-pane view. The left pane lists the squad and keeps selection context; clicking a player opens the right-hand dossier with identity, contract, condition, statistics and a graphical breakdown of every skill type. The same player dossier and skill breakdown is available from listed-player and free-agent transfer screens. Each named skill uses the defined verbal label and a segmented bar; no numeric value, underlying rating or numbered scale is displayed or exposed through the player-facing API.

### 6.5 Team selection

Desktop uses a split view: squad on the left, formation slots in the centre, selected-player comparison on the right. Support:

- Click/tap assignment.
- Drag and drop as an enhancement, never the only method.
- Keyboard move, choose, remove and swap.
- Immediate warnings for injury, suspension, duplicates and invalid XI.
- Persistent formation and selection between matches.

### 6.6 Live match

The main canvas shows a top-down 2D pitch with all 22 players and the ball. The design recalls a colourful DOS match screen rather than a broadcast simulation: small original sprites, sharp grid-aware movement, instantly legible shirt colours and restrained camera motion. The pitch may show the whole field by default; an optional action-follow camera can crop closer while preserving a mini-pitch overview.

A persistent match header shows teams, score, competition, period and clock. The side panel combines the rolling commentary, latest action chain, substitutions/cards/injuries and compact team-condition summaries. The bottom command bar exposes pause, mentality, request-stop, playback speed, next action, commentary detail, camera and instant-result controls.

Player markers must remain distinguishable at a glance. Selected or commentary-referenced players receive a brief outline and surname tag; the screen does not display 22 permanent labels. Kit patterns or marker shapes reinforce differences without requiring a separate display mode. The ball uses a high-contrast outline and optional trail that can be disabled.

The renderer should target 60 frames per second on a normal desktop and remain usable at 30. Sprite movement can retain a deliberately stepped period cadence while interpolation keeps paths readable. Reduce detail before dropping authoritative actions: shorten idle animation, simplify crowds and disable cosmetic particles on slower devices.

Goals, saves, cards and injuries are part of the same continuous pitch presentation, not separate unrelated cut-scenes. A critical incident may briefly slow, frame or replay the decisive action after its live conclusion. Replays are clearly labelled, skippable and never advance the authoritative clock.

With reduced motion enabled, movement uses shorter transitions, no camera pan/zoom, no screen shake and no automatic replay. A text-only match view remains fully playable and receives the identical timeline, decisions and result.

---

## 7. Retro visual system

### 7.1 Reference characteristics

The period reference uses a black field, small monospaced type, electric colours, one-pixel rules, dense lists, split panes, inverse grey selection, bottom-edge key prompts and segmented horizontal ratings. The web game should preserve these characteristics while improving spacing, hierarchy and legibility.

Do not copy the original logo, screenshots, screen arrangements, player names, club names, text or graphical assets.

### 7.2 Palette

| Token | Hex | Use |
|---|---|---|
| `bg` | `#050505` | Main background |
| `panel` | `#101010` | Subtle raised region |
| `ink` | `#D8D8D0` | Normal text |
| `cyan` | `#00E5E5` | Borders, navigation, defenders/data |
| `magenta` | `#F000F0` | Dates, secondary emphasis, prompts |
| `yellow` | `#FFF23A` | Values, selection focus, warnings |
| `green` | `#35E84D` | Positive status, midfielders |
| `red` | `#FF3B30` | Attackers, danger, negative status |
| `blue` | `#335CFF` | Connectors, quiet rules |
| `select-bg` | `#B8B8B0` | Inverse-video selection |
| `select-ink` | `#050505` | Selected text |

Colour must not be the sole carrier of meaning. Pair every status with text, iconography/pattern or position abbreviation, using a fixed high-contrast palette rather than an optional palette toggle.

### 7.3 Typography

- Use a bundled, licensed pixel/terminal font for display and a system monospace fallback.
- Default base size: 16 px desktop, never below 14 px.
- Integer font sizes and whole-pixel line heights preserve crisp raster character.
- Headings use uppercase sparingly; body copy uses sentence case.
- Avoid anti-aliased bitmap scaling where possible.
- Provide a `Large text` mode that increases type without hiding core commands.

### 7.4 Layout

- Content max width: 1280 px; centre it within a black surround.
- Use a 4 px base spacing unit and 1 px rules.
- Desktop breakpoint: three panes where useful.
- Tablet: two panes with detail replacing or sliding over the secondary pane.
- Mobile: stacked panes and sticky command bar; never scale the whole interface down like an emulator viewport.
- Lists retain column headers and show an explicit horizontal treatment when necessary.

### 7.5 Components

- **Window:** thin cyan or grey border, not a shadowed card.
- **Title rule:** label interrupts the top border: `── PLAYER SKILLS ──`.
- **Selection bar:** grey background, black text, optional yellow focus bracket.
- **Segment bar:** 20 square cells; filled and empty patterns remain distinct in monochrome.
- **Key legend:** fixed or sticky bottom bar, e.g. `[ENTER] Select  [ESC] Back  [S] Squad`.
- **Dialog:** centred bordered window with one strong decision and safe escape.
- **Toast:** one-line terminal message; it never blocks interaction for routine feedback.
- **Ticker:** optional single-line results/inbox feed with no continuous motion by default.

### 7.6 Motion and sound

- Screen transitions are 80–150 ms cuts, wipes or palette flashes.
- Cursor blink is slow and can be disabled.
- No parallax, spring animation, blur or glass effects outside the match pitch.
- Match animation uses original two- to four-frame directional player cycles, readable ball arcs, compact impact frames and optional labelled replays.
- Continuous crowd/background motion is subtle and removable; gameplay information never depends on it.
- Sound uses short original chiptune/PC-speaker-inspired cues and restrained crowd loops.
- Separate toggles for music, effects and crowd; the game starts safely muted until the first user interaction permits audio.

---

## 8. Interaction and accessibility

- Full operation by keyboard, pointer or touch.
- Visible focus at all times during keyboard use.
- Standard browser back must not silently advance or corrupt the game; application navigation mirrors URL history where practical.
- Destructive actions such as releasing a player or overwriting a save require a clear confirmation.
- `Esc` closes the current modal or returns one level; it never discards an accepted match result.
- Provide remappable gameplay shortcuts and a shortcut reference overlay.
- Meet WCAG 2.2 AA for contrast, focus, labels and semantics, except where a documented decorative retro treatment is not essential to use.
- Tables use semantic table markup; visual pitch layouts have an equivalent ordered list.
- Live match events use an `aria-live="polite"` log with batching to avoid overwhelming screen readers.
- Honour `prefers-reduced-motion`; include manual animation and flashing controls.
- Never use rapid flashing.
- Autosave status and errors are expressed in text, not colour alone.

---

## 9. Web architecture

### 9.1 Recommended stack

The deployment target is an existing Linux VPS with MySQL. Use one TypeScript browser application and one PHP application rather than introducing a Node.js production service.

- **Web client:** React and TypeScript built with Vite.
- **Client state:** TanStack Query for server state and a small local store only for transient UI/playback state.
- **Pitch renderer:** PixiJS or an equivalent WebGL/Canvas 2D renderer wrapped by React; Canvas is presentation, while menus, controls and commentary remain semantic HTML.
- **Backend:** Laravel pinned in `composer.lock`, resolved for and deployed on Plesk PHP 8.4 FPM.
- **Web server:** Nginx with PHP-FPM.
- **Database:** MariaDB 10.11 using InnoDB, `utf8mb4` and strict SQL mode. Do not depend on Oracle MySQL-only behaviour.
- **Authentication:** Laravel session authentication with secure same-origin cookies; Sanctum may provide the SPA CSRF/session integration. Do not use browser-stored bearer tokens for the first-party web client.
- **Email:** Laravel mail abstraction through a configured transactional SMTP/API provider.
- **Background work:** Laravel queue workers. The database queue driver is sufficient initially; Redis can be added if measurement shows a need.
- **Scheduling:** Laravel scheduler invoked every minute by one VPS cron or systemd timer.
- **Payments:** a hosted-checkout provider integrated through a server-side adapter and verified webhooks.
- **Contracts:** an OpenAPI document generated from or checked against the PHP API, with TypeScript request/response types generated in CI.
- **PHP tests:** PHPUnit or Pest for domain, application and HTTP tests.
- **Client tests:** Vitest and Testing Library; Playwright for critical end-to-end journeys.
- **Packaging:** either Docker Compose or a conventional Nginx/PHP-FPM deployment. Use the method already operated reliably on the VPS; do not containerize MySQL merely to make the application look uniform.

Laravel is chosen for the backend because its migrations, validation, mail, queues, scheduler, authorization policies, CSRF protection and test tooling directly cover the approval, save, payment and administration workflows. The football simulation remains ordinary framework-independent PHP, so it can be tested without HTTP, Laravel models or a running database.

### 9.2 Runtime shape

```text
Browser: React + TypeScript
  ├─ Semantic application UI
  ├─ Canvas/WebGL full-match renderer
  ├─ Query cache and transient playback state
  └─ HTTPS JSON requests with session cookie + CSRF token
                         │
Nginx                    │
  ├─ TLS and security headers
  ├─ Serves versioned Vite assets
  ├─ Routes /api and application entry to PHP-FPM
  └─ Request-size and coarse rate limits
                         │
Laravel / PHP-FPM
  ├─ Authentication, approval and authorization policies
  ├─ Request validation and command handlers
  ├─ Pure deterministic PHP domain engine
  ├─ Save, credit, entitlement and payment transactions
  ├─ Administration API and server-rendered/admin SPA shell
  └─ Mail, queue and scheduled-job adapters
                         │
MySQL / InnoDB
  ├─ Users, sessions and approval state
  ├─ Career metadata and immutable snapshots
  ├─ Credit ledger, orders and entitlements
  └─ Audit, queue and scheduler coordination records

Worker processes
  ├─ Laravel queue worker under systemd or Supervisor
  └─ One cron/systemd invocation of schedule:run each minute
```

The server is authoritative for career mutations. The browser may preview selection changes, filters and animations, but cannot author match outcomes, money, transfers or calendar state.

### 9.2.1 Application boundaries

Use a modular monolith. One deployable PHP application owns the API, administrator system, background jobs and domain engine. One deployable static client owns the player interface and match presentation. Avoid microservices, a separate Node server and duplicated simulation code.

The PHP application is divided into four layers:

1. **Domain:** immutable/value objects, entities, deterministic services, commands, events and seeded random-number generator. No Eloquent, facades, HTTP, mail, queues or system clock.
2. **Application:** use cases such as `CreateCareer`, `SaveCareer`, `PlayMatch`, `ApproveRegistration`, `PurchaseCredits` and `RedeemChairman`. This layer defines transaction boundaries and authorization requirements.
3. **Infrastructure:** Eloquent repositories, MySQL transactions, mail, payment provider, queue, clock and compression implementations.
4. **Interface:** HTTP controllers, form requests, API resources, CLI commands and administrator screens.

Controllers remain thin: authenticate, validate, call one application command and map its result to an API response. Business rules do not live in controllers, Eloquent models, React components or SQL triggers.

### 9.2.2 Front-end implementation

The React application is organized by product feature rather than by generic component type:

```text
frontend/src/
  app/                 routing, providers, error boundaries
  api/                 generated API types and a small fetch client
  features/
    auth/               login, registration, verification
    library/            careers, autosaves, manual saves and credits
    squad/              squad and player dossier
    team/               selection, formation and tactics
    match/              playback controller, pitch, commentary, decisions
    market/             search, bids, contracts and offers
    competitions/       tables, fixtures, cups and history
    club/               finance, board and stadium
    admin/              approval, users, credits, orders and audit
  ui-retro/             tokens and accessible primitives
```

React owns navigation and controls but should not redraw the pitch 60 times per second. The match feature gives an immutable timeline window to the renderer, which maintains sprite interpolation in Canvas/WebGL and emits only coarse playback state back to React. Commentary, tactical buttons, tables and dialogs remain DOM elements for accessibility.

TanStack Query caches read models and invalidates them after successful commands. It is not an offline authority. Do not use optimistic updates for money, credits, match outcomes, transfers or saves; show a pending state and accept only the server response. Optimistic UI is limited to reversible presentation choices such as list filters or an unsubmitted formation draft.

### 9.2.3 PHP implementation

Suggested PHP namespace layout:

```text
app/
  Domain/
    World/
    Match/
    Market/
    Career/
    Finance/
    Development/
    Identity/
    Commerce/
    Shared/Random/
  Application/
    Commands/
    Queries/
    DTO/
  Infrastructure/
    Persistence/MySql/
    Mail/
    Payments/
    Queue/
  Http/
    Controllers/Api/
    Requests/
    Resources/
    Middleware/
```

Use PHP enums for closed states, readonly value objects for identifiers/money/season/week, and integers for currency and simulation maths. No floating-point value is persisted for money, probabilities or player attributes. Probabilities use integer basis points. All dates are stored in UTC; the football calendar uses explicit in-game values and never derives from wall-clock time.

Eloquent is suitable for account, order and metadata records. Career simulation state should be reconstituted through a repository and domain mapper rather than exposing a large graph of active-record models to the engine.

### 9.2.4 Request lifecycle and concurrency

A state-changing career request follows this path:

1. Authenticate the session and verify the account is active.
2. Authorize ownership and the specific command.
3. Validate the request and required idempotency key.
4. Begin a MySQL transaction.
5. Lock the career head row with `SELECT ... FOR UPDATE` and compare the expected version.
6. Load and verify the current snapshot.
7. Run one deterministic application/domain command.
8. Write an immutable new snapshot and associated ledger/events.
9. Advance the career head/version and store the idempotent response.
10. Commit, then dispatch non-critical mail/analytics work after commit.

Only one mutation can advance a career at a time. A stale browser receives HTTP `409 Conflict` with the current career version and must refresh its read model. Idempotency records are scoped by user, route and key so retries cannot duplicate saves, purchases, match completion or chairman cash.

Long-running world simulation should first be profiled inside the synchronous request. If it cannot meet the latency target, move only the command execution to a queued job with a visible operation ID and polling endpoint. Do not make ordinary navigation dependent on a queue.

### 9.2.5 Repository and build layout

Keep the web implementation visibly separate from the Spectrum Next sources:

```text
thegafferweb/
  web/
    backend/                   Laravel/PHP application
    frontend/                  React/TypeScript/Vite application
    contracts/                 OpenAPI source and generated-contract config
    deploy/                    Nginx, systemd/worker and deployment examples
    docs/
      The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md
```

Composer and npm remain independent build systems. CI installs locked dependencies, runs PHP static analysis and tests, generates/checks TypeScript API types, runs client tests, builds versioned static assets and runs Playwright against a disposable MySQL test database.

### 9.3 Domain packages

- `domain-world`: clubs, divisions, calendar and competition rules.
- `domain-match`: lineup validation, strength, phase engine and events.
- `match-timeline`: deterministic expansion of phase results into possessions, action chains and legal decision boundaries.
- `match-presenter`: browser-only mapping of immutable actions to formations, sprite paths, ball paths, camera, commentary and audio.
- `domain-market`: bids, offers, contracts and AI transfer tick.
- `domain-career`: board, jobs, reputation and history.
- `domain-finance`: ledger, budgets, overdraft and stadium.
- `domain-development`: ageing, development, youth and retirement.
- `save-schema`: versioned serialized state and migrations.
- `ui-retro`: tokens, primitives and accessible components.

Domain packages must not import React, HTTP, SQL or system time. Each state-changing command receives explicit state, command input, calendar time and deterministic RNG state, then returns new state plus domain events.

`match-presenter` is explicitly non-authoritative. It may depend on browser rendering libraries but cannot be imported by the simulation packages. Timeline fixtures are shared between the simulation and renderer tests so presentation drift is detected without allowing visual code to determine results.

### 9.4 Determinism

Each career stores:

- Game-data version.
- Save-schema version.
- Base seed.
- Current RNG state or deterministic stream counters.
- Calendar tick identifier.
- Optimistic concurrency version.

Development tools can replay a command log from a known snapshot. Production need not retain every lifetime command indefinitely, but should keep enough recent audit data to diagnose corrupted or disputed saves.

### 9.5 Persistence model

Recommended launch model: keep queryable ownership, commerce and career-summary data in ordinary normalized MySQL tables, while storing each complete immutable career snapshot as a canonical JSON document compressed by the application into a `LONGBLOB`. Store the uncompressed byte length, compression algorithm, schema version and SHA-256 checksum beside the blob. This avoids treating thousands of simulation fields as an active-record graph, keeps load/save atomic and prevents dependence on PostgreSQL-specific JSONB behaviour.

Canonical JSON uses stable key ordering and defined integer/string encodings before checksumming. PHP decodes a validated snapshot into typed domain state; neither SQL queries nor client code mutates fields inside the blob. Fields needed for the save library or administration—owner, club, season, week, balance summary, last played and schema version—are copied into indexed relational columns when the snapshot is committed.

Minimum tables:

- `users` — email identity, password hash, access state, approval/invitation metadata and role.
- `sessions` — revocable hashed session tokens.
- `credit_wallets` — current save-credit balance and unlimited-save entitlement.
- `credit_ledger` — immutable grants, purchases, consumption, refunds and administrator adjustments.
- `products` — versioned save-credit and chairman product definitions.
- `orders` — provider references, amount, currency and payment state.
- `entitlements` — purchased chairman unlocks and their redemption state.
- `careers` — owner, name, created/updated time, current club/week/season, schema version.
- `career_snapshots` — immutable compressed state, generation, checksum, created time.
- `career_heads` — current and previous valid snapshot references.
- `career_events` — bounded recent command/event audit.
- `game_data_versions` — immutable database manifest and checksum.

Writes use a transaction and optimistic concurrency token. Retain the newest valid snapshot and at least one previous generation. Validate checksum and schema before switching the head pointer.

All tables use InnoDB foreign keys and `utf8mb4`. Monetary columns are signed `BIGINT` minor units; IDs are opaque ULIDs or UUIDs represented consistently throughout the application; enum-like states are constrained in PHP and, where practical, by database checks. Unique constraints enforce email identity, payment-provider event IDs, order references, ledger fulfilment references and `(user_id, idempotency_key, command_type)`.

Migration files are the only supported way to change the schema. Production deploys run `php artisan migrate --force` once from the release process after a verified backup and before new workers are started. Destructive or long-running table changes use an expand/migrate/contract sequence compatible with rollback.

### 9.6 Saves

- Autosave after every accepted state-changing command and completed match. Saving never consumes load game credits.
- Debounce non-critical preference saves, never domain saves.
- Up to five named manual slots per account at launch.
- Creating or overwriting a named manual save consumes one save credit. Loading, deleting, recovering or automatically saving consumes none.
- A new approved account receives 50 load game credits exactly once.
- Unlimited-save accounts bypass credit consumption but still create ledger entries for audit and support.
- Credit deduction and snapshot creation occur in one database transaction. A failed save never consumes a credit; a successful retry using the same idempotency key never consumes a second credit.
- When the balance is zero, autosave and recovery continue normally; only a new manual-save operation is blocked.
- Export/import a signed or checksummed save file as a later enhancement.
- A failed new snapshot leaves the previous generation loadable.
- Migrations are forward-only, versioned and tested against fixture saves.
- Display last successful save time and an explicit retry action on failure.

### 9.7 Accounts, registration and approval

Login uses email address and password. Anonymous play is not part of the controlled-access release.

Account states are:

- `pending_email` — registration submitted but email not yet verified.
- `pending_approval` — email verified; awaiting administrator decision.
- `active` — permitted to log in and play.
- `suspended` — login and gameplay blocked without deleting saves or purchases.
- `rejected` — registration refused; no player access.

The public registration form collects email address and password, verifies email ownership, then creates a pending request. Verification does not grant access. An administrator must approve the request before login is enabled. Approval atomically activates the account and grants the initial 50-save-credit allocation once.

An administrator can also add a user by email. The system sends a single-use, expiring invitation link through which the recipient sets a password and verifies ownership. The invited account may be created as pre-approved or may enter the normal approval queue, selected explicitly by the administrator.

Email addresses are normalized for lookup and uniqueness while preserving the user's entered form for display. Passwords are hashed with Argon2id. Email verification, invitation and password-reset tokens are random, single-use, short-lived and stored only as hashes. Login, registration, reset and verification endpoints are rate-limited.

Every career, snapshot, order, entitlement and credit ledger entry has an owner. All queries and mutations enforce ownership on the server; identifiers alone never grant access. The user's save library shows their careers, named manual saves, latest autosave, last-played time and current credit balance. Administrators may view operational account/save metadata but should not enter or alter a player's career state through ordinary administration tools.

### 9.8 Administration system

The backend includes a protected administrator interface with a separate authorization role. It supports:

- Review, approve or reject pending registrations.
- Invite/add a user by email and resend or revoke an unused invitation.
- Search users by email and inspect account state.
- Suspend/reactivate access without deleting user data.
- Trigger password-reset email; administrators never see or set an existing password.
- Inspect the save-credit balance and immutable credit history.
- Grant or deduct credits with a mandatory reason and administrator audit entry.
- View orders, payment-provider status, refunds and chairman entitlements.
- Reconcile a payment webhook safely without manually editing purchase records.
- View save metadata and storage/backup health.
- Export an audit log for support and security investigation.

High-risk administrator actions require confirmation. Every administrative mutation records actor, target, time, reason and request ID. The first administrator is created through a one-time deployment command, not public registration. Administrator accounts should support stronger session expiry and be ready for passkey or TOTP MFA before any broad public launch.

### 9.9 Save-credit products

The product catalogue contains:

| Product | Price | Account effect |
|---|---:|---|
| 50 career loads | £1.49 | Add 50 load game credits |
| 100 career loads | £2.49 | Add 100 load game credits |
| Unlimited save games | £19.99 | Grant a permanent unlimited-manual-save entitlement |

Launch checkout uses GBP and the prices above. A completed purchase appends an immutable positive ledger entry. The displayed balance is derived from or reconciled against the ledger rather than trusted as an independently editable number.

The unlimited entitlement applies to the purchasing account and all of its careers. It does not remove save-slot limits or permit abusive request rates. If unlimited access is ever sold as a subscription rather than a permanent unlock, that must be introduced as a new clearly named product with explicit expiry behaviour; the launch wording above means permanent account entitlement.

### 9.10 Chairman unlock products

Four optional chairman packages are planned:

| Chairman | Cash injection | Price |
|---|---:|---:|
| Local car dealer | £1,000,000 | £1.49 |
| Lottery winner | £5,000,000 | £2.49 |
| Fat cat | £100,000,000 | £9.99 |
| Billionaire | £1,000,000,000 | £19.99 |

The specification refers to these as four tiers because four distinct packages are listed.

A successful purchase permanently unlocks that chairman tier for the account. The player explicitly chooses an eligible career when installing an unlocked chairman. Installation replaces the current chairman presentation, applies the tier's cash injection to that career's exact finance ledger and records a permanent career-history event atomically. An idempotency key prevents the same installation command from applying cash twice.

The checkout screen must state the chairman identity, exact in-game cash amount, real-money price and reusable account-unlock nature before payment. A purchase must never silently select a career or apply an injection. The game UI clearly labels these as optional paid unlocks and does not disguise them as ordinary simulated board investment.

An unlocked chairman may be installed in multiple careers. Reapplying the same chairman to the same career does not repeatedly grant cash unless a future, explicitly documented reset rule permits it. Installation is not permitted while a match or season-settlement transaction is in progress.

### 9.11 Payments and fulfilment

Use Stripe-hosted Checkout. The application never receives or stores raw card numbers, security codes or bank credentials.

- The server creates an order with a fixed internal product ID and server-side price; it never trusts a client-supplied amount.
- The payment provider returns the user to a neutral `processing` page. The browser redirect alone never grants goods.
- A verified, signed webhook changes the order state and fulfils credits or entitlements.
- Webhook event IDs and order/provider references are unique and idempotent.
- Fulfilment, ledger entry and order completion occur transactionally.
- Refunds and chargebacks create reversing ledger/entitlement events; they do not erase audit history.
- If already-spent consumable credits are refunded, the account may have a negative purchasable-credit balance while autosaves remain available; administrator review rules must be documented.
- Product price/version, currency, tax-relevant amount and provider IDs are retained with the order.
- Receipts, terms, refund policy, privacy notice and applicable consumer/tax obligations must be configured before payments are enabled.

Payments should remain behind a feature flag until provider sandbox tests, webhook replay tests, refund handling and operational reconciliation all pass.

### 9.12 API style

Prefer command endpoints over unrestricted entity CRUD:

- `POST /api/careers`
- `GET /api/careers/:id/view/dashboard`
- `POST /api/careers/:id/commands/select-team`
- `POST /api/careers/:id/commands/submit-bid`
- `POST /api/careers/:id/commands/play-match`
- `POST /api/careers/:id/commands/advance-calendar`
- `POST /api/careers/:id/commands/request-stadium-expansion`
- `POST /api/careers/:id/manual-saves`
- `POST /api/careers/:id/restore/:snapshotId`
- `GET /api/me/library`
- `GET /api/me/credits`
- `POST /api/auth/register`
- `POST /api/auth/login`
- `POST /api/auth/verify-email`
- `POST /api/auth/request-password-reset`
- `POST /api/orders/checkout`
- `POST /api/entitlements/:id/redeem`
- `POST /api/payment-webhooks/:provider`
- `GET /api/admin/registrations`
- `POST /api/admin/registrations/:id/approve`
- `POST /api/admin/invitations`
- `POST /api/admin/users/:id/credit-adjustments`

Every mutating request includes the expected career version and an idempotency key. Conflicts return the current version and never partially apply a command.

Player-facing career read models include both `managedClubId` and `managedClubDisplayName`. The opaque ID exists only for internal identity and non-visible command payloads. Browser routes use a stable readable club slug where a club-specific route is necessary; they do not expose the database ID. All rendered content uses the display name. A shared club-name formatter is mandatory for headings, fixtures, tables, selectors, transfers, reports, notifications, commentary, accessibility text and errors; it falls back to `My Club` for the managed club or `Unknown Club` for another club, never an ID or `Club {id}`.

### 9.13 Security and operations

- HTTPS only; secure, HTTP-only, SameSite cookies.
- CSRF tokens on mutations; strict origin checks.
- Content Security Policy without inline script exemptions.
- Rate limits on authentication and expensive simulation commands.
- Require email verification before approval and invalidate all sessions after password reset or account suspension.
- Use generic login/reset responses so callers cannot enumerate registered email addresses.
- Separate player and administrator authorization policies; never rely on hidden navigation for protection.
- Verify payment webhook signatures against the raw request body and protect webhook secrets outside the database and repository.
- Server-side authorization on every career read and mutation.
- Input schemas with explicit maximum lengths and numeric bounds.
- No save-state or RNG internals exposed unnecessarily to the client.
- Daily encrypted database backup plus periodic off-VPS copy.
- Automated restore drill before launch and quarterly thereafter.
- Structured logs with request IDs; never log passwords, cookies or complete saves.
- Health, readiness, disk-space and backup-age monitoring.
- Database migrations run as a controlled deployment step, not concurrently from every container.

### 9.14 VPS baseline

For a private or small invitation-only deployment:

- Production URL: `https://thegafferfootballgame.co.uk/game/`.
- Public filesystem path: `/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs/game/`.
- The Vite build, client router, API client, authentication redirects and generated links use `/game/` as their production base path.
- Only Laravel's public entry point and built public assets may be exposed beneath `httpdocs/game`; environment files, application source, logs, private storage and backups remain outside the public document tree wherever the hosting layout permits.
- 2 vCPU, 2–4 GB RAM and 20+ GB SSD are ample initial targets.
- Debian/Ubuntu LTS.
- Existing MariaDB service with a new dedicated database/user, least-privilege grants, InnoDB, `utf8mb4`, an explicitly selected Unicode collation, strict transactional SQL mode and automated backups. Existing Plesk, WordPress and system databases are out of scope.
- Nginx serving the Vite build and forwarding PHP routes to a dedicated PHP-FPM pool.
- One queue worker service managed by systemd or Supervisor, with restart limits and graceful deployment restart.
- One cron entry or systemd timer invoking Laravel's scheduler once per minute.
- Firewall permits only SSH, HTTP and HTTPS; SSH uses keys and no root login.
- TLS through the VPS's existing certificate process; Nginx redirects HTTP to HTTPS.
- Environment secrets stored outside the repository with restrictive filesystem permissions.
- Release directories plus an atomic `current` symlink, or an equivalent proven deployment method, so application code can roll back without restoring the database.
- Composer installs production dependencies from the lock file with optimized autoloading; npm builds static assets in CI or on a build host rather than on the live request path.
- PHP OPcache enabled; upload/body, execution-time and memory limits set deliberately rather than inherited blindly.
- Deploy sequence: maintenance gate for incompatible migrations, backup, code release, Composer install, migration, asset switch, PHP-FPM reload, queue restart, health check, then remove the gate.

---

## 10. Data and content pipeline

- Ship only fictional clubs and players.
- Keep human-editable source data in version-controlled JSON or CSV.
- Validate unique IDs, squads, positional coverage, division sizes, dates and value ranges during the build.
- Compile immutable game-data bundles with a semantic version and checksum.
- A career remains bound to its original data version unless an explicit migration exists.
- Names and club identities must be original and screened for accidental real-world duplication before release.
- UI strings should be externalized for editing and future localization even if launch is English-only.

---

## 11. Test and acceptance strategy

### 11.1 Domain tests

- Fixed-seed golden tests for match, market, development and season settlement.
- Property tests for conservation of players, money/resource bounds and table integrity.
- Repeated identical commands cannot reroll rejected bids or positional proficiency.
- Instant and interactive modes produce identical final state from the same seed and decisions.
- Full-match, key-actions, critical-only and instant modes produce identical final state from the same seed and manager decisions.
- Every timeline action references valid on-pitch participants and obeys possession, substitution, dismissal and period boundaries.
- A calendar tick cannot process twice.
- Saturating counters never wrap.
- Registration limits and team validity always hold at the point of match start.

### 11.2 Long-run simulations

Automated 20-, 50-, 100- and 200-season careers must verify:

- Stable player population and positional supply.
- No runaway wages, values, cash or AI transfer power.
- Plausible competitive turnover without uniform randomness.
- Bounded save size and load time.
- No dead calendar, cup or job-market states.
- Promotion/relegation and National League exchange remain valid.

### 11.3 Web acceptance

- Register → verify email → remain blocked pending approval → administrator approves → receive exactly 50 credits → log in.
- Administrator invites an email → recipient sets a password → account becomes active according to the selected approval mode.
- User A cannot list, load, mutate or infer User B's careers, snapshots, orders or entitlements.
- New career → select team → play first friendly → save → reload.
- Watch a complete match with all 22 players represented; pause, queue tactics, substitute, alter speed and skip highlights without changing authoritative events.
- Refresh during a live match and resume from a valid action boundary without duplicating an event or result.
- Match report scorer, assist, cards, injuries, substitutions and times reconcile exactly with the rendered timeline and commentary.
- Manual save decrements one credit exactly once; autosave, load, recovery and failed saves decrement none.
- A 50-credit purchase grants exactly 50 credits after one verified webhook even if the webhook is replayed.
- Unlimited-save purchase enables manual saves without balance deduction across all owned careers.
- Chairman purchase → explicit career selection → one redemption → exact cash injection and career-history event; repeated redemption is rejected.
- Payment cancellation, failure, refund and chargeback leave an auditable, internally consistent account state.
- Transfer list → bid → negotiate → sign → register → select.
- Receive offer → sell player → ledger and squad update atomically.
- Dismissal → unemployment → application → appointment.
- Stadium request → construction → opening → economic change.
- Keyboard-only completion of every critical flow.
- Screen-reader smoke tests for tables, dialogs, player dossier and match log.
- Responsive checks at 390×844, 768×1024, 1366×768 and 1920×1080.
- Recovery from a deliberately corrupted newest snapshot.

### 11.4 Launch quality gates

- No known data-loss defect.
- p95 API command latency under 1 second outside backup/migration windows.
- Initial JavaScript payload budget agreed and enforced in CI.
- Zero critical/high security findings in dependency and application review.
- Successful backup restore into a clean environment.
- Administrator approval, invitation, suspension and audit-log journeys pass production-like tests.
- Payment-provider sandbox checkout, signed webhooks, replay protection, refund and reconciliation all pass before commerce is enabled.
- At least three complete deterministic 20-season runs.
- No inaccessible critical-path action.

---

## 12. Delivery plan

### Phase 0 — Extraction and foundations

- Extract current game rules into technology-neutral fixtures and golden cases.
- Freeze game-data identifiers and seed rules.
- Scaffold monorepo, CI, database, migration and container deployment.
- Implement account ownership, email delivery abstraction and initial administrator bootstrap.
- Build the retro design tokens and core accessible components.

**Exit:** a browser shell loads from the VPS; a shared deterministic test runs identically in local and CI environments.

### Phase 1 — Vertical slice

- New career and club choice.
- Dashboard, squad, player dossier and team selection.
- Four friendlies.
- Six-phase match engine, full-match timeline, first continuous 22-player pitch renderer, instant result and report.
- Autosave and recovery.
- Email/password login, registration approval, invitations and the per-user save library.
- Credit wallet/ledger with the one-time 50-credit approval grant and manual-save consumption.

**Exit:** an approved player can log in, see only their saves, start and select a side, complete four friendlies, close the browser and resume safely; credit use is correct and auditable.

### Phase 2 — Complete season

- League schedule/table, calendar and AI results.
- Cups, extra time, penalties and play-offs.
- Promotion, relegation and settlement.
- Competition browsing and history.

**Exit:** one full valid season can be completed and rolled over.

### Phase 3 — Squad economy

- Contracts, listings, bids, negotiations, offers and AI market.
- Finance ledger, wages, overdraft and chairman controls.
- Registration and anti-exploit rules.

**Exit:** transfer and finance invariants pass deterministic and long-run tests.

### Phase 4 — Living career

- Development, ageing, youth, retirement and regeneration.
- Board expectations, dismissal, unemployment and manager movement.
- Stadium expansion and reputation.

**Exit:** three stable 20-season careers and one stable 100-season career.

### Phase 5 — Presentation and release

- Complete original 22-player sprite set, continuous pitch staging, detailed action chains, commentary, replays, sound and music.
- Responsive/mobile administration pass.
- Accessibility audit and performance tuning.
- Backup/restore drill, security review, operational documentation and release packaging.
- Hosted payment checkout, save-credit products, chairman entitlements, webhook fulfilment, refunds and administrator reconciliation.

**Exit:** all launch quality gates pass on the intended VPS.

---

## 13. MVP cut line

If scope must contract, preserve in this order:

1. Deterministic match/season loop and safe saves.
2. Squad, team selection and qualitative player knowledge.
3. League/cups and career continuity.
4. Contracts and transfers.
5. Development, ageing and youth.
6. Board/jobs and finance.
7. Stadium development.
8. Animated highlights and extended tactical controls.

Do not cut save recovery, validation, accessibility or the single-engine rule to protect presentation scope.

---

## 14. Decisions still required

1. **Invited-user activation:** decide whether an administrator invitation activates immediately after password setup or enters the normal approval queue.
2. **Commerce geography and tax language:** confirm intended sales territories and professional tax advice before enabling live checkout. Prices are consumer totals; the interface must not claim a VAT component unless the operator is VAT registered and entitled to do so.
3. **Rules baseline completion:** continue closing documented gaps between the implemented web rules and the complete design rules.
4. **Extended tactics:** decide whether additional tempo, pressing, directness, defensive-line and time-wasting controls belong in the first public release.
5. **Youth under-18 transfer rule:** retain club-bound prospects or introduce a regulated youth market.
6. **Save portability:** launch feature or post-launch enhancement.
7. **Visual identity:** commission an original wordmark and icon set for the confirmed product title.

---

## 15. Definition of success

The first release succeeds when a new player can understand the interface without reading a manual, an experienced player can operate it predominantly from the keyboard, a season never feels administratively heavy, long careers remain technically safe, and screenshots are instantly recognizable as a confident early-1990s football manager rather than a modern dashboard wearing a pixel font.

The lasting measure is not the number of systems shipped. It is whether the player remembers the ageing striker who adapted to a new role, the bargain trialist who became captain, the board that sacked them after a cup win, and the small club whose new stand finally opened on promotion day.

---

## 16. Version 1.1 consolidated rules baseline

This section records product decisions made during implementation after v1.0. It is authoritative where it is more specific than an earlier section. Hidden easter eggs and protected outcome triggers are intentionally omitted from player-facing documentation and descriptive copy.

### 16.1 Identity, access and administration

- Login uses email address and password.
- A user may register, but cannot use the game until an administrator approves the account.
- Administrators can invite or create a user by email, approve or reject registrations, suspend/reactivate accounts, edit user details and initiate or set a replacement password through the supported administrative flow.
- The back office does not depend on JavaScript confirmation dialogs. Destructive operations use explicit application controls and server-side authorization.
- Each user sees only their own careers, manual saves, wallet, orders and entitlements.
- The save library permits the owner to delete a career. Deletion requires an explicit in-application confirmation and never exposes another user's identifiers.

### 16.2 Saves, credits, chairman unlocks and payments

- Every newly approved account receives 50 load game credits exactly once.
- Autosaves, recovery writes, loads and failed manual saves consume no credit. A successful manual save consumes one credit unless unlimited saving is active.
- Load packages are 50 credits for £1.49, 100 credits for £2.49 and unlimited career loads for £19.99.
- Chairman unlocks are reusable account entitlements. The tiers are Local Car Dealer (£1 million injection, £1.49), Lottery Winner (£5 million, £2.49), Fat Cat (£100 million, £9.99) and Billionaire (£1 billion, £19.99).
- Checkout uses Stripe, GBP and the configured Stripe account. Prices are final consumer prices. The operator's policy is no discretionary refunds and use as-is, subject to non-waivable consumer law and payment-provider obligations.
- Purchase fulfilment is server-authoritative, idempotent and driven by verified Stripe webhook data. Client return URLs never grant credits or entitlements by themselves.

### 16.3 Public vocabulary and presentation

- The product/browser title is **The Gaffer Web Edition — For Football Fans Everywhere**.
- Player skill words, highest to lowest, are Ace, Supremo, Superb, Excellent, Very good, Good, Not bad, Bad, Terrible and None. Raw skill numbers are never shown.
- Club reputation words are Worldwide, Continental, National, Regional, Local, Obscure and Minnow. Internal club/team IDs are never shown; every player-facing reference uses the club name.
- Position shorthand is GK, RB, LB, CB, DM, CM, AM, RM, LM, RW, LW, CF and ST.
- Squad and team-selection views show age, transfer value, fitness, confidence and qualitative skill where the available space permits. Detailed panes show the full graphical skill breakdown.
- Confidence is always accompanied by text and uses a dark-green (positive), amber (steady or caution) and dark-red (low) visual scale. Formation tiles show the compact confidence value without a redundant `CONF` prefix.
- The desktop viewport is deliberately wide and information-dense. Team selection uses three columns with independently scrollable player content; shared selectors must not alter the main menu styling.

### 16.4 New career and opening resources

- New Career first offers Quick Start or Choose Club.
- Quick Start deterministically selects a Premier League club for the manager. Choose Club asks for a league and then a named club, displaying its reputation before confirmation.
- Opening transfer funds vary by division, club reputation and relative standing. A lower League Two club should have roughly £200,000 available, rising through the pyramid to approximately £25–30 million for leading Premier League clubs.
- A career begins at Season 1, Week 1. The active match, newspaper, finance and assistant screens retain the week being played; the office advances to the next week only after the post-match sequence.

### 16.5 Squad ordering, filtering and contracts

- Squad and player-picking lists sort by GK, RB, LB, CB, DM, CM, AM, RM, LM, RW, LW, CF, ST, then use a stable name tie-breaker.
- Squad filters work by broad position type and exact position. `Defence` is the public broad label, not `Back`.
- `P` marks a selected starter and `S` marks a selected substitute.
- Contract lists show position shorthand, age, value and expiry, and use the canonical position ordering.
- Contract wage, term, signing fee and agent fee controls use sliders with accessible numeric output and keyboard operation.

### 16.6 Team selection and positional rules

- The pitch is vertical: goalkeeper at the bottom and attack at the top. Every tile displays its role shorthand.
- Supported formations are the standard, diamond, winger, holding-midfielder, attacking-midfielder and centre-forward 4-4-2 variants; 4-2-3-1 and 4-2-3-1 CF; 4-3-2-1 and 4-3-2-1 CF; 4-3-3; both 3-4-3 variants; 3-5-2 and 3-5-2 CF; 4-5-1; 5-3-2; and 5-4-1.
- In every 4-4-2 variant and in 3-5-2, either a natural ST or CF can occupy either front-two role naturally.
- AM and DM can operate at CM with reduced effectiveness. CM can operate at AM or DM with reduced effectiveness. Adaptability is deterministic per player/role and influenced by the relevant skill profile plus stable player variation.
- Clicking a formation slot selects that role and moves/highlights the best-matching available player in the ordered picker. Clicking a player opens the dossier; assignment requires the explicit add-to-position control.
- Suitability is visible and colour-coded as Natural, Accomplished, Competent, Makeshift or Unsuitable.
- Auto Select fills each position using fitness first, natural suitability second and skill third. Equal-fitness candidates therefore favour the better positional fit, then the more skilful player.
- Auto Select fills exactly five bench places with positional cover, prioritising goalkeeper coverage and a useful balance centred on CB, CM and wide midfield roles.
- A starter cannot also occupy a bench place. Only the five named substitutes may enter during a match.
- The minimum valid XI is eleven eligible, unique starters. A natural goalkeeper may only occupy the GK slot. Other severe positional mismatches and selecting no bench players produce assistant advice but do not invalidate an otherwise complete XI.
- Player names must wrap, shrink or truncate safely within formation tiles without obscuring role, suitability, fitness or confidence.
- The selected-player information pane sits to the right of the player list. Fitness is shown consistently on both list rows and formation tiles using a bordered visual indicator without repetitive `Fit/Good` wording.
- Assistant selection advice warns about low fitness, injury risk, low confidence and widespread over-confidence.

### 16.7 Fitness, injuries, form and confidence

- Playing reduces fitness proportionally to involvement and match events. Resting for a fixture restores fitness unless the player is injured. Injured players recover according to their injury duration rather than ordinary rest recovery.
- A player's confidence moves after every result. Wins always improve confidence, losses reduce it and draws cause only modest movement. An unexpected major win can abruptly end a bad-confidence run.
- Strong runs can lift effective performance by approximately one qualitative band. Low confidence suppresses performance below nominal skill.
- Excessive collective confidence becomes complacency rather than an unlimited bonus. A fully over-confident XI receives a performance penalty and is more vulnerable to an upset.
- The assistant report considers the latest result as well as the current level: after a win it describes fragile confidence as recovering, never as continuing to fall.
- Confidence feeds observed player assessment and team strength, is stable within the saved state and never rerolls when a screen is reopened.
- At season rollover, every retained player's fitness is deterministically rerolled across a broad pre-season range. Some players may return severely unfit and require matches to regain readiness; others may report close to match fitness.
- Player confidence is also deterministically reset to a varied moderate range at season rollover, providing a new dressing-room baseline rather than carrying the previous campaign's highs, lows or complacency into the new season.
- The qualitative skill assessment is recalculated immediately after the confidence reset so saved state, player-facing descriptions and team-strength calculations remain consistent.

### 16.8 Match-day flow and navigation

- Continue routes to the next unresolved decision: incoming offer, contract negotiation, team preparation or next fixture. On Pick Team, Continue starts the same valid match flow as Play Match.
- The pre-match page is presented as a newspaper-style big-match preview. It shows qualitative team ratings, UK fractional win/draw/away odds and generated reporting on form, board approval, supporter mood and expected outcome.
- Once the match is committed, a confirmed-teamsheet stage presents both club names, the competition and its round/stage or league week, plus both starting elevens side by side with player name, assigned position shorthand and qualitative rating. Playback begins only when the manager selects Start Match.
- During playback all ordinary club navigation is locked. Only live match, tactics and team/substitutions are available. Opening tactics or substitutions pauses playback; returning resumes it when appropriate.
- The match viewer is always shown for a played interactive fixture and may not be skipped accidentally by state changes or instant completion.
- Every ordinary critical incident remains visible for exactly two seconds and then playback resumes automatically, independent of playback speed. The exception is an injury to the managed team.
- An opponent injury appears in commentary but does not create a managed critical-decision interruption.
- A managed-player injury pauses immediately, displays an injury message, opens substitutions and marks the injured player in the outgoing-player control. If all three permitted substitutions have been used, the notification instead routes the manager to tactics so the available players can be reorganised.
- The live tactics window supports formation changes, all seven paired team instructions and swapping active players between every position in the chosen shape.
- No team may make more than three substitutions, and no match may produce more than three injury events.
- Goals display a flashing retro `GOAL!` overlay for two seconds before the restart. Team-colour markers beside the score identify the two sides.
- Goal frequency is emergent rather than governed by a hard two-goal minimum. Balance should allow nil-nil and low-scoring games while producing a healthy distribution of larger scores through chances, quality and restrained seeded variation.
- Formation and tactics submitted with the confirmed team affect the authoritative result through the formation-coherence model, unit strength, possession control, chance creation and defensive exposure.
- In the current batch match lifecycle, live formation, tactical and substitution controls update the managed replay state but do not resimulate the already-resolved result. Resumable simulation remains the route for making those commands affect only future actions without rewriting completed events.

### 16.9 Post-match sequence

The mandatory sequence after the final whistle is:

1. Newspaper result.
2. Weekly finance report.
3. Assistant injury, fitness, confidence and performance report.
4. Return to the manager's office ready for the next fixture.

The newspaper rotates original generic mastheads and combines result, form, table position and board confidence to choose headlines and copy. It may include an occasional chairman quote. When the club is top, celebratory table-aware phrases may be used sparingly. The report must not reveal protected simulation flags.

The finance screen itemises that week's income, wages, operating costs and transaction effects, then shows the resulting balance. The assistant screen lists injuries, fitness concerns, team confidence and performance trends and gives a concise recommendation.

The main finance summary and post-match cash-flow report both show the weekly wage budget, actual payroll and the signed over/under-budget position. When payroll exceeds the ceiling, the same view includes a chairman warning explaining that corrective action is required.

### 16.10 Fixtures, league tables and cups

- Four pre-season friendlies are played before league competition. Friendlies do not update league positions and do not trigger simulation of unrelated league fixtures.
- The fixture screen is chronological: four friendlies first, followed by league and cup dates.
- It is club-centred. It shows the managed club's actual fixtures, not every other club's matches.
- Every known FA Cup and League Cup date appears even when the managed club has no tie. The entry states `Bye — no club fixture`, `Draw pending — cup week reserved`, or `Club eliminated — cup round continues` as applicable.
- For both cups, Round 5 is labelled Quarter-finals, Round 6 Semi-finals and Round 7 Final. Earlier stages retain round numbers.
- Initial cup rounds are scheduled at season creation. Each later draw is scheduled only after the preceding round is complete. Both cup finals are watchable even if the manager's club is not participating.
- Winning a cup final updates the competition holder, the club's permanent cup record and the manager's trophy count and results reputation in the same saved transaction. These updates are visible immediately after the final and are idempotent when the career is reloaded or later reaches season settlement.
- After a managed competitive league match, all other fixtures in the corresponding league matchday are resolved before standings and board assessment are updated.
- Tables default to the managed club's division. Authoritative backend ordering is points, then goal difference, then goals scored, followed by a stable club-name tie-breaker. The board uses this same ranked league position.

### 16.11 Board assessment and dismissal

- The board reassesses after each competitive game using the newly ranked table, recent form, expectation, finances and cup context.
- Chairman patience and profile modify warning and dismissal thresholds. Performance assessment must never use stale or client-sorted table data.
- A dismissal decision and its explanation are saved atomically with the result that caused it.
- Manager reputation is cumulative across seasons. League titles, promotions, cup wins and performance above expectation improve results reputation with competition-sensitive weighting; relegation and serious underperformance may reduce it. Transfer, development and infrastructure reputation retain their own cumulative contributions.
- At each season start, the board resets the transfer allocation and recalculates the wage ceiling from club status and the previous finish. When payroll exceeds the new ceiling, the manager is expected to list players; continued inaction may trigger a chairman-forced senior-player sale, with timing influenced by chairman patience.
- Every weekly cycle spent over the wage ceiling reduces board confidence. The loss scales with the size of the overspend and chairman patience, while actively listing players mitigates but does not eliminate the decline. Confidence stops falling from this cause as soon as payroll returns within budget.
- When over the wage ceiling, the manager may fund the exact weekly shortfall from the transfer allocation for every remaining week of the current season. The server calculates the full seasonal cost, raises the wage ceiling to current payroll and deducts that cost atomically. The option is unavailable if pending commitments leave insufficient transfer budget, and it may never reduce the transfer allocation below zero.

### 16.12 Transfers and incoming offers

- Listed-player and contract screens sort by canonical position order and provide broad-type plus exact-position filters.
- Listed-player and free-agent screens show available transfer funds after reservations, available weekly wage budget after current squad payroll and pending transfer commitments.
- View Player on Listed and Free Agent screens opens the shared player dossier as an accessible modal with a visible Close action, Escape dismissal and backdrop dismissal.
- The bid amount is chosen before submission through an accessible slider. Affordability uses integer minor units and available transfer funds, not formatted display strings.
- An accepted bid or free-agent approach moves to a separate contract negotiation. Success signs the player atomically, updates cash/ledger/squad and returns the manager to the squad view.
- Rejected personal terms expose a Rebid Contract action beside the rejection. Reopening talks increases the server-owned minimum terms; completed negotiation cards expire on the next market cycle.
- Players consider the buying club's reputation and may refuse a lower-status club even when the selling club accepts. Agent commentary may hint that exceptional terms could change a reluctant player's mind, without documenting hidden persuasion thresholds.
- When another club's offer for the manager's player is accepted, the player leaves the squad immediately and the sale, budget, cash ledger and history update in one committed operation.
- Incoming-offer cards show the player's age, position shorthand and contract years remaining.
- Accepted and rejected incoming offers remain visible for two market weeks as confirmation, then disappear automatically. Pending offers never expire through this cleanup rule.

### 16.13 Embedded user manual

- The main menu contains a searchable User Manual covering controls, game flow, saves, team selection, positions, fitness, confidence, matches, competitions, transfers, contracts, finance, boards, administration and accessibility.
- The manual is generated from maintained structured content using the repository skill at `.agents/skills/the-gaffer-manual/`.
- Regeneration reconciles current implementation and specification, updates stale explanations and verifies the frontend. It never documents easter eggs, protected outcomes, internal IDs, raw ratings, security-sensitive operations or administrative secrets.

### 16.14 Technical integrity additions

- The production application is served beneath `/game/` from `/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs/game`, with immutable hashed frontend assets and private/no-cache dynamic responses.
- PHP uses the Plesk PHP 8.4 FPM handler. MariaDB uses the `admin_thegafferweb` database through the least-privileged application user and `utf8mb4` application connections.
- Deployment uses release directories plus `current` and public symlinks, a shared protected environment file, Composer production installation, frontend build, migrations, health checks and recoverable rollback.
- Optimistic career versions and transactional snapshots reject stale writes. The server remains authoritative for table ordering, finance, transfers, confidence changes and match settlement.
- Public APIs return display names and qualitative labels. Internal player, club and simulation identifiers are used only for commands and are never rendered as player-facing copy.

### 16.15 v1.1 regression acceptance

- The first friendly displays Season 1, Week 1 through preview, playback and every post-match report; the office then displays Week 2.
- A win cannot reduce any participating club player's stored confidence, and low-confidence assistant copy acknowledges the recovery.
- Pick Team shows compact colour-coded confidence without crowding player names.
- Auto Select produces eleven unique starters and five different eligible substitutes.
- A managed injury pauses and opens substitutions; an opponent injury does not; every other critical incident advances after two seconds.
- The fixture screen contains no unrelated league or cup ties, but contains every known cup-week marker and the managed club's actual cup fixtures.
- Cup quarter-finals, semi-finals and finals use their named labels.
- Incoming transfer offers include age, position and remaining term; resolved offers are removed after two market ticks.
- League standings and the board's league position agree after every competitive matchday.
