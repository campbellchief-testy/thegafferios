import { describe, expect, it } from "vitest";
import {
  actionDelay,
  actionMovementProgress,
  actionPlayKind,
  activeInjuredPlayer,
  chanceTypeLabel,
  choreography,
  engineIdentityName,
  enginePlayerPosition,
  fallbackActionBallPosition,
  fallbackPlayerPosition,
  frameIdentityKey,
  goalTypeLabel,
  isManagedInjury,
  isPenaltyAttempt,
  interpolateActionFrame,
  unpackMatchFrames,
  managedFormationPosition,
  managedMatchSide,
  outcomeWaitsForMovement,
  penaltyKickResultLabel,
  penaltyShootoutBallLift,
  penaltyShootoutBallPosition,
  penaltyShootoutPlayerPosition,
  playerPitchPosition,
  startsAtFullTime,
  substitutePlaybackPlayer,
  visibleActions,
  type MatchAction,
} from "./matchPlayback";

const actions: MatchAction[] = [
  {
    action_id: "A001",
    minute: 3,
    period: "first-half",
    side: "home",
    club_name: "My Club",
    player_name: "Alex Swift",
    zone: "middle third",
    restart: null,
    outcome: "build-up",
    importance: "routine",
    commentary: "My Club build.",
  },
  {
    action_id: "A002",
    minute: 6,
    period: "first-half",
    side: "away",
    club_name: "Rovers",
    player_name: "Sam Stone",
    zone: "penalty area",
    restart: null,
    outcome: "goal",
    importance: "critical",
    commentary: "Goal.",
  },
];

describe("authoritative match playback", () => {
  it("keeps a substitute in the outgoing player's engine slot", () => {
    const firstChange = substitutePlaybackPlayer(
      [{ name: "Starting Forward" }, { name: "Other Forward" }],
      "Starting Forward",
      { name: "First Substitute" },
    );

    expect(firstChange).toEqual([
      { name: "First Substitute", engine_name: "Starting Forward" },
      { name: "Other Forward" },
    ]);
    expect(engineIdentityName(firstChange[0])).toBe("Starting Forward");
    expect(
      enginePlayerPosition(
        {
          ...actions[0],
          player_positions: [
            {
              side: "home",
              player_name: "Starting Forward",
              assigned_role: "Centre forward",
              active: false,
              x: 68,
              y: 52,
            },
          ],
        },
        "home",
        engineIdentityName(firstChange[0]),
        "Centre forward",
      ),
    ).toMatchObject({ x: 68, y: 52 });

    const secondChange = substitutePlaybackPlayer(
      firstChange,
      "First Substitute",
      { name: "Second Substitute" },
    );

    expect(secondChange[0]).toEqual({
      name: "Second Substitute",
      engine_name: "Starting Forward",
    });
  });

  it("keeps the engine's offside-aware horizontal position for managed players", () => {
    expect(
      managedFormationPosition({ x: 61, y: 35 }, { x: 27, y: 18 }),
    ).toEqual({ x: 61, y: 25.65 });
    expect(
      managedFormationPosition({ x: 39, y: 65 }, { x: 73, y: 82 }),
    ).toEqual({ x: 39, y: 74.35 });
  });

  it("opens an instant result directly at full time", () => {
    expect(startsAtFullTime([])).toBe(true);
    expect(startsAtFullTime(actions)).toBe(false);
  });

  it("reserves time for the shot before showing the goal celebration", () => {
    expect(actionDelay("goal", 0.5, false)).toBe(4200);
    expect(actionDelay("goal", 16, true)).toBe(2000);
    expect(actionDelay("build-up", 1, false)).toBe(2000);
    expect(actionDelay("build-up", 2, false)).toBe(1000);
  });

  it("completes scoring movement before revealing its outcome", () => {
    expect(outcomeWaitsForMovement("goal")).toBe(true);
    expect(outcomeWaitsForMovement("penalty-kick-scored")).toBe(true);
    expect(outcomeWaitsForMovement("shot-saved")).toBe(false);
    expect(actionMovementProgress("goal", 0.26)).toBe(0.5);
    expect(actionMovementProgress("goal", 0.52)).toBe(1);
    expect(actionMovementProgress("goal", 0.9)).toBe(1);
    expect(actionMovementProgress("penalty-kick-scored", 0.68)).toBe(0.68);
    expect(actionMovementProgress("build-up", 0.34)).toBe(0.34);
  });

  it("choreographs a shootout at one end with keepers swapping roles", () => {
    const penalty = {
      ...actions[0],
      side: "away" as const,
      player_name: "Away Taker",
      outcome: "penalty-kick-scored",
      ball_from: { x: 88, y: 50 },
      ball_to: { x: 97, y: 50 },
    };

    expect(
      penaltyShootoutPlayerPosition(
        penalty,
        "home",
        "Home Keeper",
        "Goalkeeper",
        0,
        1,
        true,
      ),
    ).toEqual({ x: 94, y: 50 });
    expect(
      penaltyShootoutPlayerPosition(
        penalty,
        "away",
        "Away Keeper",
        "Goalkeeper",
        0,
        1,
        true,
      ),
    ).toEqual({ x: 84, y: 78 });
    expect(
      penaltyShootoutPlayerPosition(
        penalty,
        "away",
        "Away Taker",
        "Striker",
        5,
        0.5,
        true,
      ),
    ).toEqual({ x: 88, y: 50 });
    expect(penaltyShootoutBallPosition(penalty, 0.2)).toEqual({
      x: 88,
      y: 50,
    });
    expect(penaltyShootoutBallPosition(penalty, 0.68)).toEqual({
      x: 97,
      y: 50,
    });
  });

  it("shows realistic missed-penalty trajectories and labels", () => {
    const offThePost: MatchAction = {
      ...actions[0],
      outcome: "penalty-kick-missed",
      ball_from: { x: 88, y: 50 },
      ball_to: { x: 97, y: 38 },
      penalty_miss_type: "post",
      penalty_rebound_to: { x: 91, y: 30 },
    };
    const overTheBar: MatchAction = {
      ...offThePost,
      ball_to: { x: 99, y: 45 },
      penalty_miss_type: "over",
      penalty_rebound_to: undefined,
    };

    expect(penaltyShootoutBallPosition(offThePost, 0.68)).toEqual({
      x: 97,
      y: 38,
    });
    expect(penaltyShootoutBallPosition(offThePost, 1)).toEqual({
      x: 91,
      y: 30,
    });
    expect(penaltyShootoutBallLift(overTheBar, 0.54)).toBeGreaterThan(
      penaltyShootoutBallLift(offThePost, 0.54),
    );
    expect(penaltyKickResultLabel(offThePost)).toBe("OFF THE POST");
    expect(
      penaltyKickResultLabel({
        ...offThePost,
        penalty_miss_type: "saved",
      }),
    ).toBe("SAVED");
  });

  it("uses the same penalty flight for a normal match penalty", () => {
    const penalty: MatchAction = {
      ...actions[0],
      outcome: "post",
      chance_type: "penalty",
      chance_type_label: "Penalty",
      ball_from: { x: 88, y: 50 },
      ball_to: { x: 97, y: 62 },
      penalty_miss_type: "post",
      penalty_rebound_to: { x: 91, y: 70 },
    };

    expect(isPenaltyAttempt(penalty)).toBe(true);
    expect(penaltyShootoutBallPosition(penalty, 0.68)).toEqual({
      x: 97,
      y: 62,
    });
    expect(penaltyShootoutBallPosition(penalty, 1)).toEqual({ x: 91, y: 70 });
    expect(penaltyKickResultLabel(penalty)).toBe("OFF THE POST");
    expect(chanceTypeLabel(penalty)).toBe("Penalty");
  });

  it("holds every critical incident for two seconds at any playback speed", () => {
    expect(actionDelay("red-card", 4, false, "critical")).toBe(2000);
    expect(actionDelay("penalty", 16, true, "critical")).toBe(2000);
  });

  it("creates stable bounded movement from an action", () => {
    const first = choreography(actions[1]);
    expect(choreography(actions[1])).toEqual(first);
    expect(first.ball.x).toBeGreaterThanOrEqual(0);
    expect(first.ball.x).toBeLessThanOrEqual(100);
  });

  it("presents the backend-selected goal type with a legacy fallback", () => {
    const patternedGoal = {
      ...actions[1],
      goal_type: "left-wing-overlap" as const,
      goal_type_label: "Left-wing overlap",
      actor_position: { x: 88, y: 50 },
      ball_to: { x: 97, y: 50 },
    };

    expect(goalTypeLabel(patternedGoal)).toBe("Left-wing overlap");
    expect(choreography(patternedGoal).label).toBe("Left-wing overlap");
    expect(goalTypeLabel(actions[1])).toBeNull();
  });

  it("presents the same chance pattern when the shot does not score", () => {
    const missedChance = {
      ...actions[1],
      outcome: "over",
      chance_type: "left-wing-overlap" as const,
      chance_type_label: "Left-wing overlap",
      actor_position: { x: 88, y: 50 },
      ball_to: { x: 97, y: 50 },
    };

    expect(chanceTypeLabel(missedChance)).toBe("Left-wing overlap");
    expect(choreography(missedChance).label).toBe("Left-wing overlap");
    expect(goalTypeLabel(missedChance)).toBeNull();
  });

  it("makes legacy passes and shots travel instead of starting at the target", () => {
    const shot = {
      ...actions[1],
      actor_position: { x: 72, y: 46 },
      ball_from: { x: 72, y: 46 },
      ball_to: { x: 97, y: 50 },
    };

    expect(fallbackActionBallPosition(shot, 0)).toEqual({ x: 72, y: 46 });
    expect(fallbackActionBallPosition(shot, 0.5)).toEqual({ x: 84.5, y: 48 });
    expect(fallbackActionBallPosition(shot, 1)).toEqual({ x: 97, y: 50 });
  });

  it("distinguishes linked passes, carries, and attempts from engine metadata", () => {
    expect(
      actionPlayKind({
        ...actions[0],
        spatial_action: "short-pass",
        secondary_player_name: "Jamie Reed",
      }),
    ).toBe("pass");
    expect(actionPlayKind({ ...actions[0], spatial_action: "run" })).toBe(
      "carry",
    );
    expect(actionPlayKind({ ...actions[0], spatial_action: "attempt" })).toBe(
      "shot",
    );
    expect(actionPlayKind(actions[1], "short-pass")).toBe("pass");
    expect(actionPlayKind(actions[1], "shot")).toBe("shot");
  });

  it("moves legacy players in support while the goalkeeper holds position", () => {
    const action = {
      ...actions[1],
      actor_position: { x: 72, y: 46 },
      ball_from: { x: 72, y: 46 },
      ball_to: { x: 97, y: 50 },
    };
    const goalkeeper = { x: 6, y: 50 };
    const support = { x: 44, y: 25 };

    expect(
      fallbackPlayerPosition(goalkeeper, "home", false, true, 0, action, 0.5),
    ).toEqual(goalkeeper);
    expect(
      fallbackPlayerPosition(support, "away", false, false, 4, action, 0.5),
    ).not.toEqual(support);
    expect(
      fallbackPlayerPosition(support, "away", true, false, 4, action, 1),
    ).toEqual(action.actor_position);
  });

  it("uses authoritative engine coordinates when an action supplies them", () => {
    const action = {
      ...actions[0],
      actor_position: { x: 31, y: 42 },
      ball_from: { x: 31, y: 42 },
      ball_to: { x: 57, y: 18 },
    };

    expect(choreography(action)).toMatchObject({
      actor: { x: 31, y: 42 },
      ball: { x: 57, y: 18 },
      target: { x: 57, y: 18 },
      camera: { x: 44, y: 30 },
    });
  });

  it("interpolates players and the ball between authoritative frames", () => {
    const action = { ...actions[0], frame_start: 0, frame_end: 1 };
    const player = {
      player_key: 7,
      facing: 0,
      state: 0,
      energy: 100,
      assigned_role: "CM",
    };
    const frame = interpolateActionFrame(
      [
        {
          tick: 0,
          match_second: 0,
          phase: 1,
          ball: {
            x: 20,
            y: 40,
            z: 0,
            state: "controlled",
            controlling_player_key: 7,
          },
          players: [{ ...player, x: 18, y: 40 }],
        },
        {
          tick: 50,
          match_second: 5,
          phase: 1,
          ball: {
            x: 60,
            y: 20,
            z: 120,
            state: "flight",
            controlling_player_key: null,
          },
          players: [{ ...player, x: 38, y: 50 }],
        },
      ],
      action,
      0.5,
    );

    expect(frame?.ball).toMatchObject({ x: 40, y: 30, z: 60 });
    expect(frame?.players[0]).toMatchObject({
      x: 28,
      y: 45,
      facing: 0,
      moving: true,
    });
  });

  it("keeps public named player frames synchronized without internal keys", () => {
    const action = { ...actions[0], frame_start: 0, frame_end: 1 };
    const framePlayer = {
      player_name: "Alex Swift",
      side: "home" as const,
      facing: 0,
      state: 0,
      energy: 100,
      assigned_role: "CM",
    };
    const frames = [
      {
        tick: 0,
        match_second: 0,
        phase: 1,
        ball: {
          x: 10,
          y: 50,
          z: 0,
          state: "controlled",
          controlling_player_key: null,
        },
        players: [{ ...framePlayer, x: 8, y: 50 }],
      },
      {
        tick: 2,
        match_second: 0.2,
        phase: 1,
        ball: {
          x: 30,
          y: 50,
          z: 0,
          state: "flight",
          controlling_player_key: null,
        },
        players: [{ ...framePlayer, x: 18, y: 50 }],
      },
    ];

    const frame = interpolateActionFrame(frames, action, 0.5);

    expect(frame?.ball.x).toBe(20);
    expect(frame?.players[0]).toMatchObject({
      player_name: "Alex Swift",
      side: "home",
      x: 13,
    });
  });

  it("unpacks compact API frames with their public player identities", () => {
    const frames = unpackMatchFrames(
      [
        {
          tick: 0,
          match_second: 0,
          phase: 4,
          ball: {
            x: 50,
            y: 50,
            z: 0,
            state: "controlled",
            controlling_player_key: null,
          },
          players: [0, 20, 30, 2, 94, 1, 80, 70, 1, 88],
          players_packed: true,
        },
      ],
      [
        { player_name: "Alex Swift", assigned_role: "CM", side: "home" },
        { player_name: "Marco Vale", assigned_role: "ST", side: "away" },
      ],
    );

    expect(frames?.[0].players).toEqual([
      {
        player_key: 0,
        player_name: "Alex Swift",
        assigned_role: "CM",
        side: "home",
        x: 20,
        y: 30,
        facing: 180,
        state: 2,
        energy: 94,
      },
      {
        player_key: 1,
        player_name: "Marco Vale",
        assigned_role: "ST",
        side: "away",
        x: 80,
        y: 70,
        facing: 0,
        state: 1,
        energy: 88,
      },
    ]);
  });

  it("keeps packed players distinct when team-mates share a name", () => {
    const identities = [
      { player_name: "Alex Swift", assigned_role: "CM", side: "home" as const },
      { player_name: "Alex Swift", assigned_role: "ST", side: "home" as const },
    ];
    const packedFrames = [
      {
        tick: 0,
        match_second: 0,
        phase: 1,
        ball: {
          x: 50,
          y: 50,
          z: 0,
          state: "controlled",
          controlling_player_key: null,
        },
        players: [0, 20, 20, 0, 100, 1, 80, 80, 0, 100],
        players_packed: true,
      },
      {
        tick: 2,
        match_second: 0.2,
        phase: 1,
        ball: {
          x: 50,
          y: 50,
          z: 0,
          state: "controlled",
          controlling_player_key: null,
        },
        players: [0, 30, 20, 0, 99, 1, 70, 80, 0, 99],
        players_packed: true,
      },
    ] as const;

    const frame = interpolateActionFrame(
      packedFrames,
      { ...actions[0], frame_start: 0, frame_end: 1 },
      0.5,
      identities,
    );

    expect(frame?.players).toMatchObject([
      { player_key: 0, x: 25, y: 20 },
      { player_key: 1, x: 75, y: 80 },
    ]);
    expect(frameIdentityKey(identities, "home", "Alex Swift", 0)).toBe(0);
    expect(frameIdentityKey(identities, "home", "Alex Swift", 1)).toBe(1);
  });

  it("drops malformed packed players before they can crash the animation", () => {
    const frames = unpackMatchFrames(
      [
        {
          tick: 0,
          match_second: 0,
          phase: 1,
          ball: {
            x: Number.NaN,
            y: 150,
            z: Number.NaN,
            state: "controlled",
            controlling_player_key: null,
          },
          players: [0, Number.NaN, 30, 0, 100, 0, 20],
          players_packed: true,
        },
      ],
      [{ player_name: "Alex Swift", assigned_role: "CM", side: "home" }],
    );

    expect(frames?.[0].ball).toMatchObject({ x: 50, y: 100, z: 0 });
    expect(frames?.[0].players).toEqual([]);
  });

  it("derives vertical movement without sprite-local render state", () => {
    const player = {
      player_key: 7,
      facing: 0,
      state: 0,
      energy: 100,
      assigned_role: "CM",
    };
    const frame = interpolateActionFrame(
      [
        {
          tick: 0,
          match_second: 0,
          phase: 1,
          ball: {
            x: 50,
            y: 50,
            z: 0,
            state: "controlled",
            controlling_player_key: 7,
          },
          players: [{ ...player, x: 40, y: 60 }],
        },
        {
          tick: 1,
          match_second: 0.1,
          phase: 1,
          ball: {
            x: 50,
            y: 45,
            z: 0,
            state: "controlled",
            controlling_player_key: 7,
          },
          players: [{ ...player, x: 40, y: 40 }],
        },
      ],
      { ...actions[0], frame_start: 0, frame_end: 1 },
      0.5,
    );

    expect(frame?.players[0]).toMatchObject({
      x: 40,
      y: 50,
      facing: 270,
      moving: true,
    });
  });

  it("gives most playback time to the granular live-play frames", () => {
    const action = {
      ...actions[0],
      frame_start: 0,
      play_frame_start: 1,
      frame_end: 2,
    };
    const player = {
      player_key: 7,
      facing: 0,
      state: 0,
      energy: 100,
      assigned_role: "CM",
    };
    const frames = [0, 50, 52].map((tick, index) => ({
      tick,
      match_second: tick / 10,
      phase: 1,
      ball: {
        x: index * 40,
        y: 50,
        z: 0,
        state: "controlled",
        controlling_player_key: 7,
      },
      players: [{ ...player, x: index * 20, y: 50 }],
    }));

    expect(interpolateActionFrame(frames, action, 0.18)?.ball.x).toBe(40);
    expect(interpolateActionFrame(frames, action, 0.59)?.ball.x).toBeCloseTo(
      60,
    );
  });

  it("filters commentary by importance", () => {
    expect(visibleActions(actions, 1, "critical")).toEqual([actions[1]]);
  });

  it("uses player coordinates supplied by the engine frame", () => {
    const action = {
      ...actions[0],
      player_positions: [
        {
          player_name: "Alex Swift",
          side: "home" as const,
          x: 37,
          y: 61,
          active: true,
        },
        {
          player_name: "Away Keeper",
          side: "away" as const,
          x: 92,
          y: 48,
          active: false,
        },
      ],
    };
    const home = playerPitchPosition(
      "home",
      "Alex Swift",
      "Goalkeeper",
      0,
      action,
    );
    const away = playerPitchPosition(
      "away",
      "Away Keeper",
      "Goalkeeper",
      0,
      action,
    );

    expect(home).toEqual({ x: 37, y: 61 });
    expect(away).toEqual({ x: 92, y: 48 });
  });

  it("keeps the opposition goalkeeper linked when the engine name changes", () => {
    const action = {
      ...actions[0],
      player_positions: [
        {
          player_name: "Replacement Keeper",
          assigned_role: "GK",
          side: "away" as const,
          x: 94,
          y: 51,
          active: false,
        },
      ],
    };

    expect(
      enginePlayerPosition(action, "away", "Starting Keeper", "Goalkeeper"),
    ).toMatchObject({
      player_name: "Replacement Keeper",
      x: 94,
      y: 51,
    });
    expect(
      playerPitchPosition("away", "Starting Keeper", "Goalkeeper", 0, action),
    ).toEqual({ x: 94, y: 51 });
  });

  it("keeps an opposition goalkeeper visible when a frame omits its metadata", () => {
    const action = {
      ...actions[0],
      player_positions: [
        {
          player_name: "Home Midfielder",
          assigned_role: "CM",
          side: "home" as const,
          x: 48,
          y: 50,
          active: true,
        },
      ],
    };

    expect(
      playerPitchPosition("away", "Away Keeper", "Goalkeeper", 0, action),
    ).toEqual({ x: 94, y: 50 });
  });

  it("keeps fallback goalkeepers at opposite ends after the teams switch ends", () => {
    const action = {
      ...actions[0],
      phase: 4,
      period: "second-half",
      player_positions: [
        {
          player_name: "Home Keeper",
          assigned_role: "GK",
          side: "home" as const,
          x: 94,
          y: 50,
          active: false,
        },
      ],
    };

    const home = playerPitchPosition(
      "home",
      "Home Keeper",
      "Goalkeeper",
      0,
      action,
    );
    const away = playerPitchPosition(
      "away",
      "Away Keeper",
      "Goalkeeper",
      0,
      action,
    );

    expect(home).toEqual({ x: 94, y: 50 });
    expect(away).toEqual({ x: 6, y: 50 });
    expect(home).not.toEqual(away);
  });

  it("mirrors away-team left and right roles across the pitch", () => {
    const firstHalf = { ...actions[0], player_positions: undefined };
    const secondHalf = {
      ...firstHalf,
      phase: 4,
      period: "second-half",
    };

    expect(
      playerPitchPosition("away", "Away Left Back", "Left back", 1, firstHalf),
    ).toEqual({ x: 78, y: 82 });
    expect(
      playerPitchPosition(
        "away",
        "Away Right Back",
        "Right back",
        4,
        firstHalf,
      ),
    ).toEqual({ x: 78, y: 18 });
    expect(
      playerPitchPosition("away", "Away Left Back", "Left back", 1, secondHalf),
    ).toEqual({ x: 22, y: 18 });
    expect(
      playerPitchPosition(
        "away",
        "Away Right Back",
        "Right back",
        4,
        secondHalf,
      ),
    ).toEqual({ x: 22, y: 82 });
  });

  it("uses an abbreviated assigned role instead of the player's natural position", () => {
    const action = { ...actions[0], player_positions: undefined };

    expect(
      playerPitchPosition("home", "Natural Midfielder", "LB", 1, action),
    ).toEqual({ x: 22, y: 18 });
    expect(
      playerPitchPosition("away", "Natural Midfielder", "LB", 1, action),
    ).toEqual({ x: 78, y: 82 });
  });

  it("uses a static formation anchor only for legacy reports without frames", () => {
    const goalkeeper = playerPitchPosition(
      "home",
      "Legacy Keeper",
      "Goalkeeper",
      0,
      actions[0],
    );

    expect(goalkeeper).toEqual({ x: 6, y: 50 });
  });

  it("interrupts only for an injury to the managed team", () => {
    const managedInjury = {
      ...actions[1],
      side: "home" as const,
      outcome: "injury",
    };
    const opponentInjury = { ...managedInjury, side: "away" as const };

    expect(isManagedInjury(managedInjury, "home")).toBe(true);
    expect(isManagedInjury(opponentInjury, "home")).toBe(false);
  });

  it("never substitutes an unrelated player for an unknown injury", () => {
    const injury = {
      ...actions[0],
      outcome: "injury",
      player_name: "Old Starter",
    };

    expect(
      activeInjuredPlayer(injury, ["Active One", "Active Two"]),
    ).toBeNull();
    expect(activeInjuredPlayer(injury, ["Old Starter", "Active Two"])).toBe(
      "Old Starter",
    );
  });
});

describe("managed match participation", () => {
  it("does not assign either side to the manager in a neutral final", () => {
    expect(
      managedMatchSide("Finalists A", "Finalists B", "My Club"),
    ).toBeNull();
    expect(managedMatchSide("My Club", "Finalists B", "My Club")).toBe("home");
    expect(managedMatchSide("Finalists A", "My Club", "My Club")).toBe("away");
  });
});
