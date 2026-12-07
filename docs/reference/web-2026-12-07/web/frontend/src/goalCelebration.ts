export type GoalCelebrationPlayer = Readonly<{
  name: string;
  engine_name?: string;
  position: string;
  assigned_role?: string;
}>;

export type GoalCelebrationStyle =
  "knee-slide" | "jump-turn" | "arms-up-run" | "pile-on";

export type GoalCelebrationPresentation = Readonly<{
  style: GoalCelebrationStyle;
  direction: "from-left" | "from-right";
}>;

const celebrationStyles: readonly GoalCelebrationStyle[] = [
  "knee-slide",
  "jump-turn",
  "arms-up-run",
  "pile-on",
];

function stableHash(value: string): number {
  let hash = 2166136261;
  for (const character of value) {
    hash ^= character.charCodeAt(0);
    hash = Math.imul(hash, 16777619);
  }

  return hash >>> 0;
}

export function goalCelebrationPresentation(
  actionId: string,
): GoalCelebrationPresentation {
  const hash = stableHash(actionId);

  return {
    style: celebrationStyles[hash % celebrationStyles.length],
    direction: (hash >>> 3) % 2 === 0 ? "from-left" : "from-right",
  };
}

function isGoalkeeper(player: GoalCelebrationPlayer): boolean {
  const role = (player.assigned_role ?? player.position).toLowerCase();

  return role === "gk" || role.includes("goalkeeper");
}

function isScorer(player: GoalCelebrationPlayer, scorerName: string): boolean {
  return player.name === scorerName || player.engine_name === scorerName;
}

export function selectGoalCelebrationPlayers(
  lineup: readonly GoalCelebrationPlayer[],
  scorerName: string,
  limit = 5,
): GoalCelebrationPlayer[] {
  const outfieldPlayers = lineup.filter((player) => !isGoalkeeper(player));
  const scorer = outfieldPlayers.find((player) => isScorer(player, scorerName));
  const teammates = outfieldPlayers.filter((player) => player !== scorer);

  return (scorer ? [scorer, ...teammates] : teammates).slice(0, limit);
}
