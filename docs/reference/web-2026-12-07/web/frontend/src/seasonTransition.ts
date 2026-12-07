export type CareerClock = {
  version: number;
  season: number;
  game_week: number;
};

export type MatchSeasonTransition = {
  season_advanced?: boolean;
  season_completed?: boolean;
  next_week?: number;
};

export function matchCompletedSeason(match: MatchSeasonTransition): boolean {
  return match.season_completed === true;
}

export function matchIncludesFinalSeasonFinance(
  match: MatchSeasonTransition,
): boolean {
  return match.season_completed === true || match.season_advanced === true;
}

export function matchNeedsEuropeanRoundup(
  match: MatchSeasonTransition,
  isEuropeanMatch: boolean,
): boolean {
  return isEuropeanMatch && !matchCompletedSeason(match);
}

export function careerAfterMatch<T extends CareerClock>(
  career: T,
  match: MatchSeasonTransition,
): T {
  return {
    ...career,
    version: career.version + 1,
    season: match.season_advanced ? career.season + 1 : career.season,
    game_week: match.season_advanced
      ? 1
      : (match.next_week ?? career.game_week),
  };
}

export function completedSeasonEntries<T extends { season: number }>(
  history: T[],
  currentSeason: number,
): T[] {
  return history.filter((entry) => entry.season < currentSeason);
}
