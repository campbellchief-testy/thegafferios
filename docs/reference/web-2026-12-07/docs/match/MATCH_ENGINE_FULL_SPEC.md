# Modern Two Nil match engine implementation specification

Version 1.6 — aligned to Gafferweb, formation-aware tactical coherence, positional markers and colour baseline

## 1. Objective

This specification describes a modern, deterministic reimplementation of the
Two Nil match engine. It is intended for:

- a Laravel backend that already owns teams, fixtures, line-ups, simulation,
  career snapshots and results;
- a React frontend that renders players, the ball, commentary and management
  controls from server-produced events.

The core design principle is inherited from the original game: **the score is
not calculated in advance**. Players and the ball move through a live state
machine. Goals, cards and injuries emerge from resolved actions. “Quick
result” runs the same engine without presentation delays.

### 1.1 Fidelity labels

Rules use these labels:

- **Legacy exact:** recovered directly from `2-0.EXE` or its lookup tables.
- **Legacy described:** stated by the original manual or strongly identified
  from code, commentary and screens.
- **Modern policy:** an explicit modern implementation choice where the exact
  original threshold or field meaning has not yet been recovered.

Modern policies must be configurable. They must not be presented as recovered
original arithmetic.

## 2. Gafferweb-aligned system architecture

```text
React client
  ├── line-up and tactics editor
  ├── match renderer
  ├── commentary and statistics
  └── substitution controls
          │ existing versioned JSON API
          ▼
Laravel API
  ├── PlayMatchRequest and MatchController
  ├── PlayMatchService transaction
  ├── career world and snapshot persistence
  ├── MatchSimulator / MatchEngine
  ├── player, tactics and formation domain services
  └── returns the complete MatchResult timeline
```

The React client is never authoritative. In Gafferweb, Laravel is already
authoritative for both career persistence and football simulation. Keep that
boundary. Do not calculate chances, substitutions or goals in the browser.

Do **not** introduce a Node match service for the first implementation. It would
duplicate the existing PHP domain, transaction and snapshot boundary. A Node
service remains an optional future deployment optimisation only after the PHP
engine has a stable, language-neutral conformance suite.

### 2.1 Existing implementation seam

The modern spatial engine should implement the existing
`App\Domain\Football\Match\MatchSimulator` contract and initially replace or
sit behind `App\Domain\Football\MatchEngine`. Keep this call chain:

```text
POST career match command
  -> PlayMatchRequest
  -> MatchController
  -> PlayMatchService::play()
  -> MatchSimulator::play()
  -> MatchResult payload
  -> TimelineProjector
  -> career SnapshotService commit
  -> React MatchViewer playback
```

`PlayMatchService` must continue to own fixture sequencing, friendly/cup/
European context, two-leg context, development, fitness settlement, season
progression and the atomic career snapshot commit. The simulator owns only the
match.

### 2.2 Current versus target execution

Gafferweb currently resolves the whole match in one request and returns a
complete timeline. Preserve this as the first target because all four playback
modes—`full`, `key-actions`, `critical-only` and `instant`—already consume that
shape. The spatial engine should therefore simulate every tick server-side,
then return sampled render frames plus material actions in the same result.

Interactive mid-match commands can be added later as resumable simulation.
They require persisted transient state and a new command-window API, but must
not be a prerequisite for replacing the current engine.

### 2.3 Existing domain components to reuse

| Existing component | Role in the spatial implementation |
|---|---|
| `MatchSimulator` | Stable entry contract for a complete match |
| `MatchEngine` | Current coarse phase engine; replace behind the interface |
| `TeamStrengthCalculator` | Pre-match diagnostics, formation-aware tactical profile and calibration baseline |
| `PlayerSkillProfile` | Current projection into the named 22 skills |
| `FormationRoles` | Supported formation-to-slot role mapping |
| `PositionSuitability` | Natural/assigned-position proficiency multiplier |
| `TeamTactics` | Canonical tactic values, defaults, individual overrides and formation-coherence rules |
| `SeededRandom` | Official deterministic football random stream |
| `ActionSelector` | Tactic × effective-strength weighted action selection |
| `ContestResolver` | Proportional attacker/defender contest primitive |
| `AttemptResolver` | Block, accuracy, save and own-goal outcome ordering |
| `DisciplineResolver` | Initial contact/card/advantage policy |
| `RestartResolver` | Restart preparation and action-state transition |
| `LegacyAbilityCalculator` | Exact recovered integer strength arithmetic |
| `LegacyLookupTables` | Exact 14 × 22 and 16 × 22 recovered tables |
| `MatchState`, `LivePlayer`, `MatchClock` | Legacy-compatible live runtime foundation |
| `MatchResult`, `TimelineProjector` | Stable server-to-viewer report boundary |

## 3. Determinism and engine versions

Every match stores:

```ts
type MatchIdentity = {
  fixtureIndex: number;
  engineVersion: string;
  rulesetVersion: string;
  randomSeed: number;
  finalSeed: number;
  careerVersion: number;
};
```

Use the existing `SeededRandom` 16-bit generator and its serializable state:
`state = (25173 * state + 13849) & 0xFFFF`. Match seeds must continue to come
from the fixture/friendly seeded key used by `PlayMatchService`. All football
randomness must come from this stream. Animation particles, crowd effects and
sound variations use a separate client-only stream.

Use integer or fixed-point calculations in the simulation. Floating-point
values may be used by the renderer, but should not decide official outcomes.
The same engine version, seed, initial snapshot and command sequence must
produce the same event log and result.

## 4. Player attribute model

### 4.1 The 22 football skills

The original manual describes exactly 22 skills, matching the recovered 22
internal attribute slots. Use these as the modern named skill layer:

| ID | Attribute | Primary uses |
|---:|---|---|
| 1 | Shot stopping | Goalkeeper save contests |
| 2 | Goalkeeper one-on-one tackling | Smothering or clearing breakaways |
| 3 | Handling crosses | Catching or punching high deliveries |
| 4 | Goal kicking | Accuracy and range of dead-ball distribution |
| 5 | Penalty stopping | Penalty save contest |
| 6 | Tackling | Winning the ball cleanly |
| 7 | Blocking | Intercepting a shot before it reaches goal |
| 8 | Marking | Staying close to an assigned opponent |
| 9 | Clearing | Moving the ball from danger to safety |
| 10 | Jumping | Reaching an aerial ball before opponents |
| 11 | Short passing | Accuracy of short ground passes |
| 12 | Long passing | Accuracy of long passes and switches |
| 13 | Crossing | Accuracy of high or low wing deliveries |
| 14 | Dribbling | Retaining the ball through pressure and tackles |
| 15 | First touch | Controlling a received pass immediately |
| 16 | Finding space | Escaping markers and becoming a viable target |
| 17 | Shooting power | Speed and force of a shot |
| 18 | Shooting accuracy | Placing a shot on target |
| 19 | Heading power | Force of an attacking header |
| 20 | Heading accuracy | Direction of a header |
| 21 | Penalty taking | Penalty placement and execution |
| 22 | Free-kick taking | Direct free-kick quality |

The numeric mapping above follows the manual’s displayed skill order and is a
**strong compatibility mapping**. Preserve the original numeric slot beside
the name so it can be corrected without a database migration if later
decompilation proves a different order.

### 4.2 Non-skill player properties

The manual says skill, confidence, fitness, positioning and tactics all affect
the live match. Gafferweb already exposes these as fields in each player array
inside `world['players']`; use that array as the persistent source of truth.

```ts
type GafferwebPlayerMatchInput = {
  player_key: number;
  club_key: number;
  position: PositionName;
  preferred_foot: "Left" | "Right" | "Both";
  ability: number;                       // existing 0..255 domain
  maximum_ability: number;
  skill: QualitativeSkill;
  skill_variant: number;                 // 0..15
  legacy_profile_selector: number;       // 1..16
  fitness: number;                       // existing 0..255 domain
  form: number;                          // existing 0..255 domain
  confidence: number;                    // existing 0..255 domain
  assessment_seed: number;
  injury_matches: number;
  suspension_matches: number;
  registered: boolean;
};
```

Do not add a second 1..100 player scale. Normalize only inside calculators.
`fitness`, `form`, `confidence`, live energy, injury impairment, assigned role
and tactical modifiers must not overwrite `ability` or `maximum_ability`.

The current domain uses `PlayerSkillProfile::forPlayer()` to expose the named
22-skill profile from ability, position, form, confidence, assessment seed and
skill variant. The spatial engine should consume that service first. A future
save migration may persist independently trainable attributes, but it is not
required to implement the match engine.

The assigned position comes from `FormationRoles::for($formation)`, not from a
new role table. Apply `PositionSuitability::assess()` to the natural and
assigned positions. The existing suitability percentages—100, 90, 80, 65 and
45—remain the initial compatibility multipliers.

### 4.3 Importing a legacy player

The database stores a single `0..255` skill byte rather than 22 independent
values:

```text
skill_tier = skill_byte >> 4
skill_variant = skill_byte & 15
runtime_variant_id = skill_variant + 1
```

The recovered engine contains:

```text
role_action_map[14][22]
variant_values[1..16][1..22]
```

For legacy compatibility:

```text
slot = role_action_map[role_id][action_id]
profile_value = variant_values[runtime_variant_id][slot]
```

The exact table values are in `match_role_action_map.csv` and
`match_attribute_patterns.csv`.

Two supported import modes are required:

1. `legacy_profile`: preserve the skill byte and use the recovered tables at
   runtime.
2. `expanded_attributes`: materialize 22 named attributes once, store them in
   the modern player model, and thereafter develop them independently.

Do not mix the modes during a match. Store the selected mode in the match
snapshot.

### 4.4 Effective action strength

Compatibility mode retains the recovered integer calculation:

```text
team_context = 193 - team_byte_0x33 - effective_team_byte_0x36
ability_limit = min(runtime_player_byte_4 + 1, team_context + 80)
raw = floor(profile_value * ability_limit / 32)

if impaired:
    raw = floor(raw / 2)

effective = floor(contextual_factor * raw / 256)
          + floor(raw / 4)

if action_uses_live_bonus:
    effective += live_action_bonus

if first_side_boost_enabled:
    effective += floor(effective / 16)

effective = max(effective, 1)
```

The 50% impairment and optional `+1/16` first-side effect are **legacy exact**.
The football names of some contextual bytes remain uncertain.

For expanded attributes, normalize a named skill to the compatibility scale,
then run it through the same context pipeline. This retains the original
shape of action resolution while allowing modern player development.

Recommended expanded form:

```text
base = normalize(skill[action])
condition = fitness_factor * energy_factor * confidence_factor
role = role_suitability(position, action)
tactic = action_tactic_modifier(player, team, action)
injury = 0.5 when legacy impairment is active, otherwise graded 0.5..1.0

effective = integer_round(base * condition * role * tactic * injury)
effective = max(effective, 1)
```

Avoid a second overall-rating multiplier after expanding the attributes. That
would count ability twice.

## 5. Pitch and coordinate model

### 5.1 Authoritative pitch

Use a normalized 105 m × 68 m pitch represented as fixed-point centimetres:

```ts
type Vector = { xCm: number; yCm: number };

const PITCH_LENGTH_CM = 10500;
const PITCH_WIDTH_CM = 6800;
```

The home side attacks toward increasing `x` in the first half. Swap attack
direction at half-time. Store positions in a neutral coordinate system and use
`attackDirection` when evaluating “forward”, goal distance and offside.

### 5.2 Legacy relationship

The original allocates two position words plus side-dependent and movement
bytes in each 25-byte live player record. This indicates current position,
target position and movement state rather than a purely abstract possession
model. The modern engine should retain that separation:

```ts
type LivePlayer = {
  playerId: string;
  side: 0 | 1;
  current: Vector;
  target: Vector;
  velocity: Vector;
  roleAnchor: Vector;
  state: LiveState;
  activityCounter: number;
  energy: number;
  impairment: number;
  markingTargetId?: string;
  ballControl: number;
};
```

### 5.3 Fixed simulation step

Recommended policy: `10` simulation ticks per displayed second. A displayed
match minute is a configurable number of ticks so quick and watched modes use
identical football logic.

Each tick follows the recovered ordering:

```text
1. update the ball and choose the active actor
2. update global movement/possession state
3. update all 22 players
4. dispatch the active player's action state
5. update auxiliary possession and pitch state
6. consume dead-ball delay or advance match time
7. emit an event frame
```

Do not resolve actions only when a frame is rendered. Rendering rate must not
alter the match.

## 6. Ball model

```ts
type BallState =
  | { kind: "controlled"; ownerId: string; position: Vector }
  | { kind: "in_flight"; trajectory: BallTrajectory }
  | { kind: "loose"; position: Vector; velocity: Vector }
  | { kind: "dead"; restart: RestartState };

type BallTrajectory = {
  action: "short_pass" | "long_pass" | "cross" | "shot" | "header" |
          "clearance" | "throw" | "goal_kick" | "free_kick";
  start: Vector;
  target: Vector;
  startedTick: number;
  arrivalTick: number;
  heightClass: "ground" | "low" | "high";
  sourcePlayerId: string;
  intendedReceiverId?: string;
};
```

The engine moves the ball continuously between start and target for display,
but resolves interception windows at deterministic tick positions. The ball
must never teleport except when installing a restart.

### 6.1 Creating a trajectory

1. Select the action and intended target.
2. Calculate action strength from the appropriate player attribute.
3. Add deterministic error to direction, distance and height.
4. Calculate travel duration from distance and action type.
5. Find players whose reachable area intersects the trajectory.
6. Schedule the earliest credible reception, interception, block or boundary
   crossing.

Short passes prioritize control and a nearby receiver. Long passes accept more
error but gain territory. Crosses target an attacking zone rather than only a
specific player. Clearances optimize safety, not retention.

## 7. Player movement

### 7.1 Desired position

Every player receives a desired position each tick:

```text
desired = role_anchor
        + formation_phase_offset
        + positioning_tactic_offset
        + ball_attraction
        + possession_support_offset
        + marking_or_zone_offset
        + protection_offset
        + offside_line_offset
        + restart_offset
```

Clamp desired positions to the player’s legal tactical region except during a
specific action such as a run, overlap, pressing challenge or set piece.

### 7.2 Movement rate

The original documentation links movement demands to fitness and notes that
strikers roam, sweepers step into midfield and man marking requires more work.
Do not introduce an unsupported “pace” attribute unless the modern game wants
one. A compatibility movement speed can be derived from:

```text
movement_rate = base_position_rate
              * current_energy_factor
              * fitness_factor
              * action_urgency
              * injury_factor
```

Acceleration is bounded. Players turn and move toward targets over several
ticks. A player controlling the ball moves more slowly unless a dribble action
temporarily increases urgency.

### 7.3 Energy cost

Charge energy for actual distance and action intensity:

```text
cost = distance_moved * movement_cost
     + sprint_ticks * sprint_cost
     + challenge_cost
     + aerial_duel_cost
     + man_marking_extra_cost
     + sag_back_transition_cost
```

Energy affects movement and effective action strength but never changes the
stored permanent skill.

### 7.4 Active actor selection

The original engine maintains a primary and secondary live-player index. The
modern selector should choose:

- the ball owner for an on-ball decision;
- the earliest player able to contact an in-flight or loose ball;
- the nearest credible challenger when a controlled player is pressured;
- the designated taker for a restart.

Ties are broken using the deterministic football RNG, then player ID for total
ordering.

## 8. Roles and formation anchors

The original game supports 14 on-pitch role rows. The manual describes these
role families:

- goalkeeper;
- left/right back;
- centre back;
- sweeper;
- defensive midfielder;
- central midfielder;
- left/right midfielder;
- forward midfielder;
- left/right winger;
- centre forward;
- striker.

Each role defines:

```ts
type RoleDefinition = {
  roleId: number;
  phaseAnchors: {
    defending: Vector;
    transitionToAttack: Vector;
    attacking: Vector;
    transitionToDefence: Vector;
  };
  zoneRadiusCm: number;
  legalActionWeights: Record<ActionType, number>;
  movementBias: {
    roam: number;
    overlap: number;
    centrality: number;
    supportDistanceCm: number;
  };
};
```

The formation sets the anchors. Tactics alter them dynamically; tactics do not
replace the formation.

## 9. Team and individual tactics

Every individual tactic has three settings: inherit team default, choose the
first option, or choose the second option. Marking assignments are separate.

```ts
type TeamTactics = {
  positioning: "stay-back" | "push-forward";
  possession: "keep-ball" | "pass-quickly";
  passing: "short-passes" | "long-passes";
  aggression: "avoid-injury" | "go-in-hard";
  defence: "half-pitch" | "full-pitch";
  offside: "play-safe" | "offside-trap";
  marking: "zonal" | "man-to-man";
};
```

These names and hyphenated values are the existing `PlayMatchRequest`, React
and `TeamTactics` contract. Do not add translation-only aliases to the engine.
`TeamTactics::normalize()` remains the single source of defaults, and each
player override is formed by merging `individual_tactics[player_key]` over the
team values.

The recovered `protection`, goalkeeper positioning and goalkeeper distribution
options are valid later additions, but they do not yet exist in Gafferweb's
request contract. Add them only through a coordinated request validation,
frontend type, control and save-version change.

### 9.1 Positioning: stay back / push forward

- `push_forward`: shift attacking anchors toward the opponent’s goal, increase
  forward-run and overlap weights, accept greater transition exposure.
- `stay_back`: reduce forward displacement, increase support behind the ball,
  favour retention and defensive shape.

Apply per player after the team default. Do not move every player by the same
distance; scale by role.

`push-forward` must also raise the utility of forward runs, crosses and shots
while reducing safety-clearance utility. `stay-back` does the reverse. Forward
is always evaluated through the current phase's attack direction, including
after half-time and during extra time; it is never inferred from home/away
alone.

### 9.2 Possession: keep ball / pass quickly

- `keep-ball`: increase dribble and shield weights; rely on dribbling and
  first touch; allow challengers more time to close.
- `pass-quickly`: reduce control time and dribbling; increase immediate pass
  weight; rely on passing and first touch.

Quick passing is especially useful against man marking because the ball
moves faster than markers can reassign.

### 9.3 Passing: short / long

- `short`: target closer teammates, reduce error and territory gain, increase
  possession continuity.
- `long`: expand target distance, increase trajectory error and aerial
  contests, gain territory more quickly.

The relevant skill is chosen per actual action: short passing, long passing or
crossing. Do not implement this tactic as a flat team bonus.

### 9.4 Defence: half pitch / full pitch

- `half_pitch`: defenders and midfielders retreat to their own half before
  applying full pressure; lower movement and pressing demands.
- `full_pitch`: nearest eligible players pressure immediately after possession
  is lost; increase dominance potential, energy use and exploitable space.

### 9.5 Marking: zonal / man to man

For zonal marking, each player defends a region around the defensive phase
anchor. For man marking, assign eligible outfield players to opponents.
Goalkeepers and sweepers are excluded from automatic assignments.

The contest is explicitly described by the manual:

```text
marker holding quality = marking skill + proximity + energy
attacker escape quality = finding-space skill + movement + support context
```

Man marking increases marker movement and energy cost. It generally suppresses
targets more effectively but creates space when a marker is dragged away.

Automatic marking assignments are recalculated whenever either team changes
its line-up or player positions. Manual assignments reserve both players from
the automatic assignment pool. Manual assignments expire after the match.

When man marking conflicts with half/full-pitch defence or sag-back/stand-
ground protection, the marking assignment takes priority, matching the manual.

### 9.6 Protection: sag back / stand ground

- `sag_back`: when the goal is threatened, move players toward their own box.
  Increase immediate protection but reset attacking anchors deeper and charge
  extra transition energy.
- `stand_ground`: retain zonal positions, preserving counterattack support but
  leaving fewer bodies close to goal.

### 9.7 Offside: safety / trap

- `safety`: defenders track threats toward goal and avoid aggressive stepping.
- `trap`: advance the defensive line together immediately before a forward
  pass. Compare line timing against attacker position and pass release.

A failed trap creates a high-value breakaway and invokes goalkeeper
one-on-one behaviour.

### 9.8 Tackling: avoid heavy / go in hard

- `go_in_hard`: increase ball-winning strength and contact severity; increase
  foul, booking, dismissal and injury risk.
- `avoid_heavy`: aim for a clean tackle. Hard players may still fail to pull
  out completely.

Weak players instructed to go in hard receive extra self-injury risk. Hard
players create more opponent-injury and dismissal risk. Tackling skill decides
clean technique; hardness and the tactic decide force and discipline risk.

### 9.9 Required tactical effects and interactions

The seven tactics are not cosmetic labels and must not be implemented only as
flat pre-match unit modifiers. Each has an observable spatial or event-level
effect:

| Tactic | Decision effect | Spatial/contest effect | Cost or risk |
|---|---|---|---|
| `push-forward` | more runs, crosses and attempts | role-scaled higher attacking anchors | space behind the advancing shape |
| `stay-back` | more safe support and clearances | deeper anchors and players behind the ball | slower territory gain |
| `keep-ball` | more carries and controlled short options | longer control window and close support | pressure can arrive before release |
| `pass-quickly` | more immediate short/long passes, fewer carries | faster ball trajectory and reduced man-marking hold bonus | greater reliance on first touch and passing |
| `short-passes` | nearby receiver preference | shorter, lower-error ground trajectories | less territory per action |
| `long-passes` | forward and distant receiver preference | faster/high trajectories and more contested arrivals | lower retention and more loose balls |
| `half-pitch` | pressure begins primarily in the defending half | players preserve the formation block outside it | concedes uncontested early progression |
| `full-pitch` | immediate pressure after loss | more players are attracted to the ball and contests gain pressure | greater movement energy and space behind pressure |
| `zonal` | receiver quality is judged against the nearest defender | defenders preserve role regions | runners can find seams between zones |
| `man-to-man` | assigned marker contests the intended receiver | marker follows the target more closely | extra energy and space if dragged away |
| `play-safe` | no speculative offside step | defenders continue tracking goal-side threats | deeper defensive line |
| `offside-trap` | increases offside opportunity | back line steps together before forward delivery | a failed line creates breakaway space |
| `avoid-injury` | no added force bonus | clean-contact priority | reduced ball-winning force |
| `go-in-hard` | stronger tackle/marking contest | faster contact commitment | additional fouls, cautions, dismissals and injury exposure |

Interactions must be resolved from the participating players' merged team and
individual tactics. In particular:

- `pass-quickly` reduces, but does not erase, the receiver suppression supplied
  by `man-to-man`;
- `full-pitch` plus `go-in-hard` is the strongest immediate ball-winning
  combination but also the highest discipline and energy risk;
- `push-forward` plus `offside-trap` compresses the pitch but magnifies the
  value of a successful long ball beyond the line;
- `stay-back` plus `half-pitch` forms a low block and must not send the nearest
  players chasing the ball in the opponent's half;
- `long-passes` chooses by forward progress and viable distance, not simply the
  teammate geometrically farthest from the actor;
- substitutions and dismissals immediately rebuild automatic marking and
  tactical shape.

Every build-up event should expose a compact `tactical_context` diagnostic in
development/full reports (tempo, pressure, positioning, passing, opponent
marking and opponent aggression). This is calibration evidence, not a second
source of simulation truth.

The current batch-compatible spatial layer may project its movement over the
authoritative event result, but all event-affecting tactical rules—possession,
attempts, offside, fouls, cards, injuries, extra time and shoot-outs—must use
the same deterministic football RNG stream. A future fully tick-native engine
must retain these outcomes rather than silently dropping the compatibility
rules during migration.

### 9.9.1 Current formation-coherence model

The current batch engine evaluates the team instructions as a system as well
as applying each instruction's ordinary unit modifier. A formation and its
team tactics produce one `tactical_profile` with these fields:

```ts
type TacticalProfile = {
  defence: number;
  midfield: number;
  attack: number;
  control: number;
  chance_creation: number;
  defensive_exposure: number;
  coherence: number;
  notes: string[];
};
```

`defence`, `midfield` and `attack` are added to every selected player's
contribution in that unit after role suitability, readiness and the ordinary
tactical modifier have been calculated. `control` adjusts possession control.
`chance_creation` affects whether possession develops into an attempt and the
strength and accuracy of that attempt. `defensive_exposure` is added to the
opponent's chance-creation modifier. `coherence` and `notes` are diagnostics;
they do not create a second result calculation.

The compatibility rules are cumulative:

| Formation/tactic conflict | Unit/control effect | Chance/risk effect | Coherence |
|---|---|---|---:|
| `keep-ball` with `long-passes` | midfield −4, attack −2, control −3 | chance creation −2 | −18 |
| `stay-back` with `full-pitch` defence | defence −2, midfield −2 | chance creation −1, exposure +2 | −14 |
| `stay-back` with `offside-trap` | defence −4 | exposure +3 | −18 |
| `push-forward` with `half-pitch` defence | midfield −2, attack −2 | chance creation −2, exposure +1 | −14 |
| `push-forward` with `play-safe` | defence −1, midfield −1, attack −2 | chance creation −2, exposure +1 | −12 |
| a back five uses `stay-back` and `half-pitch` defence | defence +3, midfield +1, attack −1 | chance creation −1 | no penalty |
| a back five uses `push-forward` | midfield −1, attack −3 | chance creation −2, exposure +2 | −12 |
| a front three with `stay-back` | midfield −2, attack −5 | chance creation −4 | −14 |
| that isolated front three also uses `keep-ball` and `short-passes` | midfield −2, attack −5 | chance creation −3 | −12 |
| one central forward, no wide attackers and `long-passes` | midfield −1, attack −4 | chance creation −3 | −12 |
| a back three uses `man-to-man` marking | defence −3 | exposure +2 | −10 |
| an advancing back three has no defensive midfielder | defence −2 | exposure +2 | −10 |

A "front three" means at least two `LW`/`RW` roles and at least one `CF`/`ST`
role. A "back three" means three or fewer `LB`/`CB`/`RB` roles; a "back five"
means five of those roles. The effects
stack, then clamp to `−15..10` for unit modifiers, `−6..6` for control,
`−12..10` for chance creation, `0..8` for exposure and `35..100` for
coherence. Coherent configurations avoid these system penalties and retain the
ordinary benefits and costs of their individual instructions.

For the explicit calibration case, `3-4-3-standard` with `stay-back`,
`keep-ball` and `short-passes` isolates its front three. Its profile is
midfield `−4`, attack `−10`, chance creation `−7` and coherence `74`. A
supported front three is therefore materially more effective even when the
same players and random seed are used.

The event modifier is:

```text
chance modifier = clamp(
    attacking profile chance_creation
    + defending profile defensive_exposure,
    -12,
    12
)
```

Each ordinary attempt adds `2 × chance modifier` to attempt strength and
accuracy. When the modifier is negative, a named deterministic
`tactical-chance:<action>` stream discards the attack when a `1..12` roll is
less than or equal to the absolute modifier. Penalties are never discarded by
this rule. Extra-time goal probability uses
`clamp(24 + chance modifier, 8, 40)`.

The named tactical-chance stream must not consume or reorder the established
football RNG. Even a discarded attack consumes the legacy attempt and assist
draws it would otherwise have used. This preserves later cards, injuries,
substitutions and knockout resolution for unaffected tactical profiles.

### 9.10 Goalkeeper tactics

- `stay_in_box`: reduce sweeper actions and preserve goal position.
- `come_out`: attack through balls and one-on-ones earlier, using goalkeeper
  one-on-one tackling, but increase lob/empty-goal exposure.
- `throw`: shorter, safer controlled distribution.
- `kick_from_hand`: longer distribution with more aerial and loose-ball risk.

## 10. Action state machine

Retain the original 14-state control shape:

| State | Modern meaning |
|---:|---|
| 0 | Idle / available for movement |
| 1 | Prepare kick-off |
| 2 | Execute kick-off touch |
| 3 | Execute ordinary restart |
| 4 | Move through restart transition |
| 5 | Choose and develop possession action |
| 6 | Resolve attacking attempt |
| 7 | Prepare corner |
| 8 | Prepare penalty or designated shot |
| 9 | Prepare goal kick |
| 10 | Prepare free kick |
| 11 | Execute set piece |
| 12 | Move through set-piece transition |
| 13 | Receive or contest arriving ball |

States 4 and 12 are consumed by common movement/contact logic rather than a
dedicated dispatcher, matching the recovered executable.

### 10.1 State 5: possession decision

Build legal candidates:

```text
hold/dribble
short pass
long pass
cross
through ball
shot
header when already contesting an aerial ball
clearance when under defensive pressure
```

For each candidate:

```text
utility = tactical_weight
        * action_strength
        * target_availability
        * territorial_value
        * pressure_modifier
        * score_and_time_modifier
```

Use an RNG-weighted choice rather than always selecting the maximum. This
preserves variation while allowing tactics and attributes to matter.

### 10.2 State 13: reception and contest

At ball arrival:

1. determine whether the ball is ground or aerial;
2. collect all players able to reach it;
3. resolve jumping first for an aerial contest;
4. resolve first touch or goalkeeper handling for clean control;
5. resolve marking, tackle, interception or knock-on where challenged;
6. assign controlled, redirected, loose or dead-ball state.

The original commentary confirms branches for possession, dodge, headed-on,
interception and collection.

### 10.3 Tackles and dribbles

```text
attacker = dribbling + first_touch_context + support + energy
defender = tackling + marking_context + pressure + energy
```

First decide ball outcome. Then independently decide illegal contact severity
from hardness, tackle tactic, timing and impairment. This prevents every failed
tackle from automatically becoming a foul.

### 10.4 Aerial contests

```text
reach = jumping + arrival_position + run_up + energy
```

The highest resolved reach contacts the ball first. Then use heading accuracy
for direction and heading power for pace. A goalkeeper in a legal handling area
uses handling crosses instead of heading skills.

### 10.5 Marking and finding space

Re-evaluate target availability during movement, not only when the pass is
selected. A marked player may escape before the ball arrives; a marker may
recover and contest the reception.

## 11. Passing, crossing and interception

### Short pass

- uses short passing;
- chooses a nearby target in support space;
- normally travels on the ground;
- lower error and interception window;
- poor first touch can still produce a loose ball.

### Long pass

- uses long passing;
- targets greater distance or territory;
- may be ground or high;
- higher directional error;
- increases aerial and interception contests.

### Cross

- uses crossing;
- originates mainly from wide attacking zones;
- targets one or more box zones;
- defenders may clear, goalkeepers may collect/punch, attackers may head or
  volley.

### Interception

A player is eligible if their reachable region intersects the trajectory
before the intended receiver. Resolve arrival position, marking/awareness
context and first touch. Interception changes possession only after control;
a touch may instead deflect or leave the ball loose.

## 12. Shooting and goals

### 12.1 Attempt construction

```text
accuracy = shooting_accuracy or heading_accuracy
power = shooting_power or heading_power
set_piece = penalty_taking or free_kick_taking when applicable
```

Modify by distance, angle, pressure, body orientation, weaker foot, energy,
confidence and tactic. Preserve power and accuracy as separate values.

### 12.2 Outcome order

Resolve an attempt in this order:

1. offside or prior-foul validity;
2. shooter accuracy and initial target;
3. defender blocking/deflection;
4. post or crossbar intersection;
5. goalkeeper positioning and save contest;
6. goal-line crossing;
7. authoritative score commit;
8. possible rollback only for a subsequently detected invalid goal.

The original outcome family includes post, bar, save, block, deflection, goal,
own goal, over and wide.

### 12.3 Goalkeeper save

Use shot stopping against the on-target combination of placement and power.
Positioning changes the reachable area; it should not be folded into shot-
stopping skill. A clean save creates controlled possession. A parry creates a
new loose-ball trajectory and therefore a rebound contest.

### 12.4 Own goals

An own goal requires a defender’s material final touch to redirect a ball that
then crosses that defender’s goal line. Attribute it to the defender while
retaining the attacking action in statistics.

### 12.5 Authoritative score

Only the goal commit routine changes the match score:

```ts
function commitGoal(state: MatchState, goal: GoalEvent): void {
  state.score[goal.scoringSide] += 1;
  state.goals.push(goal);
  state.restart = createKickOff(otherSide(goal.scoringSide));
}
```

For a disallowed goal:

```text
remove or mark the goal event as disallowed
decrement exactly the side previously incremented
restore the correct restart and possession state
recalculate derived statistics from accepted events
```

Never rerun the match to “correct” a score.

## 13. Match result calculation

The result is an accumulation of accepted goal events, not a pre-match dice
roll.

```text
initial score = 0-0
run first-half ticks
half-time command window
swap attack direction
run second-half ticks

if competition requires a winner and score is level:
    run two extra-time phases
    if still level, run penalty shoot-out

final score = count of accepted, non-shootout goal events by side
```

Penalty shoot-out kicks are stored separately and do not alter the ordinary
match score.

### 13.1 Extra time and penalty-kick invariant

Extra time and penalty kicks remain part of the authoritative match engine;
the spatial rework must not bypass, approximate or move them into presentation
code. Apply this sequence consistently in batch, quick-result and watched
matches:

1. A league or other draw-allowed fixture ends after normal time, even when the
   score is level.
2. A knockout fixture that requires a winner enters two extra-time phases only
   when the ordinary score is level after normal time. The same spatial engine,
   player state, energy state and deterministic RNG stream continue; extra time
   is not a separately rolled result.
3. A two-leg tie enters extra time only when the competition service reports
   that the aggregate tie still needs a decider after the second leg.
4. If the tie is no longer level after extra time, the match ends without a
   shoot-out.
5. A penalty shoot-out begins only when the competition still requires a
   winner and the tie remains level after both extra-time phases.
6. Shoot-out kicks are emitted as `penalty_kick` events and stored in the
   separate `penalties` result. They never increment `home_goals`, `away_goals`
   or ordinary goal statistics.
7. Every kick in a shoot-out is taken at the same end of the pitch. The taker,
   defending goalkeeper, ball path and waiting players must all be projected
   around that one penalty area; the end must not alternate with the taking
   team.
8. The initial shoot-out is best of five kicks per team, with the teams taking
   alternate kicks. It ends immediately when one team has more goals than the
   other can equal with its remaining kicks. For example, 3-1 after both teams'
   fourth kicks is final because the trailing team can score at most twice.
9. If the scores are level after five kicks each, sudden death begins. Each
   sudden-death round is a complete pair of kicks, one per team. The shoot-out
   ends only after one scores and the other misses in the same pair; if both
   score or both miss, another pair is taken.

All playback modes must preserve this sequence and consume the same RNG calls.
The final result integrity check therefore validates ordinary accepted goals
against the match score and validates shoot-out totals separately.

```ts
type MatchResult = {
  home_club: string;
  away_club: string;
  home_goals: number;
  away_goals: number;
  extra_time: boolean;
  resolution: string;
  penalties: PenaltyResult | null;
  timeline: MatchEvent[];
  statistics: SideStatistics;
  goals: Goal[];
  assists: Assist[];
  cards: Card[];
  injuries: Injury[];
  substitutions: Substitution[];
  ratings: PlayerRating[];
  man_of_the_match: PlayerRating;
  final_seed: number;
  frames?: MatchFrame[];
  team_colours?: { home: ClubColours; away: ClubColours };
  diagnostics?: MatchDiagnostics;
};
```

These are the keys required by Gafferweb's existing `MatchResult::fromArray()`;
new fields are additive. Laravel must independently validate at finalization
that accepted goal events reproduce the returned score. Resumable session
chunks also carry checksums so corrupted or out-of-order frames are rejected.

For two-legged competitions, aggregate and away-goal resolution belongs to the
competition service, not the single-match engine.

## 14. Restarts

Model restarts as states with placement, taker selection and delay:

- kick-off;
- throw-in;
- corner;
- goal kick;
- free kick;
- penalty.

Procedure:

```text
1. stop live-ball movement
2. set restart side and location
3. select a legal taker using role and set-piece attributes
4. move players toward restart anchors
5. consume dead-ball delay
6. execute the restart through the normal trajectory system
```

This preserves the original architecture in which restarts are player states,
not instant score or possession changes.

## 15. Fouls, cards, offside and injuries

Contact resolution produces one of:

```text
clean win
failed challenge without foul
foul with advantage
foul and free kick
penalty offence
injury event
yellow card
second yellow / dismissal
direct dismissal
```

Advantage continues the existing live state and records the pending offence.
Offside is evaluated at pass release and applied when the offside player becomes
involved. The offside-trap tactic affects defender movement, not the law test.

A dismissed player remains absent. An injured player may continue with graded
impairment or trigger a substitution window. Legacy compatibility may use the
exact binary impairment rule: nonzero impairment halves raw action strength.
No match may emit more than three injury events in total. Once that allowance
has been reached, later injury rolls resolve as ordinary play without creating
another injury record or interruption.

## 16. Substitutions and tactical recalculation

Gafferweb currently accepts a bench of at most five players and its existing
`MatchEngine` automatically replaces the last on-pitch player with the first
bench player for each side in phase 4, recorded at minute 65. Preserve the
result payload's `substitutions` collection and the timeline fields used by the
React viewer. Treat that behaviour as a compatibility fallback, not the final
management rule.

The hard match allowance is three substitutions per team. This applies to
planned, automatic and live commands combined; the fourth request must be
rejected. When a managed player is injured after the allowance is exhausted,
pause with an explicit notification and offer the tactics window so the
remaining available players can be reorganised without another substitution.

Implement substitutions in two increments:

1. **Batch simulation:** add optional planned substitution instructions to the
   initial match request. The engine applies them at the first eligible
   stoppage at or after their requested minute. AI instructions use the same
   value object. This fits the current one-request match lifecycle.
2. **Resumable live simulation:** later pause at command windows and accept the
   command model below using career-version concurrency.

### 16.1 Command model

```ts
type SubstituteCommand = {
  commandId: string;                    // required only for resumable mode
  expectedVersion: number;
  side: 0 | 1;
  outgoingPlayerKey: number;
  incomingPlayerKey: number;
  newFormation?: FormationName;
  newSlotIndex?: number;
  submittedAtTick: number;
};
```

`PlayMatchRequest`/Laravel validates ownership and squad eligibility. The PHP
simulator validates match-state rules and applies the command only at a legal
stoppage, half-time or injury window.

### 16.2 Validation

Reject a substitution when:

- the outgoing player is not currently active;
- the incoming player is already active, dismissed, unavailable or previously
  used where return substitutions are forbidden;
- the substitution allowance is exhausted;
- the requested formation is invalid;
- goalkeeper constraints would create an illegal line-up;
- `expectedVersion`/session revision does not match current state.

### 16.3 Applying a substitution

```text
1. freeze the current dead-ball or command window
2. record the outgoing player's final energy and statistics
3. remove the outgoing live record from active selection
4. create the incoming live record from current persistent data
5. assign position, role anchor and inherited/individual tactics
6. recalculate team shape and legal action weights
7. rebuild automatic marking assignments for both teams
8. validate manual marking assignments and clear/rebind invalid pairs
9. recalculate set-piece takers if affected
10. recalculate effective-strength caches
11. increment state revision
12. emit substitution and tactical-recalculation events
13. resume from the existing restart/ball state
```

Automatic marking assignments must be updated whenever either team changes its
line-up or positions, matching the original manual.

### 16.4 What is and is not recalculated

After a substitution, recalculate:

- player effective strengths;
- formation and role anchors;
- action-selection weights;
- team-context caps;
- pressing, protection and offside lines;
- marking assignments;
- designated restart and set-piece takers;
- available receiver and challenger sets.

Do **not** recalculate:

- elapsed time;
- accepted goals;
- cards, injuries or completed statistics;
- the random history;
- actions that finished before the substitution.

The score is re-derived from accepted goal events as an integrity check, but
historic goals are never rerolled. An in-progress dead-ball restart may select
a new taker; an in-flight live ball must finish before a normal substitution is
applied.

### 16.5 Live tactics window

Opening tactics pauses playback. The manager may choose any supported
formation, change all seven team instructions (`positioning`, `possession`,
`passing`, `aggression`, `defence`, `offside` and `marking`) and swap active
players between the eleven slots displayed for that formation. Applying the
change updates role anchors, tactical weights, marking assignments and the
remaining simulation only; it never rewrites completed actions. The same
window remains available after an injury when the substitution allowance is
exhausted.

## 17. Quick result and watched match

All Gafferweb playback modes call the same simulation. In the existing batch
flow, the engine completes first and `TimelineProjector::forMode()` filters the
returned timeline. Preserve that rule.

```text
full: retain all material events and the frame stream
key-actions: retain selected actions and their referenced frame ranges
critical-only: retain goals, dismissals, injuries and decisive moments
instant: omit playback frames and show the completed report immediately
```

No playback mode may change RNG consumption or the result. When resumable match
sessions are introduced, only an explicitly interactive mode pauses at command
windows; `instant` advances straight through with preplanned/AI decisions.

## 18. Match events and frontend playback

```ts
type MatchEvent = {
  action_id: string;
  previous_action_id: string | null;
  phase: number;
  minute: number;
  simulation_tick: number;
  side: "home" | "away";
  outcome: string;
  importance: "routine" | "promising" | "major" | "critical";
  player_key: number;
  player_name: string;
  secondary_player_key?: number;
  actor_position?: PercentVector;
  ball_from?: PercentVector;
  ball_to?: PercentVector;
  player_positions?: Record<number, PercentVector>;
  frame_start?: number;
  frame_end?: number;
  metadata?: Record<string, unknown>;
};
```

This retains the event vocabulary already produced by `MatchEngine` and
consumed by `MatchViewer`. Extend it; do not replace all existing report fields
with an unrelated event envelope.

For smooth ball and player motion, add a compact frame stream alongside the
material timeline:

```ts
type MatchFrame = {
  tick: number;
  match_second: number;
  phase: number;
  ball: {
    x: number; y: number; z: number;
    state: "controlled" | "in-flight" | "loose" | "dead";
    controlling_player_key: number | null;
  };
  players: Array<{
    player_key: number;
    x: number; y: number;
    facing: number;
    state: number;
    energy: number;
    assigned_role: "GK" | "LB" | "CB" | "RB" | "SW" | "DM" |
      "LM" | "CM" | "RM" | "AM" | "LW" | "RW" | "CF" | "ST";
  }>;
};
```

The engine simulates in fixed-point pitch units, but the public projector may
continue exposing 0..100 coordinates. Frames may use integer delta encoding
from the previous frame. Material events reference `frame_start` and
`frame_end`; React interpolates only between authoritative frames.

### 18.1 Pitch markers and position labels

The live pitch must not show permanent player names. Each player is a compact,
team-coloured marker containing the abbreviation of the **currently assigned
role**, not necessarily the player's natural position:

```text
GK  LB  CB  RB  SW  DM  LM  CM  RM  AM  LW  RW  CF  ST
```

The abbreviation comes from the active formation slot and changes immediately
after a formation change or positional substitution. Names remain available in
commentary, the selected-player detail, substitution controls and an accessible
`aria-label`, but not as persistent text on the pitch.

Marker requirements:

- primary team colour supplies the fill;
- secondary colour supplies the border, stripe or inset;
- the label uses whichever of black or white gives the better contrast;
- goalkeeper markers use the same positional label rule (`GK`) and may use the
  goalkeeper colour when supplied;
- home and away markers must also differ by border/pattern, so colour is not
  the only distinction;
- an active, booked, injured or commentary-referenced player receives a small
  icon/outline without replacing the position abbreviation;
- marker dimensions remain stable when the assigned role changes.

### 18.2 Club colours and source-data status

Add colours to Gafferweb's club value inside `world['clubs']`:

```php
[
    'colours' => [
        'primary' => '#RRGGBB',
        'secondary' => '#RRGGBB',
        'accent' => '#RRGGBB',
        'goalkeeper' => '#RRGGBB',
        'pattern' => 'solid|halves|stripes|hoops|sash',
        'source' => 'legacy-dat|curated|generated',
    ],
]
```

Expose the resolved match colours additively in the report:

```ts
team_colours: {
  home: ClubColours;
  away: ClubColours;
};
```

Resolve a clash before simulation and store the resolved colours in the match
result/session snapshot. The viewer must not recalculate them independently.

The legacy database does contain strip information. Evidence: `ALTER.EXE`
allows team strips to be edited and contains the validation message “You
cannot have 2 strips the same colour”. Therefore the `.DAT` files necessarily
carry colour/strip codes. However, the current CSV parser has not yet decoded
their exact offsets or the DOS palette-code mapping. The existing team CSVs do
**not** currently contain reliable colours.

The supplied `ENGL-95.DAT` team-information screenshots clarify the model:
each club displays **three separate single-colour strip icons**. They are best
represented initially as `strip_1`, `strip_2` and `strip_3`; do not call them
primary/secondary components of one shirt. Their exact match use—home, change
and goalkeeper/third strip—must be verified in the executable.

| Club | Strip 1, observed | Strip 2, observed | Strip 3, observed | Evidence |
|---|---|---|---|---|
| Chelsea | ochre/gold | dark red | white | screenshot 16:04:58 |
| Manchester Utd | red/orange | yellow/olive | white | screenshot 16:05:20 |
| Manchester City | cyan | dark brown/red | yellow | screenshot 16:05:35 |
| Liverpool | red/pink | olive/yellow | bright yellow | screenshot 16:06:00 |
| Tottenham H | white/light grey | blue | cyan | screenshot 16:06:26 |
| Everton | blue | white/light grey | yellow | screenshot 16:06:45 |

These descriptions are visual evidence, not yet palette IDs. Screenshot colour
capture, CRT/shader processing and DOS palette intensity can make two distinct
codes look similar, so do not collapse `yellow/olive`, `yellow` and `gold`
without a byte-level comparison.

#### Curated implementation baseline

Until the legacy strip codes are fully decoded, use the following explicit
home/away baseline. These are product decisions supplied for the modern game,
not claims about the exact contents of the `.DAT` files.

| Club | Home | Away |
|---|---|---|
| Manchester Utd | Red | White |
| Liverpool | Red | Yellow |
| Chelsea | Blue | Yellow |
| Everton | Blue | Red |
| Arsenal | Red | White |
| Rangers | Blue | Orange |
| Real Madrid | White | Black |
| Barcelona | Blue | Orange |
| Tottenham H | White | Blue |
| Celtic | Green | White |

Use canonical source club names as the lookup keys (`Manchester Utd` and
`Tottenham H` match the imported database names). A renamed human-controlled
club retains the colours associated with its `source_name` unless the game
later exposes a club-colour editor.

Recommended initial web palette:

```php
const CLUB_COLOUR_PALETTE = [
    'Red' => '#D62828',
    'White' => '#F4F1DE',
    'Yellow' => '#F6C945',
    'Blue' => '#2457C5',
    'Orange' => '#F28C28',
    'Black' => '#171717',
    'Green' => '#16834A',
];
```

The palette names are the stable domain values; hex codes are presentation
defaults and may be adjusted for contrast. When both selected strips clash,
the away team changes strip first. If the baseline has no suitable alternative,
generate a high-contrast fallback and record `source: generated` in the match
snapshot.

Use this legacy-shaped storage before resolving colours for a particular
fixture:

```php
'strips' => [
    ['legacy_code' => 0, 'colour' => '#RRGGBB'],
    ['legacy_code' => 0, 'colour' => '#RRGGBB'],
    ['legacy_code' => 0, 'colour' => '#RRGGBB'],
],
```

The match colour resolver selects one strip for each team, prevents a clash,
and then produces the viewer-facing `ClubColours`. This preserves all three
legacy values instead of losing information during import.

Recover them with a controlled-difference test against a disposable copy:

1. save the file without changing a strip and verify it remains equivalent;
2. change exactly one colour for one known club in `ALTER.EXE`;
3. binary-diff before and after to identify the club-indexed byte;
4. repeat for primary and secondary colours and for several palette entries;
5. repeat with another club to prove record stride/indexing;
6. map every editor colour code to a fixed sRGB value approximating the DOS
   palette;
7. export raw codes, resolved hex values and evidence status in `teams.csv`.

Until that mapping is verified, use curated club colours or a deterministic,
contrast-checked generated pair and mark `source` accordingly. Never infer a
legacy colour solely from the club name.

Material event types include:

```text
phase_started, frame, possession_changed, pass_started, reception,
interception, challenge, foul, advantage, offside, card, injury,
shot, save, post, bar, goal_provisional, goal_awarded, goal_disallowed,
restart_prepared, substitution_requested, substitution_applied,
tactics_changed, half_time, full_time, extra_time, penalty_kick
```

React interpolates player and ball positions between frames. It does not infer
possession or decide outcomes. Commentary is rendered from structured events,
allowing the original 68 commentary phrases or modern localization.

## 19. Laravel API

### 19.1 Preserve the current command first

```text
POST /api/v1/careers/{career}/matches
```

Continue accepting the existing fields: `fixture_index`, eleven `starting`
keys, up to five `bench` keys, supported `formation`, tactics, individual
tactics, playback mode and `expected_version`. Add these optional fields for
the batch-compatible spatial implementation:

```php
'planned_substitutions' => ['sometimes', 'array', 'max:3'],
'planned_substitutions.*.outgoing_player_key' => ['required', 'integer'],
'planned_substitutions.*.incoming_player_key' => ['required', 'integer'],
'planned_substitutions.*.earliest_minute' => ['required', 'integer', 'min:1', 'max:120'],
'planned_substitutions.*.new_formation' => ['sometimes', 'string'],
'planned_substitutions.*.new_slot_index' => ['sometimes', 'integer', 'min:0', 'max:10'],
```

### 19.2 Add resumable matches for the upgraded viewer

Once interactive tactics and substitutions are required, add:

```text
POST /api/v1/careers/{career}/match-sessions
GET  /api/v1/careers/{career}/match-sessions/{session}
POST /api/v1/careers/{career}/match-sessions/{session}/advance
POST /api/v1/careers/{career}/match-sessions/{session}/commands
POST /api/v1/careers/{career}/match-sessions/{session}/finalize
```

`start` validates the lineup and creates a transient match session from a
career snapshot. `advance` runs until the next material event, requested frame
budget or command window. `commands` accepts tactics and substitutions.
`finalize` calls the existing post-match portion of `PlayMatchService` in one
database transaction and commits the career version exactly once.

Commands are idempotent by `command_id` and use both `expected_match_revision`
and the career `expected_version`. Never accept a client-supplied score, tick,
energy value, RNG state or outcome.

Polling is sufficient initially. SSE can later publish:

```text
private-career.{careerId}.match.{matchId}.events
private-career.{careerId}.match.{matchId}.frames
private-career.{careerId}.match.{matchId}.command-status
```

## 20. Persistence model

Gafferweb currently persists a versioned career snapshot rather than normalized
football tables. Keep the completed report in the existing snapshot locations
(`match_reports` and friendly reports). Do not normalize every historical
frame into permanent relational rows.

For the resumable viewer, add only transient match-session persistence:

```text
match_sessions
  id, career_id, fixture_index, career_version,
  engine_version, ruleset_version, seed, final_seed,
  status, revision, current_tick, home_score, away_score,
  state_blob, event_cursor, started_at, expires_at, finalized_at

match_session_commands
  id, match_session_id, command_id, expected_revision,
  type, payload_json, status, applied_tick, rejection_reason,
  created_at, updated_at

match_session_chunks
  match_session_id, sequence, first_tick, last_tick,
  events_json, frames_blob, checksum
```

`state_blob` contains the serializable PHP engine state, including RNG state,
clock, live players, ball, tactics, substitutions and score. Store a chunk at
material boundaries, not one row per tick. On finalization, project the compact
public `MatchResult`, execute existing development/fitness/season services and
commit it through `SnapshotService`. Delete or expire bulky frame chunks after
the report retention window.

## 21. Laravel domain modules

```text
app/Domain/Football/Match/
  SpatialMatchEngine.php              implements MatchSimulator
  MatchState.php                      extend, do not duplicate
  MatchClock.php
  LivePlayer.php                      compatibility bytes + spatial fields
  BallState.php
  Pitch.php
  FormationShape.php
  MovementResolver.php
  ActionSelector.php                  existing weighted selector
  ContestResolver.php                 existing proportional contest
  AttemptResolver.php                 existing ordered shot resolution
  DisciplineResolver.php
  RestartResolver.php
  SubstitutionResolver.php
  MatchEvent.php
  MatchFrame.php
  MatchResult.php                     preserve required payload keys
  Legacy/LegacyAbilityCalculator.php  existing exact arithmetic
  Legacy/LegacyLookupTables.php       existing recovered tables
```

Retain `TeamStrengthCalculator` as lineup diagnostics and coarse calibration;
do not use its unit total as a replacement for per-action player contests.
Retain `PlayerSkillProfile`, `FormationRoles`, `PositionSuitability`,
`TeamTactics`, `SeededRandom` and `TimelineProjector` as upstream services.

The React implementation stays in the existing frontend. Extend
`MatchViewer.tsx` and `matchPlayback.ts`; do not build a second frontend. Add
generated API types for `MatchFrame`, session state and commands. Keep outcome
resolution independent from wording and animation.

## 22. Reference tick pseudocode

```text
public function advanceOneTick(MatchState $state, array $commands): TickOutput
{
  applyCommandsAllowedAtCurrentWindow(state, commands);

  if (state.deadBallDelay > 0) {
    movePlayersToRestartShape(state);
    state.deadBallDelay--;
    return emitFrameAndMaterialEvents(state);
  }

  updateBall(state);
  selectActiveAndSecondaryPlayers(state);
  updateTeamPhaseAndShape(state);

  for (const player of state.livePlayers) {
    updateDesiredPosition(state, player);
    movePlayerOneTick(state, player);
    updateEnergyAndActivity(state, player);
  }

  dispatchActivePlayerState(state);
  resolveBoundaryAndRestartConditions(state);
  advanceMatchClock(state);
  validateScoreAgainstAcceptedGoals(state);

  return emitFrameAndMaterialEvents(state);
}
```

## 23. Conformance and simulation tests

### Legacy arithmetic

- all 308 role/action mappings match the extracted CSV;
- all 352 valid profile values match the extracted CSV;
- impairment halves raw strength with integer truncation;
- first-side boost adds exactly `floor(value/16)`;
- effective strength never falls below one;
- goal award increments one side exactly once;
- disallowed goal restores the prior score.

### Movement

- the same seed and commands produce identical coordinates and events;
- the ball does not teleport during live play;
- players cannot exceed movement bounds in one tick;
- direction reversal at half-time preserves neutral coordinates;
- full-pitch defence presses earlier and costs more energy than half-pitch;
- man marking tracks assigned opponents and costs more movement than zonal;
- offside trap advances the defensive line and creates breakaway risk when it
  fails.

### Tactics and attributes

- the same formation, line-up, tactics and seed reproduce the same tactical
  profile, discarded attacks and result;
- a passive `3-4-3-standard` front three receives the documented midfield,
  attack, chance-creation and coherence penalties;
- over identical seeded samples, a supported front three creates materially
  more shots, goals and positive results than the passive calibration case;
- a lone central forward loses attacking effectiveness when repeatedly served
  by long passes without wide attackers;
- contradictory deep-line/full-press and deep-line/offside-trap instructions
  reduce defensive coherence and increase exposure;
- contradictory push-forward/half-pitch and push-forward/play-safe instructions
  reduce attacking support, chance creation and coherence;
- `5-3-2` and `5-4-1` gain their intended defensive benefit in a compact
  half-pitch low block and lose effectiveness when pushed forward;
- man marking penalises a three-player back line, while zonal marking does not
  create that formation conflict;
- short passing selects shorter targets and produces less error than long
  passing at equal skill;
- one-touch reduces possession delay;
- tackling compares tackling/dribbling before discipline severity;
- marking is opposed by finding space;
- aerial reach uses jumping before heading direction/power;
- goalkeeper cross handling differs from shot stopping;
- hard tackling increases win probability and foul/injury/card risk.

### Substitutions

- an incoming player cannot already be active;
- substitutions are idempotent;
- stale revisions are rejected;
- automatic marking is rebuilt after a line-up change;
- completed goals and actions remain unchanged;
- strength, shape, set-piece takers and action weights are recalculated;
- score equals accepted goal events before and after substitution.

### Results

- watched and quick modes produce the same result for identical inputs;
- ordinary goals and shoot-out kicks remain separate;
- replay from session state and commands reproduces the final seed and result;
- Laravel refuses finalization when score and accepted goals disagree.
- the new result still satisfies every key required by `MatchResult::fromArray`;
- current playback modes differ only in projection, never simulation;
- old saved reports remain readable by the React report and viewer paths.

## 24. Implementation phases

### Phase 1: compatibility foundation

- place `SpatialMatchEngine` behind the existing `MatchSimulator` interface;
- reuse `SeededRandom`, recovered lookup services, `MatchClock`, 22
  `LivePlayer` records, action states and score commit/rollback;
- preserve the current `MatchResult` keys, timeline vocabulary and final seed;
- add golden tests comparing current API/report shapes.

### Phase 2: spatial simulation

- fixed-point pitch, role anchors and formation phases;
- controlled, in-flight, loose and dead ball states;
- player movement, energy and active-player selection;
- add frame projection to the result and update the existing React viewer.

### Phase 3: football actions

- passing, crossing, reception, marking, tackling and aerial contests;
- shots, blocks, saves, rebounds and own goals;
- restarts, fouls, advantage, offside, cards and injuries.

### Phase 4: management interaction

- first add planned substitutions to the existing batch request;
- then add match sessions, command windows and idempotent live commands;
- retain tactics and individual overrides using current value names;
- finalize through the existing career transaction and snapshot services.

### Phase 5: calibration

- run thousands of seeded matches;
- compare goal, shot, card, injury, possession and pass distributions;
- calibrate only modern-policy constants;
- never alter recovered exact tables merely to hit a preferred distribution.

## 25. Known limits

The following original details remain unresolved and should stay configurable:

- exact semantic mapping of every action ID to every recovered slot;
- original contest thresholds and RNG implementation;
- precise meanings of several context bytes;
- exact movement coordinate scale and per-state movement increments;
- exact foul, card, injury, advantage and offside probabilities.

This specification intentionally supplies modern spatial and service-layer
policies for those gaps. It preserves the original engine’s key character:
live movement, per-player skills, roles and tactics drive individual actions;
individual actions produce the match result.

## 26. Supporting files

- `TWO_NIL_MATCH_ENGINE_FULL_SPEC.md`: address-level legacy reconstruction.
- `MATCH_ENGINE_PLAYER_INPUTS.md`: recovered attribute calculation.
- `MATCH_ENGINE_CORE_LOOP.md`: verified simulation loop and live records.
- `MATCH_ENGINE_EVENT_MODEL.md`: action states and commentary outcomes.
- `PLAYER_DEVELOPMENT_SPEC.md`: career ability and development.
- `match_role_action_map.csv`: exact 14 × 22 lookup table.
- `match_attribute_patterns.csv`: exact 16 × 22 profile table.
- `match_engine_reference.py`: executable arithmetic reference.
