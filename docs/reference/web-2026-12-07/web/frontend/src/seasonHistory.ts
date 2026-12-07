export type CupSeasonPerformance = {
  result: "winner" | "eliminated" | "did-not-enter";
  round: number | null;
};

export function cupSeasonLabel(
  performance: CupSeasonPerformance | null | undefined,
): string {
  if (!performance) return "Not recorded";
  if (performance.result === "winner") return "Winner";
  if (performance.result === "did-not-enter" || performance.round === null) {
    return "-";
  }
  if (performance.round === 7) return "FINAL";
  if (performance.round === 6) return "SEMI-FINALS";
  if (performance.round === 5) return "QUARTER-FINALS";
  return `ROUND ${performance.round}`;
}
