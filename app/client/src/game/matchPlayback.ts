export type GoalType =
  | "cross-from-left"
  | "cross-from-right"
  | "run-and-shot"
  | "left-wing-overlap"
  | "right-wing-overlap"
  | "central-combination-run"
  | "central-combination-shot"
  | "long-ball"
  | "direct-free-kick-left"
  | "direct-free-kick-centre"
  | "direct-free-kick-right"
  | "penalty"
  | "interplay";

export type GoalSequenceStep = Readonly<{
  action: string;
  from_player_key: number;
  from_player_name: string;
  to_player_key: number | null;
  to_player_name: string | null;
}>;

export type MatchAction = Readonly<{
  action_id: string;
  simulation_tick?: number;
  commentary_id?: number;
  phase?: number;
  minute: number;
  period: string;
  side: "home" | "away";
  club_name: string;
  player_name: string;
  replaced_player_name?: string | null;
  zone: string;
  restart: string | null;
  outcome: string;
  importance: "routine" | "promising" | "major" | "critical";
  commentary: string;
  actor_position?: PitchPoint;
  ball_from?: PitchPoint;
  ball_to?: PitchPoint;
  player_positions?: readonly EnginePlayerPosition[];
  frame_start?: number;
  play_frame_start?: number;
  frame_end?: number;
  spatial_action?: string;
  secondary_player_name?: string | null;
  possession_result?: "retained" | "intercepted";
  penalty_kick_number?: number;
  penalty_round?: number;
  penalty_sudden_death?: boolean;
  penalty_miss_type?: "saved" | "post" | "crossbar" | "over" | "wide";
  penalty_rebound_to?: PitchPoint;
  penalties_home?: number;
  penalties_away?: number;
  goal_type?: GoalType;
  goal_type_label?: string;
  goal_sequence?: readonly GoalSequenceStep[];
  chance_type?: GoalType;
  chance_type_label?: string;
  chance_sequence?: readonly GoalSequenceStep[];
}>;

export type PitchPoint = Readonly<{ x: number; y: number }>;
export type Choreography = Readonly<{
  actor: PitchPoint;
  ball: PitchPoint;
  target: PitchPoint;
  camera: PitchPoint;
  label: string;
}>;

export type PlayerPitchPosition = Readonly<{
  x: number;
  y: number;
}>;

export type EnginePlayerPosition = PlayerPitchPosition &
  Readonly<{
    player_key?: number;
    player_name: string;
    assigned_role?: string;
    side: "home" | "away";
    active: boolean;
    energy?: number;
    state?: number;
  }>;

export type MatchFramePlayer = PlayerPitchPosition &
  Readonly<{
    player_key?: number;
    player_name?: string;
    side?: "home" | "away";
    facing: number;
    state: number;
    energy: number;
    assigned_role: string;
    moving?: boolean;
  }>;

export type MatchFrame = Readonly<{
  tick: number;
  match_second: number;
  phase: number;
  ball: PitchPoint &
    Readonly<{
      z: number;
      state: string;
      action?: string;
      start_x?: number;
      start_y?: number;
      controlling_player_key: number | null;
    }>;
  players: readonly MatchFramePlayer[];
}>;

export type MatchFrameIdentity = Readonly<{
  player_name: string;
  assigned_role: string;
  side: "home" | "away";
}>;

export type PackedMatchFrame = Readonly<
  Omit<MatchFrame, "players"> & {
    players: readonly number[];
    players_packed: true;
  }
>;

function isPackedMatchFrame(
  frame: MatchFrame | PackedMatchFrame,
): frame is PackedMatchFrame {
  return (
    typeof frame === "object" &&
    frame !== null &&
    (frame as PackedMatchFrame).players_packed === true
  );
}

function isFiniteNumber(value: unknown): value is number {
  return typeof value === "number" && Number.isFinite(value);
}

function boundedPitchCoordinate(value: number, fallback: number): number {
  return isFiniteNumber(value) ? clamp(value, 0, 100) : fallback;
}

function normaliseFramePlayer(
  player: MatchFramePlayer,
): MatchFramePlayer | null {
  if (!isFiniteNumber(player.x) || !isFiniteNumber(player.y)) return null;

  return {
    ...player,
    x: boundedPitchCoordinate(player.x, 50),
    y: boundedPitchCoordinate(player.y, 50),
    facing: isFiniteNumber(player.facing) ? player.facing : 0,
    state: isFiniteNumber(player.state) ? player.state : 0,
    energy: isFiniteNumber(player.energy) ? player.energy : 100,
  };
}

function normaliseMatchFrame(frame: MatchFrame): MatchFrame {
  const players = Array.isArray(frame.players)
    ? frame.players
        .map((player) =>
          player && typeof player === "object"
            ? normaliseFramePlayer(player)
            : null,
        )
        .filter((player): player is MatchFramePlayer => player !== null)
    : [];
  const ball = frame.ball ?? {
    x: 50,
    y: 50,
    z: 0,
    state: "dead",
    controlling_player_key: null,
  };

  return {
    ...frame,
    ball: {
      ...ball,
      x: boundedPitchCoordinate(ball.x, 50),
      y: boundedPitchCoordinate(ball.y, 50),
      z: isFiniteNumber(ball.z) ? Math.max(0, ball.z) : 0,
    },
    players,
  };
}

export function unpackMatchFrames(
  frames: readonly (MatchFrame | PackedMatchFrame)[] | undefined,
  identities: readonly MatchFrameIdentity[] | undefined,
): readonly MatchFrame[] | undefined {
  if (!Array.isArray(frames)) return undefined;

  return frames.flatMap((frame): MatchFrame[] => {
    const unpacked = unpackMatchFrame(frame, identities);
    return unpacked ? [unpacked] : [];
  });
}

function unpackMatchFrame(
  frame: MatchFrame | PackedMatchFrame | undefined,
  identities: readonly MatchFrameIdentity[] | undefined,
): MatchFrame | null {
  if (!frame || typeof frame !== "object") return null;
  if (!isPackedMatchFrame(frame)) return normaliseMatchFrame(frame);

  const players: MatchFramePlayer[] = [];
  const packedPlayers = Array.isArray(frame.players) ? frame.players : [];
  for (let index = 0; index < packedPlayers.length; index += 5) {
    const identityIndex = packedPlayers[index];
    const x = packedPlayers[index + 1];
    const y = packedPlayers[index + 2];
    const state = packedPlayers[index + 3];
    const energy = packedPlayers[index + 4];
    if (
      !Number.isInteger(identityIndex) ||
      !isFiniteNumber(x) ||
      !isFiniteNumber(y) ||
      !isFiniteNumber(state) ||
      !isFiniteNumber(energy)
    ) {
      continue;
    }
    const identity = Array.isArray(identities)
      ? identities[identityIndex]
      : undefined;
    if (
      !identity ||
      typeof identity.player_name !== "string" ||
      typeof identity.assigned_role !== "string" ||
      !["home", "away"].includes(identity.side)
    ) {
      continue;
    }
    const endsSwapped = [4, 5, 6, 8].includes(frame.phase);
    players.push({
      // The API replaces its private player key with this stable identity
      // index. Keep it as a replay-local key so interpolation never falls
      // back to player names, which are not guaranteed to be unique.
      player_key: identityIndex,
      player_name: identity.player_name,
      assigned_role: identity.assigned_role,
      side: identity.side,
      x: boundedPitchCoordinate(x, 50),
      y: boundedPitchCoordinate(y, 50),
      facing: (identity.side === "home") !== endsSwapped ? 0 : 180,
      state,
      energy,
    });
  }

  const { players_packed: _playersPacked, ...unpackedFrame } = frame;
  return normaliseMatchFrame({ ...unpackedFrame, players });
}

export function frameIdentityKey(
  identities: readonly MatchFrameIdentity[] | undefined,
  side: "home" | "away",
  playerName: string,
  occurrence = 0,
): number | undefined {
  if (!Array.isArray(identities)) return undefined;

  let matched = 0;
  for (const [index, identity] of identities.entries()) {
    if (identity.side !== side || identity.player_name !== playerName) continue;
    if (matched === occurrence) return index;
    matched++;
  }

  return undefined;
}

export type PlaybackLineupPlayer = Readonly<{
  name: string;
  engine_name?: string;
}>;

export function engineIdentityName(player: PlaybackLineupPlayer): string {
  return player.engine_name ?? player.name;
}

export function substitutePlaybackPlayer<T extends PlaybackLineupPlayer>(
  lineup: readonly T[],
  outgoingName: string,
  replacement: T,
): T[] {
  return lineup.map((player) =>
    player.name === outgoingName
      ? { ...replacement, engine_name: engineIdentityName(player) }
      : player,
  );
}

export type InterpolatedMatchFrame = Readonly<{
  ball: MatchFrame["ball"];
  players: readonly MatchFramePlayer[];
}>;

export type ActionPlayKind = "pass" | "shot" | "carry" | "duel" | "restart";

function lerp(from: number, to: number, progress: number): number {
  const safeFrom = isFiniteNumber(from) ? from : isFiniteNumber(to) ? to : 0;
  const safeTo = isFiniteNumber(to) ? to : safeFrom;
  return safeFrom + (safeTo - safeFrom) * progress;
}

function movementFacing(from: MatchFramePlayer, to: MatchFramePlayer): number {
  const deltaX = to.x - from.x;
  const deltaY = to.y - from.y;
  if (Math.abs(deltaX) >= Math.abs(deltaY)) return deltaX < 0 ? 180 : 0;
  return deltaY < 0 ? 270 : 90;
}

function framePlayerId(player: MatchFramePlayer): string {
  return player.player_key !== undefined
    ? `key:${player.player_key}`
    : `name:${player.side ?? "unknown"}:${player.player_name ?? "unknown"}`;
}

export function interpolateActionFrame(
  frames: readonly (MatchFrame | PackedMatchFrame)[] | undefined,
  action: MatchAction,
  progress: number,
  identities?: readonly MatchFrameIdentity[],
): InterpolatedMatchFrame | null {
  if (
    !frames?.length ||
    action.frame_start === undefined ||
    action.frame_end === undefined
  ) {
    return null;
  }

  const start = clamp(action.frame_start, 0, frames.length - 1);
  const end = clamp(action.frame_end, start, frames.length - 1);
  const playStart = clamp(action.play_frame_start ?? start, start, end);
  const boundedProgress = clamp(progress, 0, 1);
  const buildUpShare = playStart > start ? 0.18 : 0;
  const position =
    buildUpShare > 0 && boundedProgress < buildUpShare
      ? start + (boundedProgress / buildUpShare) * (playStart - start)
      : playStart +
        ((boundedProgress - buildUpShare) / Math.max(0.01, 1 - buildUpShare)) *
          (end - playStart);
  // Keep compact API frames compact in memory. Expanding a whole match into
  // thousands of player objects can make mobile browsers reload the page.
  const left = unpackMatchFrame(frames[Math.floor(position)], identities);
  const right = unpackMatchFrame(
    frames[Math.min(end, Math.ceil(position))],
    identities,
  );
  if (!left || !right) return null;
  const fraction = position - Math.floor(position);
  const rightPlayers = new Map(
    right.players.map((player) => [framePlayerId(player), player]),
  );

  return {
    ball: {
      ...right.ball,
      x: lerp(left.ball.x, right.ball.x, fraction),
      y: lerp(left.ball.y, right.ball.y, fraction),
      z: lerp(left.ball.z, right.ball.z, fraction),
    },
    players: left.players.map((player) => {
      const next = rightPlayers.get(framePlayerId(player)) ?? player;
      const moving = Math.hypot(next.x - player.x, next.y - player.y) > 0.008;
      return {
        ...next,
        x: lerp(player.x, next.x, fraction),
        y: lerp(player.y, next.y, fraction),
        facing: moving ? movementFacing(player, next) : next.facing,
        energy: lerp(player.energy, next.energy, fraction),
        moving,
      };
    }),
  };
}

export function isScoringOutcome(outcome: string): boolean {
  return outcome === "goal" || outcome === "own-goal";
}

const goalTypeLabels: Record<GoalType, string> = {
  "cross-from-left": "Cross from the left",
  "cross-from-right": "Cross from the right",
  "run-and-shot": "Run and shot",
  "left-wing-overlap": "Left-wing overlap",
  "right-wing-overlap": "Right-wing overlap",
  "central-combination-run": "Central combination and run",
  "central-combination-shot": "Central combination and shot",
  "long-ball": "Long ball into the area",
  "direct-free-kick-left": "Direct free kick from the left",
  "direct-free-kick-centre": "Direct free kick from the centre",
  "direct-free-kick-right": "Direct free kick from the right",
  penalty: "Penalty",
  interplay: "Passing interplay",
};

export function isPenaltyAttempt(action: MatchAction): boolean {
  return (
    action.chance_type === "penalty" ||
    action.outcome.startsWith("penalty-kick-")
  );
}

export function goalTypeLabel(action: MatchAction): string | null {
  if (!isScoringOutcome(action.outcome)) return null;
  return chanceTypeLabel(action);
}

export function chanceTypeLabel(action: MatchAction): string | null {
  if (action.chance_type_label?.trim()) return action.chance_type_label;
  if (action.goal_type_label?.trim()) return action.goal_type_label;
  const type = action.chance_type ?? action.goal_type;
  return type ? goalTypeLabels[type] : null;
}

export function outcomeWaitsForMovement(outcome: string): boolean {
  return isScoringOutcome(outcome) || outcome.startsWith("penalty-kick-");
}

export function actionMovementProgress(
  outcome: string,
  elapsedProgress: number,
): number {
  if (outcome.startsWith("penalty-kick-")) {
    return clamp(elapsedProgress, 0, 1);
  }
  const movementShare = isScoringOutcome(outcome)
    ? 0.52
    : outcomeWaitsForMovement(outcome)
      ? 0.68
      : 1;
  return clamp(elapsedProgress / movementShare, 0, 1);
}

export function startsAtFullTime(actions: readonly MatchAction[]): boolean {
  return actions.length === 0;
}

export function activeInjuredPlayer(
  action: MatchAction,
  activePlayerNames: readonly string[],
): string | null {
  if (activePlayerNames.length === 0) return null;
  if (activePlayerNames.includes(action.player_name)) return action.player_name;
  return null;
}

export function isManagedInjury(
  action: MatchAction,
  managedSide: "home" | "away",
): boolean {
  return action.outcome === "injury" && action.side === managedSide;
}

export function managedMatchSide(
  homeClub: string,
  awayClub: string,
  managedClub: string,
): "home" | "away" | null {
  if (homeClub === managedClub) return "home";
  if (awayClub === managedClub) return "away";
  return null;
}

export function actionDelay(
  outcome: string,
  speed: number,
  reducedMotion: boolean,
  importance: MatchAction["importance"] = "routine",
): number {
  if (isScoringOutcome(outcome)) return reducedMotion ? 2000 : 4200;
  if (outcomeWaitsForMovement(outcome)) return reducedMotion ? 2000 : 3200;
  if (importance === "critical") return 2000;
  if (reducedMotion || speed === 16) return 120;
  return 2000 / speed;
}

const zoneX: Record<string, number> = {
  "defensive third": 27,
  "middle third": 50,
  "attacking third": 72,
  "penalty area": 88,
};

function hash(text: string) {
  let value = 2166136261;
  for (const character of text) {
    value ^= character.charCodeAt(0);
    value = Math.imul(value, 16777619);
  }
  return value >>> 0;
}

function clamp(value: number, minimum: number, maximum: number) {
  return Math.max(minimum, Math.min(maximum, value));
}

export function managedFormationPosition(
  enginePosition: PlayerPitchPosition,
  formationAnchor: PlayerPitchPosition,
): PlayerPitchPosition {
  return {
    x: clamp(enginePosition.x, 2, 98),
    y: clamp(enginePosition.y * 0.45 + formationAnchor.y * 0.55, 2, 98),
  };
}

function roleUnit(role: string) {
  const normalized = role.toLowerCase();
  if (normalized === "gk" || normalized.includes("goalkeeper"))
    return "goalkeeper";
  if (["lb", "cb", "rb"].includes(normalized) || normalized.includes("back"))
    return "defence";
  if (
    ["dm", "lm", "cm", "rm", "am"].includes(normalized) ||
    normalized.includes("midfield")
  )
    return "midfield";
  return "attack";
}

function pointBetween(
  from: PlayerPitchPosition,
  to: PlayerPitchPosition,
  progress: number,
): PlayerPitchPosition {
  const bounded = clamp(progress, 0, 1);
  return {
    x: lerp(from.x, to.x, bounded),
    y: lerp(from.y, to.y, bounded),
  };
}

const shotOutcomes = new Set([
  "goal",
  "own-goal",
  "save",
  "shot",
  "wide",
  "over",
  "post",
  "crossbar",
  "blocked",
  "deflected",
  "penalty",
]);

export function actionPlayKind(
  action: MatchAction,
  liveBallAction?: string,
): ActionPlayKind {
  const spatialAction = liveBallAction ?? action.spatial_action;
  if (
    liveBallAction &&
    ["short-pass", "long-pass", "high-ball", "cross", "clearance"].includes(
      liveBallAction,
    )
  ) {
    return "pass";
  }
  if (liveBallAction === "shot") return "shot";
  if (liveBallAction === "run") return "carry";
  if (
    shotOutcomes.has(action.outcome) ||
    spatialAction === "attempt" ||
    spatialAction === "shot"
  ) {
    return "shot";
  }
  if (
    ["short-pass", "long-pass", "high-ball", "cross", "clearance"].includes(
      spatialAction ?? "",
    ) ||
    ["pass", "cross", "clearance"].includes(action.outcome)
  ) {
    return "pass";
  }
  if (
    spatialAction === "run" ||
    ["carry", "build-up"].includes(action.outcome)
  ) {
    return "carry";
  }
  if (action.restart !== null) return "restart";
  return "duel";
}

/**
 * Older stored reports deliberately omit their frame stream. Keep those
 * replays alive by animating the same authoritative action coordinates rather
 * than displaying the ball at its destination for the whole incident.
 */
export function fallbackActionBallPosition(
  action: MatchAction,
  progress: number,
): PitchPoint {
  const motion = choreography(action);
  const from = action.ball_from ?? action.actor_position ?? motion.actor;
  const to = action.ball_to ?? motion.target;
  const bounded = clamp(progress, 0, 1);
  const eased = bounded * bounded * (3 - 2 * bounded);

  return pointBetween(from, to, eased);
}

/**
 * Supply restrained off-ball movement when a legacy replay has no engine
 * frames. New matches use the full simulation positions instead.
 */
export function fallbackPlayerPosition(
  base: PlayerPitchPosition,
  side: "home" | "away",
  active: boolean,
  goalkeeper: boolean,
  index: number,
  action: MatchAction,
  progress: number,
): PlayerPitchPosition {
  if (goalkeeper || action.outcome.startsWith("penalty-kick-")) return base;

  const bounded = clamp(progress, 0, 1);
  const ball = fallbackActionBallPosition(action, bounded);
  const attacking = side === action.side;
  const direction =
    ((action.side === "home") !== actionEndsSwapped(action) ? 1 : -1) *
    (attacking ? 1 : 0.55);
  const stagger = ((index * 17 + hash(action.action_id)) % 7) - 3;

  if (active) {
    const actor =
      action.actor_position ?? action.ball_from ?? choreography(action).actor;
    const arrival = pointBetween(base, actor, Math.min(1, bounded / 0.42));
    const followsBall = actionPlayKind(action) === "carry";
    const follow = followsBall
      ? pointBetween(actor, ball, Math.max(0, (bounded - 0.42) / 0.58))
      : actor;
    return {
      x: clamp(
        lerp(arrival.x, follow.x, Math.max(0, (bounded - 0.42) / 0.58)),
        2,
        98,
      ),
      y: clamp(
        lerp(arrival.y, follow.y, Math.max(0, (bounded - 0.42) / 0.58)),
        2,
        98,
      ),
    };
  }

  const support = Math.sin(bounded * Math.PI) * (attacking ? 5 : 3);
  const lateral = (ball.y - base.y) * (attacking ? 0.12 : 0.08);
  return {
    x: clamp(base.x + direction * support, 2, 98),
    y: clamp(
      base.y + lateral * Math.sin(bounded * Math.PI) + stagger * 0.18,
      2,
      98,
    ),
  };
}

function shootoutQueuePosition(
  side: "home" | "away",
  lineupIndex: number,
): PlayerPitchPosition {
  const outfieldIndex = Math.max(0, lineupIndex - 1);
  const column = Math.floor(outfieldIndex / 5);
  return {
    x: side === "home" ? 43 - column * 4 : 57 + column * 4,
    y: 26 + (outfieldIndex % 5) * 12,
  };
}

export function penaltyShootoutPlayerPosition(
  action: MatchAction,
  side: "home" | "away",
  playerName: string,
  role: string,
  lineupIndex: number,
  progress: number,
  followsPenaltyKick: boolean,
): PlayerPitchPosition | null {
  if (!action.outcome.startsWith("penalty-kick-")) return null;

  const defending = side !== action.side;
  const goal = { x: 94, y: 50 };
  const goalkeeperWaiting = { x: 84, y: 78 };
  if (roleUnit(role) === "goalkeeper") {
    const destination = defending ? goal : goalkeeperWaiting;
    if (!followsPenaltyKick) return destination;
    return pointBetween(
      defending ? goalkeeperWaiting : goal,
      destination,
      progress / 0.18,
    );
  }

  const queue = shootoutQueuePosition(side, lineupIndex);
  if (playerName !== action.player_name) return queue;

  const penaltySpot = { x: 88, y: 50 };
  if (progress <= 0.18) return queue;
  if (progress < 0.4) {
    return pointBetween(queue, penaltySpot, (progress - 0.18) / 0.22);
  }
  if (progress <= 0.68) return penaltySpot;
  return pointBetween(penaltySpot, queue, (progress - 0.68) / 0.32);
}

export function penaltyShootoutBallPosition(
  action: MatchAction,
  progress: number,
): PlayerPitchPosition | null {
  if (!isPenaltyAttempt(action)) return null;
  const penaltySpot = action.ball_from ?? { x: 88, y: 50 };
  const target = action.ball_to ?? { x: 97, y: 50 };
  if (progress <= 0.4) return penaltySpot;
  if (progress < 0.68) {
    return pointBetween(penaltySpot, target, (progress - 0.4) / 0.28);
  }
  if (action.penalty_rebound_to) {
    return pointBetween(
      target,
      action.penalty_rebound_to,
      (progress - 0.68) / 0.32,
    );
  }
  return target;
}

export function penaltyShootoutBallLift(
  action: MatchAction,
  progress: number,
): number {
  if (!isPenaltyAttempt(action) || progress <= 0.4) return 0;

  const flightProgress = Math.min(1, (progress - 0.4) / 0.28);
  const height = Math.sin(flightProgress * Math.PI);
  const maximum =
    action.penalty_miss_type === "over"
      ? 16
      : action.penalty_miss_type === "crossbar"
        ? 12
        : action.penalty_miss_type === "post"
          ? 7
          : 5;

  if (progress <= 0.68) return height * maximum;
  if (action.penalty_rebound_to) {
    return Math.max(0, maximum * 0.35 * (1 - (progress - 0.68) / 0.32));
  }
  return 0;
}

export function penaltyKickResultLabel(action: MatchAction): string {
  if (action.outcome === "penalty-kick-scored" || action.outcome === "goal")
    return "SCORED";
  if (!action.penalty_miss_type) return "MISSED";

  return {
    saved: "SAVED",
    post: "OFF THE POST",
    crossbar: "OFF THE BAR",
    over: "OVER THE BAR",
    wide: "NARROWLY WIDE",
  }[action.penalty_miss_type];
}

export function enginePlayerPosition(
  action: MatchAction,
  side: "home" | "away",
  playerName: string,
  role: string,
): EnginePlayerPosition | undefined {
  const exact = action.player_positions?.find(
    (position) => position.side === side && position.player_name === playerName,
  );
  if (exact || roleUnit(role) !== "goalkeeper") return exact;

  return action.player_positions?.find(
    (position) =>
      position.side === side &&
      roleUnit(position.assigned_role ?? "") === "goalkeeper",
  );
}

function roleAnchor(
  side: "home" | "away",
  role: string,
  index: number,
  endsSwapped = false,
): PlayerPitchPosition {
  const normalized = role.toLowerCase();
  const unit = roleUnit(role);
  const ownX =
    unit === "goalkeeper"
      ? 6
      : unit === "defence"
        ? 22
        : normalized.includes("defensive")
          ? 35
          : normalized.includes("attacking")
            ? 56
            : unit === "midfield"
              ? 44
              : normalized.includes("wing")
                ? 66
                : 73;
  const y =
    normalized.includes("left") || ["lb", "lm", "lw"].includes(normalized)
      ? 18
      : normalized.includes("right") || ["rb", "rm", "rw"].includes(normalized)
        ? 82
        : unit === "goalkeeper"
          ? 50
          : 34 + ((index * 23) % 34);

  const startsOnLeft = (side === "home") !== endsSwapped;

  return {
    x: startsOnLeft ? ownX : 100 - ownX,
    y: startsOnLeft ? y : 100 - y,
  };
}

function actionEndsSwapped(action: MatchAction): boolean {
  if (action.phase !== undefined) {
    return [4, 5, 6, 8].includes(action.phase);
  }

  return action.period === "second-half";
}

export function playerPitchPosition(
  side: "home" | "away",
  playerName: string,
  role: string,
  index: number,
  action: MatchAction,
): PlayerPitchPosition | null {
  const enginePosition = enginePlayerPosition(action, side, playerName, role);
  if (enginePosition) {
    return {
      x: clamp(enginePosition.x, 0, 100),
      y: clamp(enginePosition.y, 0, 100),
    };
  }

  // Goalkeepers must never disappear just because a compact/legacy action
  // omitted their position. Outfield players remain hidden in that case so we
  // do not invent a second set of players over an authoritative engine frame.
  if (roleUnit(role) === "goalkeeper") {
    return roleAnchor(side, role, index, actionEndsSwapped(action));
  }

  if (action.player_positions) return null;

  return roleAnchor(side, role, index, actionEndsSwapped(action));
}

export function choreography(action: MatchAction): Choreography {
  if (action.actor_position && action.ball_to) {
    return {
      actor: action.actor_position,
      ball: action.ball_to,
      target: action.ball_to,
      camera: {
        x: (action.actor_position.x + action.ball_to.x) / 2,
        y: (action.actor_position.y + action.ball_to.y) / 2,
      },
      label:
        chanceTypeLabel(action) ??
        (action.outcome === "build-up"
          ? "build up"
          : (action.restart ?? action.outcome.replaceAll("-", " "))),
    };
  }

  const direction = action.side === "home" ? 1 : -1;
  const base = zoneX[action.zone] ?? 50;
  const x = action.side === "home" ? base : 100 - base;
  const y = 18 + (hash(action.action_id) % 65);
  const attackingTarget = Math.max(4, Math.min(96, x + direction * 13));
  const outcomeTargets: Record<string, PitchPoint> = {
    goal: { x: direction === 1 ? 97 : 3, y: 50 },
    "own-goal": { x: direction === 1 ? 97 : 3, y: 50 },
    "penalty-kick-scored": { x: direction === 1 ? 97 : 3, y: 50 },
    "penalty-kick-missed": { x: direction === 1 ? 97 : 3, y: 35 },
    save: { x: direction === 1 ? 94 : 6, y: 50 },
    corner: { x: direction === 1 ? 97 : 3, y: y < 50 ? 4 : 96 },
    offside: { x: attackingTarget, y },
    foul: { x, y },
    "yellow-card": { x, y },
    "red-card": { x, y },
    injury: { x, y },
    substitution: { x: 50, y: 96 },
    stoppage: { x: 50, y: 50 },
    pass: { x: attackingTarget, y },
    carry: { x: attackingTarget, y },
    cross: { x: direction === 1 ? 90 : 10, y: 50 },
    shot: { x: direction === 1 ? 97 : 3, y: 50 },
    tackle: { x, y },
    clearance: { x: x - direction * 24, y },
    "throw-in": { x, y: y < 50 ? 3 : 97 },
    penalty: { x: direction === 1 ? 97 : 3, y: 50 },
  };
  const target = outcomeTargets[action.outcome] ?? {
    x: attackingTarget,
    y: Math.max(8, Math.min(92, y + ((hash(action.player_name) % 25) - 12))),
  };

  const buildUpLabels = ["short pass", "carry", "switch play", "support run"];
  const label =
    chanceTypeLabel(action) ??
    (action.outcome === "build-up"
      ? buildUpLabels[hash(action.action_id) % buildUpLabels.length]
      : (action.restart ?? action.outcome.replaceAll("-", " ")));

  return {
    actor: { x, y },
    ball: target,
    target,
    camera: { x: (x + target.x) / 2, y: (y + target.y) / 2 },
    label,
  };
}

export function visibleActions(
  actions: readonly MatchAction[],
  current: number,
  filter: "all" | "promising" | "major" | "critical",
) {
  const ranks = { routine: 0, promising: 1, major: 2, critical: 3 };
  const threshold = filter === "all" ? 0 : ranks[filter];
  return actions
    .slice(0, current + 1)
    .filter((action) => ranks[action.importance] >= threshold);
}
