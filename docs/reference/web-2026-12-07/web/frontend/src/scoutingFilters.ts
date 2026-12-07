export type ScoutingAgeBand =
  "All" | "16-18" | "18-20" | "21-23" | "23-26" | "27-30" | "30+";

export type ScoutingOrigin = "All" | "Domestic" | "Foreign";

export type ScoutingPlayer = {
  age: number;
  country: string;
  position: string;
  skill: string;
};

const ageBands: Record<
  Exclude<ScoutingAgeBand, "All" | "30+">,
  [number, number]
> = {
  "16-18": [16, 18],
  "18-20": [18, 20],
  "21-23": [21, 23],
  "23-26": [23, 26],
  "27-30": [27, 30],
};

export const scoutingAgeBands: ScoutingAgeBand[] = [
  "All",
  "16-18",
  "18-20",
  "21-23",
  "23-26",
  "27-30",
  "30+",
];

export function matchesScoutingFilters(
  player: ScoutingPlayer,
  filters: {
    position: string;
    age: ScoutingAgeBand;
    origin: ScoutingOrigin;
    ability: string;
    domesticCountry: string;
  },
) {
  if (filters.position !== "All" && player.position !== filters.position)
    return false;
  if (filters.ability !== "All" && player.skill !== filters.ability)
    return false;
  if (
    filters.origin === "Domestic" &&
    player.country !== filters.domesticCountry
  )
    return false;
  if (
    filters.origin === "Foreign" &&
    player.country === filters.domesticCountry
  )
    return false;
  if (filters.age === "All") return true;
  if (filters.age === "30+") return player.age >= 30;

  const [minimum, maximum] = ageBands[filters.age];
  return player.age >= minimum && player.age <= maximum;
}
