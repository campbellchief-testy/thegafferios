import type { ActionPlayKind, PitchPoint } from "./matchPlayback";

export type RetroPlayerFacing = "left" | "right" | "up" | "down";
export type RetroPlayerAnimation =
  | "idle"
  | "ready"
  | "run"
  | "kick"
  | "tackle"
  | "celebrate"
  | "keeper-dive"
  | "keeper-catch"
  | "keeper-beaten"
  | "keeper-celebrate";

export type RetroMovement = Readonly<{
  moving: boolean;
  facing: RetroPlayerFacing;
}>;

export function retroFacingFromDegrees(degrees: number): RetroPlayerFacing {
  if (!Number.isFinite(degrees)) return "right";
  const facing = ((degrees % 360) + 360) % 360;
  if (facing >= 45 && facing < 135) return "down";
  if (facing >= 135 && facing < 225) return "left";
  if (facing >= 225 && facing < 315) return "up";
  return "right";
}

export function inferRetroMovement(
  previous: PitchPoint,
  current: PitchPoint,
  fallbackFacing: RetroPlayerFacing,
): RetroMovement {
  const deltaX = current.x - previous.x;
  const deltaY = current.y - previous.y;
  const moving = Math.hypot(deltaX, deltaY) > 0.008;
  if (!moving) return { moving: false, facing: fallbackFacing };

  if (Math.abs(deltaX) >= Math.abs(deltaY)) {
    return { moving: true, facing: deltaX < 0 ? "left" : "right" };
  }
  return { moving: true, facing: deltaY < 0 ? "up" : "down" };
}

export function inferRetroAnimation(input: {
  moving: boolean;
  active: boolean;
  receiving: boolean;
  goalkeeper: boolean;
  side: "home" | "away";
  actionSide: "home" | "away";
  playKind: ActionPlayKind;
  outcome: string;
  penaltyMissType?: string;
  outcomeRevealed: boolean;
  progress: number;
}): RetroPlayerAnimation {
  const defendingGoalkeeper =
    input.goalkeeper && input.side !== input.actionSide;
  if (defendingGoalkeeper && input.outcome === "save") {
    if (input.outcomeRevealed || input.progress >= 0.86) return "keeper-catch";
    if (input.progress >= 0.34) return "keeper-dive";
  }
  if (
    defendingGoalkeeper &&
    input.outcome === "penalty-kick-missed" &&
    input.outcomeRevealed
  ) {
    if (input.penaltyMissType === "saved") return "keeper-catch";
    return "keeper-celebrate";
  }
  if (
    defendingGoalkeeper &&
    ["goal", "own-goal", "penalty-kick-scored"].includes(input.outcome) &&
    input.outcomeRevealed
  ) {
    return "keeper-beaten";
  }
  if (
    defendingGoalkeeper &&
    input.progress >= 0.34 &&
    input.outcome.startsWith("penalty-kick-")
  ) {
    return "keeper-dive";
  }
  if (
    input.outcomeRevealed &&
    ["goal", "own-goal", "penalty-kick-scored"].includes(input.outcome) &&
    input.side === input.actionSide
  ) {
    return "celebrate";
  }
  if (
    input.active &&
    input.progress >= 0.48 &&
    input.progress <= 0.9 &&
    ["pass", "shot", "restart"].includes(input.playKind)
  ) {
    return "kick";
  }
  if (
    input.active &&
    input.playKind === "duel" &&
    input.progress >= 0.3 &&
    input.progress <= 0.82
  ) {
    return "tackle";
  }
  if (input.moving || (input.active && input.playKind === "carry")) {
    return "run";
  }
  return input.receiving ? "ready" : "idle";
}
