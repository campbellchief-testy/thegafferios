export type MatchDayStage =
  | "none"
  | "appointment"
  | "season-launch"
  | "preview"
  | "lineups"
  | "newspaper"
  | "league-table"
  | "european-results"
  | "season-review"
  | "finance"
  | "transfers"
  | "trialists"
  | "assistant";

const guidedPostMatchStages = new Set<MatchDayStage>([
  "newspaper",
  "league-table",
  "european-results",
  "season-review",
  "finance",
  "transfers",
  "trialists",
  "assistant",
]);

export const POST_MATCH_AUTO_CONTINUE_SECONDS = 15;

export function postMatchCountdownRemaining(elapsedMilliseconds: number) {
  const elapsedSeconds = Math.floor(Math.max(0, elapsedMilliseconds) / 1000);
  const remaining = POST_MATCH_AUTO_CONTINUE_SECONDS - elapsedSeconds;

  return remaining > 0 ? remaining : null;
}

export function locksCareerNavigationDuringPostMatch(
  stage: MatchDayStage,
  hasMatchReport: boolean,
  completedSeason: boolean,
) {
  if (!hasMatchReport) return false;

  return (
    guidedPostMatchStages.has(stage) ||
    (stage === "season-launch" && completedSeason)
  );
}

export function postMatchAutoContinueSeconds(
  stage: MatchDayStage,
  hasMatchReport: boolean,
  completedSeason: boolean,
  disabled = false,
) {
  return !disabled &&
    stage !== "assistant" &&
    locksCareerNavigationDuringPostMatch(stage, hasMatchReport, completedSeason)
    ? POST_MATCH_AUTO_CONTINUE_SECONDS
    : null;
}
