type ScheduledFixture = {
  fixture_index: number;
  competition?: string;
  date: string;
  home_club: string;
  away_club: string;
  home_goals: number | null;
  playable?: boolean;
  watchable_final?: boolean;
};

export function fixturesForClubSchedule<T extends ScheduledFixture>(
  fixtures: T[],
  clubName: string,
): T[] {
  return fixtures.filter((fixture) =>
    [fixture.home_club, fixture.away_club].includes(clubName),
  );
}

export function cupRoundLabel(round: number): string {
  if (round === 7) return "FINAL";
  if (round === 6) return "SEMI-FINALS";
  if (round === 5) return "QUARTER-FINALS";
  return `ROUND ${round}`;
}

export function matchStageLabel(competition: string, round: number): string {
  if (["FA Cup", "League Cup"].includes(competition)) {
    return cupRoundLabel(round);
  }
  if (competition === "Pre-season friendly") {
    return `FRIENDLY ${round}`;
  }
  if (competition === "European Cup") {
    if (round === 4) return "FINAL";
    if (round === 3) return "GROUP PHASE";
    return `ROUND ${round}`;
  }
  if (["Cup Winners' Cup", "UEFA Cup"].includes(competition)) {
    if (round === 5) return "FINAL";
    if (round === 4) return "SEMI-FINALS";
    if (round === 3) return "QUARTER-FINALS";
    return `ROUND ${round}`;
  }
  return `WEEK ${round}`;
}

export function nextClubFixture<T extends ScheduledFixture>(
  fixtures: T[],
  clubName: string,
): T | undefined {
  return fixtures
    .filter(
      (fixture) =>
        fixture.playable !== false &&
        fixture.home_goals === null &&
        ([fixture.home_club, fixture.away_club].includes(clubName) ||
          fixture.watchable_final === true),
    )
    .sort(
      (left, right) =>
        left.date.localeCompare(right.date) ||
        left.fixture_index - right.fixture_index,
    )[0];
}
