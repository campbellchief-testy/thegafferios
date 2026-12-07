export type TeamMatchStatistics = Readonly<{
  possession: number;
  possession_sequences: number;
  shots: number;
  shots_on_target: number;
  shots_off_target: number;
  blocked_shots: number;
  hit_woodwork: number;
  corners: number;
  offsides: number;
  fouls: number;
  yellow_cards: number;
  red_cards: number;
  saves: number;
}>;

export type MatchStatistics = Readonly<{
  home: Partial<TeamMatchStatistics>;
  away: Partial<TeamMatchStatistics>;
}>;

export type MatchStatisticRow = Readonly<{
  key: keyof TeamMatchStatistics;
  label: string;
  home: string;
  away: string;
}>;

const labels: readonly [keyof TeamMatchStatistics, string][] = [
  ["possession", "Possession"],
  ["shots", "Shots"],
  ["shots_on_target", "On target"],
  ["shots_off_target", "Off target"],
  ["blocked_shots", "Blocked"],
  ["hit_woodwork", "Woodwork"],
  ["saves", "Saves"],
  ["corners", "Corners"],
  ["offsides", "Offsides"],
  ["fouls", "Fouls"],
  ["yellow_cards", "Yellow cards"],
  ["red_cards", "Red cards"],
];

export function matchStatisticRows(
  statistics: MatchStatistics,
): MatchStatisticRow[] {
  const homePossession = statisticValue(statistics.home.possession);
  const awayPossession = statisticValue(statistics.away.possession);
  const possessionTotal = homePossession + awayPossession;
  const normalizedHomePossession =
    possessionTotal === 100
      ? homePossession
      : possessionTotal === 0
        ? 50
        : Math.round((homePossession * 100) / possessionTotal);

  return labels.map(([key, label]) => ({
    key,
    label,
    home: formatStatistic(
      key,
      key === "possession"
        ? normalizedHomePossession
        : statisticValue(statistics.home[key]),
    ),
    away: formatStatistic(
      key,
      key === "possession"
        ? 100 - normalizedHomePossession
        : statisticValue(statistics.away[key]),
    ),
  }));
}

function statisticValue(value: number | undefined): number {
  return Number.isFinite(value) ? (value ?? 0) : 0;
}

function formatStatistic(
  key: keyof TeamMatchStatistics,
  value: number,
): string {
  return key === "possession" ? `${value}%` : String(value);
}
