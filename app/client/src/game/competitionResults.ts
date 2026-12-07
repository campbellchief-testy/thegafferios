export type CompetitionResultFixture = {
  fixture_index: number;
  round: number;
  date: string;
  home_club: string;
  away_club: string;
  home_goals: number | null;
  away_goals: number | null;
  leg?: number | null;
  group?: string | null;
  group_matchday?: number | null;
  resolved_by?: "aggregate" | "away-goals" | "penalties" | null;
};

export type CompetitionResultSlot = {
  round: number;
  date: string;
  stage?: string;
  leg?: number | null;
};

export type CompetitionRoundSection = {
  key: string;
  round: number;
  groupMatchday: number | null;
  fixtures: CompetitionResultFixture[];
  slots: CompetitionResultSlot[];
};

export type CompetitionTie = {
  key: string;
  homeClub: string;
  awayClub: string;
  fixtures: CompetitionResultFixture[];
};

export function buildCompetitionRoundSections(
  fixtures: CompetitionResultFixture[],
  slots: CompetitionResultSlot[],
): CompetitionRoundSection[] {
  const sections = new Map<string, CompetitionRoundSection>();
  const sectionFor = (
    round: number,
    groupMatchday: number | null,
  ): CompetitionRoundSection => {
    const key = `${round}:${groupMatchday ?? "round"}`;
    const existing = sections.get(key);
    if (existing) return existing;

    const section = {
      key,
      round,
      groupMatchday,
      fixtures: [],
      slots: [],
    };
    sections.set(key, section);
    return section;
  };

  for (const fixture of fixtures) {
    sectionFor(fixture.round, fixture.group_matchday ?? null).fixtures.push(
      fixture,
    );
  }
  for (const slot of slots) {
    sectionFor(slot.round, null).slots.push(slot);
  }

  return [...sections.values()]
    .map((section) => ({
      ...section,
      fixtures: [...section.fixtures].sort(
        (left, right) =>
          (left.leg ?? 0) - (right.leg ?? 0) ||
          left.fixture_index - right.fixture_index,
      ),
      slots: [...section.slots].sort(
        (left, right) =>
          (left.leg ?? 0) - (right.leg ?? 0) ||
          left.date.localeCompare(right.date),
      ),
    }))
    .sort(
      (left, right) =>
        left.round - right.round ||
        (left.groupMatchday ?? 0) - (right.groupMatchday ?? 0),
    );
}

export function buildCompetitionTies(
  fixtures: CompetitionResultFixture[],
): CompetitionTie[] {
  const ties = new Map<string, CompetitionTie>();

  for (const fixture of fixtures) {
    const clubs = [fixture.home_club, fixture.away_club].sort((left, right) =>
      left.localeCompare(right),
    );
    const key = `${fixture.round}:${fixture.group_matchday ?? "knockout"}:${clubs.join("::")}`;
    const existing = ties.get(key);
    if (existing) {
      existing.fixtures.push(fixture);
      continue;
    }

    ties.set(key, {
      key,
      homeClub: fixture.home_club,
      awayClub: fixture.away_club,
      fixtures: [fixture],
    });
  }

  return [...ties.values()].map((tie) => {
    const orderedFixtures = [...tie.fixtures].sort(
      (left, right) =>
        (left.leg ?? 0) - (right.leg ?? 0) ||
        left.fixture_index - right.fixture_index,
    );

    return {
      ...tie,
      homeClub: orderedFixtures[0].home_club,
      awayClub: orderedFixtures[0].away_club,
      fixtures: orderedFixtures,
    };
  });
}

export function aggregateForTie(
  tie: CompetitionTie,
): { home: number; away: number } | null {
  if (
    tie.fixtures.length < 2 ||
    tie.fixtures.some(
      (fixture) => fixture.home_goals === null || fixture.away_goals === null,
    )
  ) {
    return null;
  }

  let home = 0;
  let away = 0;
  for (const fixture of tie.fixtures) {
    if (fixture.home_club === tie.homeClub) {
      home += fixture.home_goals ?? 0;
      away += fixture.away_goals ?? 0;
    } else {
      home += fixture.away_goals ?? 0;
      away += fixture.home_goals ?? 0;
    }
  }

  return { home, away };
}
