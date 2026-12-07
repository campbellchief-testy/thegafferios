export type StandingRow = {
  club_name: string;
  played?: number;
  goals_for: number;
  goals_against: number;
  points: number;
};

export type CurrentTablePosition = {
  division: string;
  position: number;
  points: number;
  leaderPoints: number;
  runnerUpPoints: number;
  played: number;
  divisionSize: number;
  championshipClinched: boolean;
  europeanQualificationPoints: number | null;
  europeanFirstOutsidePoints: number | null;
};

export function defaultDivisionIndex<T extends { table: StandingRow[] }>(
  divisions: T[],
  club: string,
): number {
  const index = divisions.findIndex((division) =>
    division.table.some((row) => row.club_name === club),
  );
  return index < 0 ? 0 : index;
}

export function currentTablePosition<
  T extends { name: string; table: StandingRow[] },
>(divisions: T[], club: string): CurrentTablePosition | null {
  for (const division of divisions) {
    const index = division.table.findIndex((row) => row.club_name === club);
    if (index >= 0 && (division.table[index].played ?? 0) > 0) {
      const row = division.table[index];
      const divisionSize = division.table.length;
      const europeanQualificationRank =
        division.name === "Premier League" ? Math.min(2, divisionSize) : null;
      const leagueMatches = Math.max(0, (divisionSize - 1) * 2);
      const championshipClinched =
        index === 0 &&
        division.table.slice(1).every((rival) => {
          const rivalRemaining = Math.max(
            0,
            leagueMatches - (rival.played ?? 0),
          );
          return rival.points + rivalRemaining * 3 < row.points;
        });
      return {
        division: division.name,
        position: index + 1,
        points: row.points,
        leaderPoints: division.table[0]?.points ?? row.points,
        runnerUpPoints: division.table[1]?.points ?? row.points,
        played: row.played ?? 0,
        divisionSize,
        championshipClinched,
        europeanQualificationPoints:
          europeanQualificationRank === null
            ? null
            : (division.table[europeanQualificationRank - 1]?.points ?? null),
        europeanFirstOutsidePoints:
          europeanQualificationRank === null
            ? null
            : (division.table[europeanQualificationRank]?.points ?? null),
      };
    }
  }
  return null;
}
