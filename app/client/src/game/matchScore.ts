import { isScoringOutcome, type MatchAction } from "./matchPlayback";

export function scoreAtPlaybackPoint(
  timeline: MatchAction[],
  currentAction: number,
  outcomeRevealed: boolean,
): { home: number; away: number } {
  const seen = timeline.slice(0, currentAction + (outcomeRevealed ? 1 : 0));

  return {
    home: seen.filter(
      (action) => isScoringOutcome(action.outcome) && action.side === "home",
    ).length,
    away: seen.filter(
      (action) => isScoringOutcome(action.outcome) && action.side === "away",
    ).length,
  };
}
