export type SquadAdvicePlayer = {
  position: string;
  skill: string;
};

export type SquadNeed = {
  area: string;
  urgency: "Priority" | "Consider" | "Covered";
  detail: string;
};

export type SquadUnit = "goalkeeper" | "defence" | "midfield" | "attack";

export function playersForUnit<T extends { position: string }>(
  players: readonly T[],
  unit: SquadUnit,
): T[] {
  return players.filter((player) => {
    const position = player.position.toLowerCase();
    if (unit === "goalkeeper") return position === "goalkeeper";
    if (unit === "defence") return position.includes("back");
    if (unit === "midfield") return position.includes("midfield");
    return (
      !position.includes("back") &&
      !position.includes("midfield") &&
      position !== "goalkeeper"
    );
  });
}

const skillRank: Record<string, number> = {
  None: 0,
  Terrible: 1,
  Bad: 2,
  "Not bad": 3,
  Good: 4,
  "Very good": 5,
  Excellent: 6,
  Superb: 7,
  Supremo: 8,
  Ace: 9,
};

const areas = [
  {
    area: "Goalkeeper",
    minimum: 2,
    matches: (position: string) => position === "Goalkeeper",
  },
  {
    area: "Central defence",
    minimum: 4,
    matches: (position: string) => position.includes("Centre back"),
  },
  {
    area: "Full back",
    minimum: 4,
    matches: (position: string) =>
      position.includes("Left back") || position.includes("Right back"),
  },
  {
    area: "Central midfield",
    minimum: 4,
    matches: (position: string) =>
      position.includes("Centre midfield") ||
      position.includes("Defensive midfield") ||
      position.includes("Attacking midfield"),
  },
  {
    area: "Wide midfield",
    minimum: 4,
    matches: (position: string) =>
      position.includes("Left midfield") ||
      position.includes("Right midfield") ||
      position.includes("Left wing") ||
      position.includes("Right wing"),
  },
  {
    area: "Attack",
    minimum: 4,
    matches: (position: string) =>
      position.includes("Centre forward") || position.includes("Striker"),
  },
];

export function assessSquadNeeds(
  players: readonly SquadAdvicePlayer[],
): SquadNeed[] {
  const squadAverage = average(players.map((player) => rank(player.skill)));

  return areas
    .map(({ area, minimum, matches }) => {
      const options = players.filter((player) => matches(player.position));
      const quality = average(options.map((player) => rank(player.skill)));
      const shortage = Math.max(0, minimum - options.length);
      const qualityGap = Math.max(0, squadAverage - quality);
      const score = shortage * 10 + qualityGap * 2;
      const urgency: SquadNeed["urgency"] =
        shortage > 0 ? "Priority" : qualityGap >= 1 ? "Consider" : "Covered";
      const detail =
        shortage > 0
          ? `${options.length} recognised option${options.length === 1 ? "" : "s"}; add ${shortage} for dependable depth.`
          : qualityGap >= 1
            ? `${options.length} options, but their assessed level trails the rest of the squad.`
            : `${options.length} options - all around the same level as the squad.`;

      return { area, urgency, detail, score };
    })
    .sort(
      (left, right) =>
        right.score - left.score || left.area.localeCompare(right.area),
    )
    .slice(0, 3)
    .map(({ area, urgency, detail }) => ({ area, urgency, detail }));
}

function rank(skill: string): number {
  return skillRank[skill] ?? 0;
}

function average(values: number[]): number {
  return values.length === 0
    ? 0
    : values.reduce((total, value) => total + value, 0) / values.length;
}
