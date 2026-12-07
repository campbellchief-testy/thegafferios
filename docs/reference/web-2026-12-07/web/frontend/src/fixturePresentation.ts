export function fixtureVenue(
  homeClub: string,
  managedClub: string,
): "home" | "away" {
  return homeClub === managedClub ? "home" : "away";
}

export function fixtureCompetitionClass(competition: string): string {
  if (competition === "FA Cup") return "fixture-fa-cup";
  if (competition === "League Cup") return "fixture-league-cup";

  return "fixture-other-competition";
}

export function fixtureResult(
  homeClub: string,
  managedClub: string,
  homeGoals: number | null,
  awayGoals: number | null,
): "win" | "draw" | "loss" | null {
  if (homeGoals === null || awayGoals === null) return null;
  if (homeGoals === awayGoals) return "draw";

  const managedClubWon =
    homeClub === managedClub ? homeGoals > awayGoals : awayGoals > homeGoals;

  return managedClubWon ? "win" : "loss";
}
