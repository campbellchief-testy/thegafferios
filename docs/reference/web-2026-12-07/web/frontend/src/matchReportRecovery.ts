import type { MatchDayStage } from "./guidedPostMatchFlow";

type UnknownRecord = Record<string, unknown>;

const recoverableStages = [
  "none",
  "lineups",
  "newspaper",
  "league-table",
  "european-results",
  "season-review",
  "assistant",
] as const satisfies readonly MatchDayStage[];

export type MatchRecoveryState = {
  stage: (typeof recoverableStages)[number];
  matchInProgress: boolean;
  accountsProcessed: boolean;
};

function isRecord(value: unknown): value is UnknownRecord {
  return typeof value === "object" && value !== null;
}

function isLineup(value: unknown): boolean {
  return (
    Array.isArray(value) &&
    value.every(
      (player) =>
        isRecord(player) &&
        typeof player.name === "string" &&
        typeof player.position === "string" &&
        (player.assigned_role === undefined ||
          typeof player.assigned_role === "string"),
    )
  );
}

function isTimeline(value: unknown): boolean {
  return (
    Array.isArray(value) &&
    value.every(
      (action) =>
        isRecord(action) &&
        typeof action.action_id === "string" &&
        typeof action.minute === "number" &&
        (action.side === "home" || action.side === "away") &&
        typeof action.player_name === "string" &&
        typeof action.zone === "string" &&
        typeof action.outcome === "string" &&
        ["routine", "promising", "major", "critical"].includes(
          String(action.importance),
        ) &&
        (action.restart === null ||
          action.restart === undefined ||
          typeof action.restart === "string") &&
        typeof action.commentary === "string",
    )
  );
}

/**
 * Session storage can outlive a deployment. Refuse snapshots from an older or
 * incomplete report schema instead of allowing the match viewer to crash.
 */
export function isPlayableMatchReport(value: unknown): boolean {
  if (!isRecord(value) || !isRecord(value.lineups)) return false;

  return (
    typeof value.home_club === "string" &&
    typeof value.away_club === "string" &&
    typeof value.home_goals === "number" &&
    typeof value.away_goals === "number" &&
    typeof value.competition === "string" &&
    typeof value.competition_round === "number" &&
    isLineup(value.lineups.home) &&
    isLineup(value.lineups.away) &&
    isTimeline(value.timeline) &&
    Array.isArray(value.ratings) &&
    value.ratings.every(
      (rating) =>
        isRecord(rating) &&
        typeof rating.player_name === "string" &&
        typeof rating.rating_tenths === "number",
    ) &&
    isRecord(value.man_of_the_match) &&
    typeof value.man_of_the_match.player_name === "string" &&
    typeof value.man_of_the_match.rating_tenths === "number"
  );
}

export function isMatchReportForClub(
  value: unknown,
  clubName: string,
): boolean {
  return (
    isPlayableMatchReport(value) &&
    isRecord(value) &&
    (value.home_club === clubName || value.away_club === clubName)
  );
}

export function matchRecoveryState(value: unknown): MatchRecoveryState {
  const stored = isRecord(value) ? value : {};
  const savedStage = stored.recovery_stage;
  const accountsProcessed =
    typeof stored.recovery_accounts_processed === "boolean"
      ? stored.recovery_accounts_processed
      : savedStage === "weekly-summary" ||
        savedStage === "assistant" ||
        stored.recovery_weekly_summary_ready === true;
  const stage = recoverableStages.find((candidate) => candidate === savedStage);
  if (savedStage === "weekly-summary") {
    return { stage: "assistant", matchInProgress: false, accountsProcessed };
  }
  if (
    savedStage === "statistics" ||
    ((!stage || stage === "none") && stored.playback_mode === "instant")
  ) {
    return { stage: "newspaper", matchInProgress: false, accountsProcessed };
  }
  return {
    stage: stage ?? "none",
    matchInProgress:
      !stage ||
      stage === "lineups" ||
      (stage === "none" && stored.recovery_match_in_progress !== false),
    accountsProcessed,
  };
}
