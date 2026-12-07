export type ClubDivisionLookup = Record<string, string>;

export function divisionColourClass(division?: string): string {
  switch (division) {
    case "Euro Super League":
    case "Super League":
      return "club-division-super-league";
    case "Premier League":
      return "club-division-premier-league";
    case "Championship":
      return "club-division-championship";
    case "League One":
      return "club-division-league-one";
    case "League Two":
      return "club-division-league-two";
    case "European non-league":
      return "club-division-european";
    case "English non-league":
      return "club-division-english-non-league";
    default:
      return "";
  }
}
