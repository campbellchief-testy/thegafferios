type SquadPlayer = {
  selection_key: number;
  name: string;
  position: string;
};

export const squadFilters = [
  "All",
  "Goalkeeper",
  "Back",
  "Midfield",
  "Wing",
  "Striker",
] as const;

export const listedPlayerTypes = [
  "All",
  "Goalkeeper",
  "Defence",
  "Midfield",
  "Wing",
  "Striker",
] as const;

export const listedAgeBands = [
  "All",
  "Under 21",
  "21-25",
  "26-29",
  "30+",
] as const;
export const listedPriceBands = [
  "All",
  "Under £1m",
  "£1m-£5m",
  "£5m-£10m",
  "£10m+",
] as const;

export type ListedAgeBand = (typeof listedAgeBands)[number];
export type ListedPriceBand = (typeof listedPriceBands)[number];

const listedPositionsByType: Record<string, string[]> = {
  Goalkeeper: ["Goalkeeper"],
  Defence: ["Right back", "Left back", "Centre back"],
  Midfield: [
    "Defensive midfield",
    "Centre midfield",
    "Attacking midfield",
    "Right midfield",
    "Left midfield",
  ],
  Wing: ["Right wing", "Left wing"],
  Striker: ["Centre forward", "Striker"],
};

const positionOrder: Record<string, number> = {
  Goalkeeper: 0,
  "Right back": 1,
  "Left back": 2,
  "Centre back": 3,
  "Defensive midfield": 4,
  "Centre midfield": 5,
  "Right midfield": 6,
  "Left midfield": 7,
  "Attacking midfield": 8,
  "Centre forward": 9,
  "Right wing": 10,
  "Left wing": 11,
  Striker: 12,
};

const positionShorthands: Record<string, string> = {
  Goalkeeper: "GK",
  "Right back": "RB",
  "Left back": "LB",
  "Centre back": "CB",
  "Defensive midfield": "DM",
  "Centre midfield": "CM",
  "Attacking midfield": "AM",
  "Right midfield": "RM",
  "Left midfield": "LM",
  "Right wing": "RW",
  "Left wing": "LW",
  "Centre forward": "CF",
  Striker: "ST",
};

export function matchesSquadFilter(position: string, filter: string): boolean {
  if (filter === "All") return true;
  if (filter === "Goalkeeper") return position === "Goalkeeper";
  if (filter === "Back") return position.endsWith("back");
  if (filter === "Midfield") return position.includes("midfield");
  if (filter === "Wing") return position.endsWith("wing");
  if (filter === "Striker")
    return position === "Centre forward" || position === "Striker";
  return false;
}

export function listedPositions(type: string): string[] {
  return listedPositionsByType[type] ?? [];
}

export function positionShorthand(position: string): string {
  return positionShorthands[position] ?? position;
}

export function displayedPlayerValuation(
  age: number,
  formattedValuation: string,
): string {
  return age < 18 ? "-" : formattedValuation;
}

export function matchesListedPlayerFilters(
  position: string,
  type: string,
  exactPosition: string,
): boolean {
  if (exactPosition !== "All") return position === exactPosition;
  if (type === "All") return true;
  return listedPositions(type).includes(position);
}

export function matchesListedMarketFilters(
  player: { age: number; skill: string; valuation_minor_units: number },
  filters: { age: ListedAgeBand; ability: string; price: ListedPriceBand },
): boolean {
  const matchesAge =
    filters.age === "All" ||
    (filters.age === "Under 21" && player.age < 21) ||
    (filters.age === "21-25" && player.age >= 21 && player.age <= 25) ||
    (filters.age === "26-29" && player.age >= 26 && player.age <= 29) ||
    (filters.age === "30+" && player.age >= 30);
  const value = player.valuation_minor_units;
  const matchesPrice =
    filters.price === "All" ||
    (filters.price === "Under £1m" && value < 100_000_000) ||
    (filters.price === "£1m-£5m" &&
      value >= 100_000_000 &&
      value < 500_000_000) ||
    (filters.price === "£5m-£10m" &&
      value >= 500_000_000 &&
      value < 1_000_000_000) ||
    (filters.price === "£10m+" && value >= 1_000_000_000);

  return (
    matchesAge &&
    matchesPrice &&
    (filters.ability === "All" || player.skill === filters.ability)
  );
}

export function orderSquad<T extends SquadPlayer>(players: T[]): T[] {
  return [...players].sort((left, right) => {
    const positionDifference =
      (positionOrder[left.position] ?? 99) -
      (positionOrder[right.position] ?? 99);
    return (
      positionDifference ||
      left.name.localeCompare(right.name) ||
      left.selection_key - right.selection_key
    );
  });
}
