import type { MatchResult } from "./newspaper";
import type { MatchStatistics, TeamMatchStatistics } from "./matchStatistics";
import { confidenceLevel } from "./playerConfidence";
import { fitnessLevel, fitnessRisk } from "./playerFitness";
import { assessSquadNeeds, type SquadNeed } from "./squadAdvice";
import { tacticLabel, type TeamTactics } from "./teamTactics";

type ReportPlayer = {
  name: string;
  position: string;
  availability: string;
  condition: string;
  confidence: string;
  form: string;
  skill: string;
  statistics?: {
    recent_performance_ratings?: {
      fixture_index: number;
      rating_tenths: number;
    }[];
  };
};

export type PoorFormPlayer = {
  name: string;
  matches: number;
  averageRatingTenths: number;
};

export type AssistantSquadReport = {
  injuries: ReportPlayer[];
  fitnessConcerns: ReportPlayer[];
  confidenceHeadline: string;
  confidenceDetail: string;
  performanceHeadline: string;
  performanceDetail: string;
  recommendation: string;
  squadNeeds: SquadNeed[];
  tacticalFeedback: TacticalFeedback | null;
  poorForm: PoorFormPlayer[];
};

export type TacticalFeedback = {
  worked: string[];
  review: string[];
};

export function isAssistantSquadReport(
  value: unknown,
): value is AssistantSquadReport {
  if (!value || typeof value !== "object") return false;
  const report = value as Partial<AssistantSquadReport>;
  return (
    Array.isArray(report.injuries) &&
    Array.isArray(report.fitnessConcerns) &&
    Array.isArray(report.squadNeeds) &&
    typeof report.confidenceHeadline === "string" &&
    typeof report.confidenceDetail === "string" &&
    typeof report.performanceHeadline === "string" &&
    typeof report.performanceDetail === "string" &&
    typeof report.recommendation === "string" &&
    (report.poorForm === undefined || Array.isArray(report.poorForm)) &&
    (report.tacticalFeedback === null ||
      (Array.isArray(report.tacticalFeedback?.worked) &&
        Array.isArray(report.tacticalFeedback.review)))
  );
}

type TacticalMatch = {
  key: string;
  managedClub: string;
  homeClub: string;
  awayClub: string;
  homeGoals: number;
  awayGoals: number;
  tactics?: { home: TeamTactics; away: TeamTactics };
  statistics: MatchStatistics;
};

export function buildAssistantSquadReport(input: {
  players: ReportPlayer[];
  recentResults: readonly MatchResult[];
  recentFixtureIndexes?: readonly number[];
  tablePosition: { division: string; position: number } | null;
  latestMatch?: TacticalMatch | null;
}): AssistantSquadReport {
  const injuries = input.players.filter(
    (player) => player.availability === "Injured",
  );
  const fitnessConcerns = input.players
    .filter(
      (player) =>
        player.availability === "Available" &&
        fitnessRisk(player.condition) !== "low",
    )
    .sort(
      (left, right) =>
        fitnessLevel(left.condition) - fitnessLevel(right.condition) ||
        left.name.localeCompare(right.name),
    );
  const averageConfidence =
    input.players.reduce(
      (total, player) => total + confidenceLevel(player.confidence),
      0,
    ) / Math.max(1, input.players.length);
  const averageForm =
    input.players.reduce(
      (total, player) => total + fitnessLevel(player.form),
      0,
    ) / Math.max(1, input.players.length);
  const resultScore = input.recentResults.reduce(
    (total, result) => total + (result === "W" ? 2 : result === "L" ? -2 : 0),
    0,
  );
  const recentFixtures = new Set(input.recentFixtureIndexes ?? []);
  const poorForm = (recentFixtures.size === 4 ? input.players : [])
    .map((player) => {
      const ratings = (player.statistics?.recent_performance_ratings ?? [])
        .filter((rating) => recentFixtures.has(rating.fixture_index))
        .map((rating) => rating.rating_tenths);
      if (ratings.length < 3) return null;
      const averageRatingTenths = Math.round(
        ratings.reduce((total, rating) => total + rating, 0) / ratings.length,
      );
      return averageRatingTenths <= 62
        ? { name: player.name, matches: ratings.length, averageRatingTenths }
        : null;
    })
    .filter((player): player is PoorFormPlayer => player !== null)
    .sort(
      (left, right) =>
        left.averageRatingTenths - right.averageRatingTenths ||
        left.name.localeCompare(right.name),
    );

  const overConfident = input.players.filter(
    (player) => player.confidence === "Over-confident",
  ).length;
  const latestResult = input.recentResults.at(-1);
  const confidenceHeadline =
    overConfident >= Math.max(3, Math.ceil(input.players.length / 2))
      ? "Belief is tipping into complacency"
      : averageConfidence >= 5
        ? "The dressing room believes"
        : averageConfidence >= 4
          ? "Confidence remains positive"
          : averageConfidence >= 3
            ? "Belief is mixed"
            : "Confidence needs attention";
  const confidenceDetail =
    overConfident >= Math.max(3, Math.ceil(input.players.length / 2))
      ? `${overConfident} players may be taking results for granted. Keep standards high and minds focused.`
      : latestResult === "W" && averageConfidence < 4
        ? "Confidence remains fragile, but the latest win has lifted the group and stopped the slide. Another positive result would build real belief."
        : averageConfidence >= 5
          ? "The squad are responding strongly and expect to compete with anyone."
          : averageConfidence >= 4
            ? "Most players remain assured, with no broad confidence problem developing."
            : averageConfidence >= 3
              ? "Some players are carrying doubts. Clear selections and a good result would help."
              : "Heads are dropping across the group. The team need encouragement and a result.";
  const performanceHeadline =
    resultScore >= 4 && averageForm >= 4
      ? "Performance trend: strong"
      : resultScore <= -4 || averageForm < 3
        ? "Performance trend: concerning"
        : "Performance trend: steady";
  const tableContext = input.tablePosition
    ? ` The club currently sit ${input.tablePosition.position}${ordinalSuffix(input.tablePosition.position)} in ${input.tablePosition.division}.`
    : " The league table is not yet meaningful.";
  const performanceDetail =
    (input.recentResults.length > 0
      ? `Recent results read ${input.recentResults.join(" · ")}.`
      : "There are no competitive results to assess yet.") + tableContext;
  const recommendation =
    injuries.length > 0
      ? `Plan without ${injuries.map((player) => player.name).join(", ")} while they recover.`
      : fitnessConcerns.length >= 3
        ? "Rotate the side where possible; several players would benefit from a match off."
        : fitnessConcerns.length > 0
          ? `Consider resting ${fitnessConcerns.map((player) => player.name).join(", ")}.`
          : resultScore < 0
            ? "Fitness is sound; focus training on confidence and a positive response."
            : "The group is physically ready. Keep the current rhythm where possible.";

  return {
    injuries,
    fitnessConcerns,
    confidenceHeadline,
    confidenceDetail,
    performanceHeadline,
    performanceDetail,
    recommendation,
    squadNeeds: assessSquadNeeds(input.players),
    tacticalFeedback: input.latestMatch
      ? buildTacticalFeedback(input.latestMatch)
      : null,
    poorForm,
  };
}

export function buildTacticalFeedback(match: TacticalMatch): TacticalFeedback {
  const managedHome = match.managedClub === match.homeClub;
  const own = normalizeStatistics(
    managedHome ? match.statistics.home : match.statistics.away,
  );
  const opposition = normalizeStatistics(
    managedHome ? match.statistics.away : match.statistics.home,
  );
  const tactics = match.tactics?.[managedHome ? "home" : "away"];
  const ownGoals = managedHome ? match.homeGoals : match.awayGoals;
  const oppositionGoals = managedHome ? match.awayGoals : match.homeGoals;
  const worked = [
    own.possession >= 52
      ? `${instruction(tactics, "possession", "The possession plan")} helped us control ${own.possession}% of the ball.`
      : null,
    own.shots_on_target >= Math.max(2, opposition.shots_on_target)
      ? `${instruction(tactics, "passing", "Our passing approach")} produced ${own.shots_on_target} efforts on target.`
      : null,
    oppositionGoals <= 1 && opposition.shots_on_target <= 4
      ? `${instruction(tactics, "marking", "The marking plan")} limited them to ${opposition.shots_on_target} efforts on target.`
      : null,
    own.fouls <= opposition.fouls && own.yellow_cards + own.red_cards === 0
      ? `${instruction(tactics, "aggression", "Our approach without the ball")} kept us disciplined.`
      : null,
  ].filter((item): item is string => item !== null);
  const review = [
    own.possession < 48
      ? `${instruction(tactics, "possession", "The possession plan")} did not give us enough control; we had ${own.possession}% of the ball.`
      : null,
    own.shots_on_target < opposition.shots_on_target
      ? `${instruction(tactics, "passing", "Our passing approach")} left us creating fewer accurate efforts than the opposition.`
      : null,
    oppositionGoals >= 2 || opposition.shots_on_target >= 5
      ? `${instruction(tactics, "defence", "Our defensive line")} allowed ${opposition.shots_on_target} efforts on target and needs another look.`
      : null,
    own.offsides >= 3
      ? `${instruction(tactics, "positioning", "Our positioning")} contributed to ${own.offsides} offsides and disrupted attacks.`
      : null,
    own.fouls >= 5 || own.yellow_cards + own.red_cards >= 2
      ? `${instruction(tactics, "aggression", "Our aggression setting")} cost us rhythm through fouls and cards.`
      : null,
  ].filter((item): item is string => item !== null);

  if (worked.length === 0) {
    worked.push(
      ownGoals > oppositionGoals
        ? "The overall plan found a way to win, even without one dominant statistical strength."
        : "The side stayed competitive for spells, despite no single instruction clearly dominating the match.",
    );
  }
  if (review.length === 0) {
    review.push(
      ownGoals < oppositionGoals
        ? "The balance between creating chances and protecting our goal needs another look."
        : "I would still review whether the same plan will work against a different shape.",
    );
  }

  // Assistants are fallible: one report in five confidently misreads one signal.
  if (stableHash(match.key) % 5 === 0) {
    review.shift();
    worked.unshift(
      "I felt the overall tactical balance worked better than the raw figures suggest.",
    );
    if (review.length === 0) {
      review.push(
        "I would still review whether the same plan will work against a different shape.",
      );
    }
  }

  return { worked: worked.slice(0, 2), review: review.slice(0, 2) };
}

function normalizeStatistics(
  statistics: Partial<TeamMatchStatistics>,
): TeamMatchStatistics {
  return {
    possession: statistics.possession ?? 0,
    possession_sequences: statistics.possession_sequences ?? 0,
    shots: statistics.shots ?? 0,
    shots_on_target: statistics.shots_on_target ?? 0,
    shots_off_target: statistics.shots_off_target ?? 0,
    blocked_shots: statistics.blocked_shots ?? 0,
    hit_woodwork: statistics.hit_woodwork ?? 0,
    corners: statistics.corners ?? 0,
    offsides: statistics.offsides ?? 0,
    fouls: statistics.fouls ?? 0,
    yellow_cards: statistics.yellow_cards ?? 0,
    red_cards: statistics.red_cards ?? 0,
    saves: statistics.saves ?? 0,
  };
}

function instruction(
  tactics: TeamTactics | undefined,
  key: keyof TeamTactics,
  fallback: string,
): string {
  return tactics ? tacticLabel(key, tactics[key]) : fallback;
}

function stableHash(value: string): number {
  return [...value].reduce(
    (hash, character) => (hash * 31 + character.charCodeAt(0)) >>> 0,
    7,
  );
}

function ordinalSuffix(position: number): string {
  const remainder = position % 100;
  if (remainder >= 11 && remainder <= 13) return "th";
  return position % 10 === 1
    ? "st"
    : position % 10 === 2
      ? "nd"
      : position % 10 === 3
        ? "rd"
        : "th";
}
