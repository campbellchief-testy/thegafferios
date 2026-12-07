export type ClubDirectoryEntry = {
  name: string;
  division: string;
  country: string;
};

export function clubsGroupedByCountry(
  clubs: ClubDirectoryEntry[],
): { country: string; clubs: ClubDirectoryEntry[] }[] {
  const groups = new Map<string, ClubDirectoryEntry[]>();
  for (const club of clubs) {
    const country = club.country.trim() || "Unknown";
    groups.set(country, [...(groups.get(country) ?? []), club]);
  }

  return [...groups.entries()]
    .sort(([left], [right]) => left.localeCompare(right))
    .map(([country, countryClubs]) => ({
      country,
      clubs: [...countryClubs].sort((left, right) =>
        left.name.localeCompare(right.name),
      ),
    }));
}
