import { formationSlots } from "./formationLayout";
import {
  autoSelectBench,
  autoSelectLineup,
  lineupIssues,
} from "./lineupSelection";
import { positionSuitability } from "./positionSuitability";
import { fitnessLevel } from "./playerFitness";
import { defaultTeamTactics, type TeamTactics } from "./teamTactics";

export type RecoveryPlayer = {
  selection_key: number;
  name: string;
  position: string;
  skill: string;
  condition: string;
  availability: string;
};

export type RecoveryPlan = {
  title: string;
  formation: string;
  starting: number[];
  bench: number[];
  tactics: TeamTactics;
  mentality: string;
  explanation: string;
  keyPlayers: string[];
  cautions: string[];
  canApply: boolean;
  recommended: boolean;
};

export function buildRecoveryPlans(
  players: RecoveryPlayer[],
  objective: string,
): RecoveryPlan[] {
  const chasePoints = /climb|promotion|win the|challenge for|qualify/i.test(
    objective,
  );
  const byKey = new Map(
    players.map((player) => [player.selection_key, player]),
  );
  const makeShape = (formation: string) => {
    const starting = autoSelectLineup(players, formation);
    const slots = formationSlots(formation);
    let natural = 0;
    let makeshift = 0;
    const score = starting.reduce((score, key, index) => {
      const player = byKey.get(key);
      if (!player) return score - 1000;
      const suitability = positionSuitability(
        player.position,
        slots[index].role,
        formation,
        key,
        player.skill,
      );
      if (suitability === "Natural") natural++;
      if (["Makeshift", "Unsuitable"].includes(suitability)) makeshift++;
      const fit = {
        Natural: 100,
        Accomplished: 70,
        Competent: 40,
        Makeshift: 10,
        Unsuitable: -100,
      }[suitability];
      return score + fit + fitnessLevel(player.condition) * 2;
    }, 0);
    return { formation, starting, score, natural, makeshift };
  };
  const chooseShape = (formations: string[]) =>
    formations
      .map(makeShape)
      .sort(
        (left, right) =>
          right.score - left.score ||
          left.formation.localeCompare(right.formation),
      )[0];
  return [
    {
      title: "Stabilise first",
      shape: chooseShape(["4-5-1", "5-3-2", "4-4-2-dm"]),
      tactics: { ...defaultTeamTactics },
      mentality: "cautious",
    },
    {
      title: "Take the initiative",
      shape: chooseShape(["4-4-2-standard", "4-2-3-1", "4-3-3"]),
      tactics: {
        ...defaultTeamTactics,
        positioning: "push-forward",
        possession: "pass-quickly",
      },
      mentality: "attacking",
    },
  ].map((option, index) => {
    const { shape } = option;
    const bench = autoSelectBench(players, shape.starting);
    const selected = shape.starting.flatMap((key) =>
      byKey.has(key) ? [byKey.get(key)!] : [],
    );
    const issues = lineupIssues(
      players,
      shape.starting,
      bench,
      shape.formation,
    );
    const cautions = [...issues];
    if (shape.makeshift > 0)
      cautions.push(
        `${shape.makeshift} starting roles need makeshift or unsuitable cover. Check those players before committing.`,
      );
    const tired = selected.filter(
      (player) => fitnessLevel(player.condition) <= 2,
    );
    if (tired.length)
      cautions.push(
        `Low fitness: ${tired.map((player) => player.name).join(", ")}. Rest or rotation may be safer.`,
      );
    return {
      title: option.title,
      recommended: chasePoints ? index === 1 : index === 0,
      formation: shape.formation,
      starting: shape.starting,
      bench,
      tactics: option.tactics,
      mentality: option.mentality,
      explanation:
        index === 0
          ? `Work towards “${objective}” by protecting your shape, keeping the ball and avoiding unnecessary injury risk. This available XI has ${shape.natural} natural role fits.`
          : `Use a more positive approach to “${objective}”: push forward and release the ball quickly. This available XI has ${shape.natural} natural role fits; greater attacking intent also exposes the defence.`,
      keyPlayers: selected
        .filter((player) =>
          [
            "Goalkeeper",
            "Centre back",
            "Centre midfield",
            "Striker",
            "Centre forward",
          ].includes(player.position),
        )
        .slice(0, 4)
        .map((player) => `${player.name} (${player.position})`),
      cautions,
      canApply: issues.length === 0,
    };
  });
}

export function recoveryPlanDraft(plan: RecoveryPlan) {
  return {
    starting: [...plan.starting],
    bench: [...plan.bench],
    formation: plan.formation,
    mentality: plan.mentality,
    tactics: { ...plan.tactics },
    individual_tactics: {},
  };
}
