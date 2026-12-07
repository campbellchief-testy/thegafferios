export type StatisticsFixture = {
  fixture_index: number;
  competition: string;
  date: string;
  home_club: string;
  away_club: string;
  home_goals: number | null;
  away_goals: number | null;
};

export type StatisticsTableRow = {
  club_name: string;
  won: number;
  drawn: number;
  lost: number;
  goals_for: number;
  goals_against: number;
};

export type DivisionRecord = {
  value: number;
  clubs: string[];
};

export type DivisionStatistics = {
  mostWins: DivisionRecord;
  mostLosses: DivisionRecord;
  longestWinningRun: DivisionRecord;
  longestLosingRun: DivisionRecord;
  longestWinlessRun: DivisionRecord;
  mostGoalsScored: DivisionRecord;
  bestDefence: DivisionRecord;
  mostGoalsConceded: DivisionRecord;
  mostDraws: DivisionRecord;
};

export function completedLeagueGamesForClub(
  divisionName: string,
  clubName: string,
  fixtures: StatisticsFixture[],
): number {
  return fixtures.filter(
    (fixture) =>
      fixture.competition === divisionName &&
      fixture.home_goals !== null &&
      fixture.away_goals !== null &&
      (fixture.home_club === clubName || fixture.away_club === clubName),
  ).length;
}

function highestRecord(
  rows: StatisticsTableRow[],
  value: (row: StatisticsTableRow) => number,
): DivisionRecord {
  if (rows.length === 0) return { value: 0, clubs: [] };
  const highest = Math.max(...rows.map(value));
  return {
    value: highest,
    clubs: rows
      .filter((row) => value(row) === highest)
      .map((row) => row.club_name)
      .sort(),
  };
}

function lowestRecord(
  rows: StatisticsTableRow[],
  value: (row: StatisticsTableRow) => number,
): DivisionRecord {
  const played = rows.filter((row) => row.won + row.drawn + row.lost > 0);
  if (played.length === 0) return { value: 0, clubs: [] };
  const lowest = Math.min(...played.map(value));
  return {
    value: lowest,
    clubs: played
      .filter((row) => value(row) === lowest)
      .map((row) => row.club_name)
      .sort(),
  };
}

export function calculateDivisionStatistics(
  divisionName: string,
  table: StatisticsTableRow[],
  fixtures: StatisticsFixture[],
): DivisionStatistics {
  const clubs = new Set(table.map((row) => row.club_name));
  const runs = new Map(
    table.map((row) => [
      row.club_name,
      {
        winning: 0,
        losing: 0,
        winless: 0,
        longestWinning: 0,
        longestLosing: 0,
        longestWinless: 0,
      },
    ]),
  );
  const completedLeagueFixtures = fixtures
    .filter(
      (fixture) =>
        fixture.competition === divisionName &&
        fixture.home_goals !== null &&
        fixture.away_goals !== null &&
        clubs.has(fixture.home_club) &&
        clubs.has(fixture.away_club),
    )
    .sort(
      (left, right) =>
        left.date.localeCompare(right.date) ||
        left.fixture_index - right.fixture_index,
    );

  for (const fixture of completedLeagueFixtures) {
    const home = runs.get(fixture.home_club)!;
    const away = runs.get(fixture.away_club)!;
    const homeWon = fixture.home_goals! > fixture.away_goals!;
    const awayWon = fixture.away_goals! > fixture.home_goals!;

    home.winning = homeWon ? home.winning + 1 : 0;
    away.winning = awayWon ? away.winning + 1 : 0;
    home.losing = awayWon ? home.losing + 1 : 0;
    away.losing = homeWon ? away.losing + 1 : 0;
    home.winless = homeWon ? 0 : home.winless + 1;
    away.winless = awayWon ? 0 : away.winless + 1;
    home.longestWinning = Math.max(home.longestWinning, home.winning);
    away.longestWinning = Math.max(away.longestWinning, away.winning);
    home.longestLosing = Math.max(home.longestLosing, home.losing);
    away.longestLosing = Math.max(away.longestLosing, away.losing);
    home.longestWinless = Math.max(home.longestWinless, home.winless);
    away.longestWinless = Math.max(away.longestWinless, away.winless);
  }

  const runRecord = (
    value: (run: NonNullable<ReturnType<typeof runs.get>>) => number,
    lowestClubWinsTie = false,
  ): DivisionRecord => {
    if (completedLeagueFixtures.length === 0) return { value: 0, clubs: [] };
    const highest = Math.max(...[...runs.values()].map(value));
    if (highest === 0) return { value: 0, clubs: [] };
    const tiedClubs = [...runs.entries()]
      .filter(([, run]) => value(run) === highest)
      .map(([club]) => club);
    return {
      value: highest,
      clubs: lowestClubWinsTie
        ? [
            tiedClubs.sort(
              (left, right) =>
                table.findIndex((row) => row.club_name === right) -
                table.findIndex((row) => row.club_name === left),
            )[0],
          ]
        : tiedClubs.sort(),
    };
  };

  return {
    mostWins: highestRecord(table, (row) => row.won),
    mostLosses: highestRecord(table, (row) => row.lost),
    longestWinningRun: runRecord((run) => run.longestWinning),
    longestLosingRun: runRecord((run) => run.longestLosing, true),
    longestWinlessRun: runRecord((run) => run.longestWinless),
    mostGoalsScored: highestRecord(table, (row) => row.goals_for),
    bestDefence: lowestRecord(table, (row) => row.goals_against),
    mostGoalsConceded: highestRecord(table, (row) => row.goals_against),
    mostDraws: highestRecord(table, (row) => row.drawn),
  };
}
