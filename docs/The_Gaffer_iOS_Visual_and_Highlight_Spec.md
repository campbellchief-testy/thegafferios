# The Gaffer — Apple visual and highlight specification

**Revision:** 1.0, 7 December 2026. This is a close-match contract against the captured web game, not a new art direction. All source paths below are relative to [the web reference snapshot](reference/web-2026-12-07/README.md). Requirements marked as acceptance targets are new delivery gates; they are not measured results.

## 1. Overall look and feel

The management interface is a dark green terminal: phosphor green accents, pale green body text, gold money/headlines/commands, dense monospaced information, ruled panels, square controls and restrained scanlines. Matches switch to a colourful pixel football stadium with small animated footballers, readable kits and ball action, crowd detail, goal celebrations and penalty cutaways. Newspaper pages use the web game's existing contrasting print treatment.

The requested Retro Bowl style feel means readable pixel athletes, short stepped animation cycles, vivid team kits, compact arcade staging and celebratory football cutaways. The fidelity target is The Gaffer's existing web renderer. Use its original components, styling, timing and kit definitions. Do not substitute imagery from Retro Bowl, adopt American-football controls, or introduce direct player steering. This remains a football-management game whose highlights follow authoritative football events.

The first-choice implementation reuses the current React components and CSS inside the chosen Apple shell. If the shell spike selects a different rendering approach, reproduce the same geometry, states and pacing using the captured source and matched fixtures. A generic green native list or unrelated pixel-art asset pack does not meet parity.

## 2. Management colour tokens

Authoritative values come from `web/frontend/src/PlayerGame.css`:

| Token | Exact baseline | Role |
|---|---|---|
| `--paper` | `#071208` | Deep green background; text on bright controls |
| `--panel` | `#0c2110` | Panel surfaces |
| `--ink` | `#d9f4d2` | Primary readable text |
| `--screen` | `#8df06e` | Phosphor titles, controls, selection accents |
| `--gold` | `#ffd15c` | Continue, values, warnings, heading emphasis |
| `--cyan` | `#69d8db` | Secondary information |
| `--line` | `#37643d` | Rules and panel outlines |
| `--muted` | `#8eaa8a` | Secondary copy |
| `--danger` | `#ff6b6b` | Errors and risk |

Preserve `.retro-app` overrides for text, heading and code surfaces so global starter-theme black text cannot leak onto green panels. The older black/cyan/magenta product-spec palette is historical. Do not import the global `index.css` starter colours as the game's design system. Keep body/headline contrast consistent across Office, Finance, Market, dialogs, tables and result summaries.

The management background combines a radial green glow (`#183d1d` toward `--paper`) with a repeating low-opacity scanline every four CSS pixels. It is subtle decoration, never a reason to reduce contrast. A content window uses a one-pixel `--line` border, translucent dark green surface, 16-pixel reference padding and 20-pixel top separation. The title uses a numbered bright-green badge, uppercase small heading and a horizontal rule. Preserve square corners and the double-rule masthead.

Buttons inherit the monospace font, have a one-pixel phosphor border, bright-green fill and dark text, bold weight and reference padding of `0.65rem 0.85rem`. The keyboard focus indicator is a three-pixel gold outline with a two-pixel offset. Disabled controls use the existing dimmed treatment plus a real disabled state and a reason when useful. Continue uses gold on a dark green command strip; do not disguise it as an ordinary navigation tab.

## 3. Type, geometry and components

The current game's base face is `15px/1.4 "Courier New", ui-monospace, monospace`. Match that face on Apple before inventing a bitmap-font dependency. Bundling a display font would be a separate approved visual change; the older aspiration to bundle one does not prove that it exists. Keep uppercase command/title treatment, weight and numeric column alignment. Scale for large text with reflow rather than reducing all text to fit.

The header title uses the current clamp from 2rem to 4.6rem, tight line height and negative tracking. Match the 4–16 pixel rhythm in internal controls, rows and borders; exact stylesheet values take precedence over a newly uniform spacing scheme. Keep rating/fitness/confidence bars, position abbreviations, compact labels, money alignment and fit text in their current roles. Retain colour plus words/icons so the game remains usable without colour discrimination.

Core reusable visual elements are the top bar, credit indicator, status line, Continue strip, numbered window title, main menu, dense data table, squad rail, shirt slot, bench slot, player dossier, labelled segmented bars, contract offer controls, budget/spending panel, decision dialog, print newspaper, full-time summary and live match command strip. Modal layers need a visible close action, focus handling and a clear return destination.

## 4. Screen composition

| Screen | Composition to preserve | Main adaptation |
|---|---|---|
| Save room | Masthead, bordered career entries, metadata and credit count, obvious new/load actions | Stack entries without losing date/club context; accessible delete confirmation |
| Office | Dense green panels, first-team tactical summary, upcoming action, finances and inbox | Put next required action early, keep Continue visible |
| Squad/Market | Column headings, position ordering, qualitative assessments, dossier action | Reflow secondary details into labelled rows; table regions may scroll independently with a visible affordance |
| Pick Team | Green formation pitch, named shirt slots, squad rail and five bench positions | Support both tap orders, preserve fit labels and selection guide; expand touch hit areas |
| Contracts/Finance | Money and forecast hierarchy, cash/budget/reservations visible together | Stack controls without splitting the explanation from its confirm action |
| Newspaper | Existing masthead variants, print type, result headline, match context, odds/columns/quotes | Use current narrow-screen newspaper rules; avoid oversized headline clipping |
| Full time | Compact dark-green summary, pale club text and gold score, newspaper expanded | Optional detail panels remain collapsed until opened; one routine Continue |
| Match | Framed stadium, visible score/clock, commentary and controls | Keep bottom command strip safe-area aware and reachable while scrolling |
| Career/Youth | Board evidence, history, plans/trials/projects in their current bordered sections | Present explicit decisions and preserve progress context |

Do not redesign navigation as a generic white iOS settings application. Native elements are appropriate for system sign-in, purchase confirmation, keyboard/input handling and platform dialogs; the game itself retains its identity.

## 5. Responsive and input contract

Use the current web breakpoints as the starting point, including match animation throttling at 720px, sprite scaling at 520px, and the existing narrow-screen command bar. Do not assume one global breakpoint controls every component: the captured stylesheets have screen-specific rules.

Required review widths are 320, 375, 390, 430, 768, 1024 and 1440 CSS pixels, with physical-device testing covering the selected shipping support matrix. These are layout gates, not an assertion that a 320px device will be supported by the final OS minimum. Use the same content at equivalent logical sizes when comparing web and Apple.

Preserve content density on larger screens. On phones, reflow panes and allow normal vertical scrolling; avoid whole-page horizontal overflow. Wide data regions can use contained scrolling with clear headings and an affordance. Controls must remain reachable with the software keyboard open. Apply safe-area insets to the top-level shell and sticky command bars without obscuring scores or Continue. Proposed touch target minimum is 44 × 44 points, using expanded hit regions where the artwork is compact.

The match's mobile bottom strip keeps score, minute and playback controls visible. While tactics/substitutions are open, Return to Match is immediately available. Normal club navigation remains locked during playback. Mac supports keyboard focus, numbered shortcuts where safe, pointer and drag interactions; touch never depends on hover or drag alone.

## 6. Pitch and stadium

`MatchViewer.css`, `RetroStadium.tsx`, `RetroStadium.css` and `retroStadiumPresentation.ts` define the baseline. The retro match stage uses a gold ridge frame, dark surround, crisp inset edging and a hard shadow. The reference stage has a 510px minimum height before responsive overrides; do not impose that unconditionally on a short phone viewport.

The retro turf uses alternating `#2d7b49` / `#246b40` mowing strips over `#277344`, thin raster texture and darker pitch-edge shading. Preserve halfway line, centre circle, penalty/goal areas, spots, goal nets and the visible ball. Pixel edges remain crisp; avoid smooth vector gradients replacing the stepped pitch detail. Night mode uses the captured darker green strips, corner light pools and vignette.

Stadiums have small/medium/large variants, capacity, stable variant 1–3, and day/night lighting. Respect report-supplied presentation; use the existing deterministic club-name fallback only when metadata is absent. Current desktop pitch insets are 22/14px, 36/22px and 50/30px vertically/horizontally for the three sizes before responsive overrides. Surrounds include stands/roofs, crowd blocks, aisles, outer walls, perimeter detail, home/away colour accents and floodlights. Preserve distinct scale and stable identity across replays of the same report.

Whole-pitch camera is the default. Follow camera is available and uses the current 1.35 scale and tracked translation. Keep the ball and current play readable when following; do not replace this with a cinematic camera that hides the football. Camera switching cannot alter match state.

## 7. Pixel footballers and kit identity

The default player style is Retro; the existing Classic alternative and saved preference remain available. `RetroMatchPlayer.tsx` and `.css` define the original footballers as small composed blocks, not a downloaded sprite atlas. The reference wrapper is 30 × 38 CSS pixels with a 20 × 29 figure, a seven-pixel head, block hair/skin, shirt, shorts, independently animated arms/legs, boots and a ground shadow. Preserve relative proportions, depth ordering and the bottom-centred anchor. The current <=520px multiplier is 0.78.

Players face left/right/up/down from movement or authoritative facing, retaining the previous facing while idle. The renderer deterministically selects skin/hair and animation variants from player identity/name. Preserve consistent identity through the same match. Keep assigned-role and surname label behavior from the current renderer, including truncation and active-state visibility; the older proposal banning all permanent names does not override current sprite behavior. Accessible names retain full context.

The active player has a bright ring/glow; the receiver has a distinct dashed ring. These must remain distinguishable against the grass and between clubs. Goalkeepers have distinct kit treatment and specialist action states.

Club colours come from the current `ClubColourResolver.php`, which includes curated home, away and third styles for database clubs. Copy that data rather than approximating shirts from a short ten-club list in an older spec. Preserve primary, secondary, shorts, pattern, goalkeeper and source metadata provided by the report. Current patterns include solid, stripes, hoops, halves, sash, quarters, panel, band, cross, chevron and sleeves. Respect clash resolution and contrasting fallback; do not independently choose a prettier kit after loading a report. A renamed club retains source identity as defined by the web world.

## 8. Animation language

Movement follows report frames where supplied, including packed-frame identity mapping. Interpolate positions, ball height and movement progress with current helpers; do not move the outgoing player onto incoming-player frames after a substitution. The legacy report fallback must remain deterministic. Outcome reveal and score changes must align with the same action rather than showing a goal before its ball arrives.

Small stepped body cycles make the retro feel. Position interpolation can remain smooth while limbs use two/three-step cycles. Match these baseline CSS cycles:

| State | Reference timing | Appearance |
|---|---:|---|
| Run | 240ms, two steps | Two-pixel bob and alternating opposite arms/legs |
| Ready | 360ms, two steps | Small waiting movement |
| Kick | 300ms, three steps | Forward body and striking leg |
| Tackle | 320ms, three steps | Low forward lunge |
| Celebrate | 380ms, two steps | Arms raised, jump/spin/slide variants |
| Keeper dive | 360ms, three steps | Lateral rotated dive with arms extended |
| Keeper catch | 420ms, three steps | Catch stance and extended arms |
| Keeper beaten | 520ms, three steps | Dropped beaten pose |
| Keeper celebrate | 360ms, two steps | Raised arms and jump |

Use `inferRetroAnimation` for action selection: active passing/shooting/restart uses kick, active duel uses tackle, carry/moving uses run, receiving uses ready; defending keepers react to saved/scored/missed outcomes at the current reveal thresholds. Do not use unrelated random idle dances during football actions.

## 9. Highlights, goals and penalties

A highlight is a readable football sequence with setup, player/ball motion, result reveal and reaction. Preserve passes, carries, duels, shots, blocks/saves, restarts, fouls/cards, injury text, extra-time state and shootout presentation already supported by the captured viewer. Whole timeline and filters All, Promising, Major and Critical are presentation choices. A filter must not lose the final result, required injury interruption or shootout resolution.

Goals use the current pitch action, net ripple, retro GOAL announcement and celebration cutaway. The dedicated celebration includes a closer pitch/stand/crowd/floodlight scene, scorer and teammates in the same kits, a readable result/scorer treatment and one of knee-slide, jump-turn, arms-up-run or pile-on. The style/direction is stable from action ID. Prefer scorer first and up to five outfield participants according to `goalCelebration.ts`; do not accidentally recruit the keeper into an outfield celebration when identity lookup fails.

The penalty cutaway faces the goal from behind the taker with stadium roof/crowd/lights, penalty box/spot, net, taker, keeper and lifted ball. The current progress stages are run-up through 0.40; ball flight 0.40–0.68; keeper dive from 0.46 over a 0.20 progress window. Preserve distinct scored, saved, wide, over and crossbar outcomes and their labelled reveal. These numbers describe animation progress, not football probability. Ordinary penalties and shootout kicks must not be merged into the same score counter.

### Playback timing baseline

`matchPlayback.ts:actionDelay` and the open-play penalty branch in `MatchViewer.tsx` supersede the older universal two-second incident statement:

| Event | Normal motion | Reduced motion | Speed effect |
|---|---:|---:|---|
| Scoring outcome | 4200ms | 2000ms | Fixed readable highlight |
| Outcome waiting for movement | 3200ms | 2000ms | Fixed readable sequence |
| Other critical incident | 2000ms | 2000ms | Fixed readable incident |
| Routine event | 2000ms / speed | 120ms | Max Speed uses 120ms |
| Open-play penalty | 4200ms | 2000ms | Dedicated cutaway timing |

The ordered branches in source are authoritative, including exact definitions of scoring/movement-dependent outcomes. Playback speeds are Play (1×), 2×, 3× and Max Speed (internally 16). Do not multiply fixed scoring/critical times by speed. Pause/resume must preserve action progress and avoid double-revealing goals or replaying settlement.

## 10. Commentary, reports and sound

Commentary uses the same structured events, player names, team context and outcome wording as the web presentation. Keep text-only mode as a complete way to follow the match. Score and clock must be readable independently of decorative overlays. Match statistics, ratings, man of the match, tactical assistant commentary and competition resolution should reconcile with the saved report.

Separate Effects, Crowd and Music toggles begin off in the captured viewer. Reuse or recreate the web game's original short synth effects, generated crowd bed/reactions and chiptune-style music. The source generates sound with browser audio; no prerecorded licensed sound pack is implied. Crowd reactions differ by event and side; don't cover commentary with repeated overlapping full-volume goal sounds at fast playback. Audio is presentation-only and must stop/pause appropriately on backgrounding, interruptions, route changes and mute.

Respect large text, reduced motion and system accessibility. Reduced motion disables the sprite, crowd and decorative animation/transition layers while retaining labelled event outcomes and the reduced timing path. Avoid rapid flashing under reduced motion. VoiceOver needs actual controls and score/event text; a decorative sprite or canvas cannot be the only source of information. Do not announce every animation frame.

## 11. Lifecycle and result safety

On backgrounding, pause visual playback and sound, preserving report ID, action cursor, reveal/progress state, panel and user preferences. A resumed view must not jump to a new result, resubmit the match or count a goal twice. Process death and interrupted-save recovery require an authoritative saved-state refresh before further commands if the outcome is uncertain. Keep visual replay progress separate from the single committed football/finance state.

Match/tactics/substitution panels must fit safe areas and return focus to the invoking control. If an interruption occurs during an injury decision, preserve that decision rather than auto-resuming past it. Confirm speed, camera/filter, text-only, sound, large text and reduced-motion persistence deliberately in the platform adapter; do not claim every current React state variable is already durable.

## 12. Visual acceptance evidence to produce

Capture matched reference and Apple images using identical saved fixtures, report/action IDs, appearance settings and logical viewport sizes. Keep a gallery with: save room; Office; squad/dossier; selection with both tap orders; Market/shortlist; contract forecast; Finance; newspaper preview; day/night stadiums at all sizes; whole/follow cameras; home/away/third/clash kits; goal; saved/wide/over/crossbar penalties; injury panel; compact full time; Club Decisions; season movement/history; large text and reduced motion.

For animation capture short side-by-side clips of a passing move, shot/save, goal/celebration, penalty and managed injury, plus pause/return from background. A boot screen alone is insufficient.

Proposed review gates: exact token values and content/state parity; reference border and geometry within two logical pixels in deterministic static comparisons except documented safe-area/font/platform differences; no clipped text or obscured controls; no page overflow at review widths; event reveal and fixed-duration sequences within one rendered frame of their intended schedule under normal playback. Anti-aliasing differences may be masked, but kit identity, layout, score and missing elements may not. Device playback targets at least a stable 30fps on the selected minimum device; the current mobile renderer already throttles frame updates toward 30fps. Measure rather than assume CPU/thermal performance.

Record deliberate Apple adaptations with before/after images and the reason. Any visual departure larger than necessary for accessibility, safe areas or input needs is a review item. This update supplies exact source references and acceptance targets; it does not include a measured screenshot comparison or completed device run.
