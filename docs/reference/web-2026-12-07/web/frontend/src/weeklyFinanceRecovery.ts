export type WeeklyFinanceConflictResolution = "use-latest" | "retry";

export function resolveWeeklyFinanceConflict(
  openingMarketTick: number,
  latestMarketTick: number,
): WeeklyFinanceConflictResolution {
  return latestMarketTick > openingMarketTick ? "use-latest" : "retry";
}
