import { formationSlots } from "./formationLayout";
import { positionSuitability } from "./positionSuitability";
import { fitnessLevel } from "./playerFitness";
import { filledSkillSegments } from "./qualitativeSkills";

type SelectablePlayer = {
  selection_key: number;
  position: string;
  skill: string;
  condition: string;
  availability: string;
};

const suitabilityRank: Record<string, number> = {
  Natural: 5,
  Accomplished: 4,
  Competent: 3,
  Makeshift: 2,
  Unsuitable: 1,
};

const selectionPositionOrder: Record<string, number> = {
  Goalkeeper: 0,
  "Right back": 1,
  "Left back": 2,
  "Centre back": 3,
  "Defensive midfield": 4,
  "Centre midfield": 5,
  "Attacking midfield": 6,
  "Right midfield": 7,
  "Left midfield": 8,
  "Right wing": 9,
  "Left wing": 10,
  "Centre forward": 11,
  Striker: 12,
};

function compareForRole<T extends SelectablePlayer>(
  left: T,
  right: T,
  role: string,
  formation?: string,
): number {
  return (
    suitabilityRank[
      positionSuitability(
        right.position,
        role,
        formation,
        right.selection_key,
        right.skill,
      )
    ] -
      suitabilityRank[
        positionSuitability(
          left.position,
          role,
          formation,
          left.selection_key,
          left.skill,
        )
      ] ||
    fitnessLevel(right.condition) - fitnessLevel(left.condition) ||
    filledSkillSegments(right.skill) - filledSkillSegments(left.skill) ||
    left.selection_key - right.selection_key
  );
}

type LineupSelection = {
  score: number;
  playerKeys: number[];
};

function roleSelectionScore(
  player: SelectablePlayer,
  role: string,
  formation: string,
): number {
  const suitability =
    suitabilityRank[
      positionSuitability(
        player.position,
        role,
        formation,
        player.selection_key,
        player.skill,
      )
    ];

  // Preserve the picker priorities across the whole XI: one suitability grade
  // is worth more than every possible fitness or skill difference in a team,
  // and one fitness grade is worth more than every possible skill difference.
  return (
    suitability * 1_000_000_000 +
    fitnessLevel(player.condition) * 1_000_000 +
    filledSkillSegments(player.skill) * 1_000
  );
}

function isPreferredSelection(
  candidate: LineupSelection,
  current: LineupSelection | undefined,
): boolean {
  if (!current || candidate.score !== current.score)
    return !current || candidate.score > current.score;

  for (let index = 0; index < candidate.playerKeys.length; index += 1) {
    if (candidate.playerKeys[index] === current.playerKeys[index]) continue;
    const candidateKey =
      candidate.playerKeys[index] < 0
        ? Number.MAX_SAFE_INTEGER
        : candidate.playerKeys[index];
    const currentKey =
      current.playerKeys[index] < 0
        ? Number.MAX_SAFE_INTEGER
        : current.playerKeys[index];
    return candidateKey < currentKey;
  }
  return false;
}

function selectedSlotCount(mask: number): number {
  let count = 0;
  for (let remaining = mask; remaining > 0; remaining >>= 1) {
    count += remaining & 1;
  }
  return count;
}

export function orderSelectionPlayers<T extends SelectablePlayer>(
  players: T[],
): T[] {
  return [...players].sort(
    (left, right) =>
      (selectionPositionOrder[left.position] ?? 99) -
        (selectionPositionOrder[right.position] ?? 99) ||
      left.selection_key - right.selection_key,
  );
}

export function bestPlayerForRole<T extends SelectablePlayer>(
  players: T[],
  role: string,
  formation?: string,
): T | null {
  return (
    players
      .filter((player) => player.availability === "Available")
      .sort((left, right) => compareForRole(left, right, role, formation))[0] ??
    null
  );
}

export function autoSelectLineup<T extends SelectablePlayer>(
  players: T[],
  formation: string,
): number[] {
  const available = players.filter(
    (player) => player.availability === "Available",
  );
  const slots = formationSlots(formation);
  const stateCount = 1 << slots.length;
  let selections: Array<LineupSelection | undefined> = Array(stateCount);
  selections[0] = {
    score: 0,
    playerKeys: Array(slots.length).fill(-1),
  };

  // Assign each available player to at most one slot. With eleven slots this
  // dynamic programme is small (2^11 states) while considering the balance of
  // the complete side instead of making eleven isolated greedy choices.
  for (const player of available) {
    const next = [...selections];
    for (let mask = 0; mask < stateCount; mask += 1) {
      const selection = selections[mask];
      if (!selection) continue;
      for (let slotIndex = 0; slotIndex < slots.length; slotIndex += 1) {
        const slotBit = 1 << slotIndex;
        if ((mask & slotBit) !== 0) continue;
        if (
          player.position === "Goalkeeper" &&
          slots[slotIndex].role !== "Goalkeeper"
        )
          continue;
        const playerKeys = [...selection.playerKeys];
        playerKeys[slotIndex] = player.selection_key;
        const candidate = {
          score:
            selection.score +
            roleSelectionScore(player, slots[slotIndex].role, formation),
          playerKeys,
        };
        const nextMask = mask | slotBit;
        if (isPreferredSelection(candidate, next[nextMask])) {
          next[nextMask] = candidate;
        }
      }
    }
    selections = next;
  }

  let best: LineupSelection | undefined;
  let mostSelected = -1;
  for (let mask = 0; mask < stateCount; mask += 1) {
    const selection = selections[mask];
    const count = selectedSlotCount(mask);
    if (!selection || count < mostSelected) continue;
    if (count > mostSelected || isPreferredSelection(selection, best)) {
      mostSelected = count;
      best = selection;
    }
  }

  return best?.playerKeys ?? Array(slots.length).fill(-1);
}

export function autoSelectionReasons<
  T extends SelectablePlayer & { name: string },
>(players: T[], selection: number[], formation: string): string[] {
  const slots = formationSlots(formation);
  return selection.flatMap((playerKey, index) => {
    const selected = players.find(
      (player) => player.selection_key === playerKey,
    );
    if (!selected) return [];
    const role = slots[index]?.role ?? "position";
    const suitability = positionSuitability(
      selected.position,
      role,
      formation,
      selected.selection_key,
      selected.skill,
    );
    const alternative = players
      .filter(
        (player) =>
          player.selection_key !== playerKey &&
          player.availability === "Available" &&
          !selection.includes(player.selection_key),
      )
      .sort((left, right) => compareForRole(left, right, role, formation))[0];
    const alternativeSuitability = alternative
      ? positionSuitability(
          alternative.position,
          role,
          formation,
          alternative.selection_key,
          alternative.skill,
        )
      : null;
    const decisiveDifference = alternative
      ? suitabilityRank[suitability] !==
        suitabilityRank[alternativeSuitability ?? "Unsuitable"]
        ? `better role fit (${suitability} versus ${alternativeSuitability})`
        : fitnessLevel(selected.condition) !==
            fitnessLevel(alternative.condition)
          ? `better fitness (${selected.condition} versus ${alternative.condition})`
          : filledSkillSegments(selected.skill) !==
              filledSkillSegments(alternative.skill)
            ? `stronger assessed skill (${selected.skill} versus ${alternative.skill})`
            : "the deterministic squad-order tiebreak"
      : null;
    const comparison = alternative
      ? ` Chosen ahead of ${alternative.name} because of ${decisiveDifference}; ${alternative.name} was ${alternativeSuitability}, ${alternative.condition}, ${alternative.skill}.`
      : " Best available fit.";
    return [
      `${role}: ${selected.name} was ${suitability}, ${selected.condition}, ${selected.skill}.${comparison}`,
    ];
  });
}

export function fitPlayersToFormation<
  T extends Pick<SelectablePlayer, "selection_key" | "position" | "skill">,
>(players: T[], formation: string): T[] {
  const playerKeys = autoSelectLineup(
    players.map((player) => ({
      ...player,
      condition: "Excellent",
      availability: "Available",
    })),
    formation,
  );
  const playersByKey = new Map(
    players.map((player) => [player.selection_key, player]),
  );

  return playerKeys.flatMap((playerKey) => {
    const player = playersByKey.get(playerKey);
    return player ? [player] : [];
  });
}

export function autoSelectBench<T extends SelectablePlayer>(
  players: T[],
  starting: number[],
): number[] {
  const candidates = players
    .filter(
      (player) =>
        player.availability === "Available" &&
        !starting.includes(player.selection_key),
    )
    .sort(
      (left, right) =>
        fitnessLevel(right.condition) - fitnessLevel(left.condition) ||
        filledSkillSegments(right.skill) - filledSkillSegments(left.skill) ||
        left.selection_key - right.selection_key,
    );
  const selected: T[] = [];
  const positionGroups = [
    ["Left back", "Centre back", "Right back", "Defensive midfield"],
    [
      "Left midfield",
      "Centre midfield",
      "Right midfield",
      "Attacking midfield",
    ],
    ["Centre forward", "Striker", "Left wing", "Right wing"],
    ["Goalkeeper"],
  ];

  for (const positions of positionGroups) {
    const player = candidates.find(
      (candidate) =>
        positions.includes(candidate.position) && !selected.includes(candidate),
    );
    if (player) selected.push(player);
  }

  for (const player of candidates.filter(
    (candidate) => candidate.position !== "Goalkeeper",
  )) {
    if (selected.length >= 5) break;
    if (!selected.includes(player)) selected.push(player);
  }

  for (const player of candidates) {
    if (selected.length >= 5) break;
    if (!selected.includes(player)) selected.push(player);
  }

  return selected.slice(0, 5).map((player) => player.selection_key);
}

export function reconcileSavedLineup<T extends SelectablePlayer>(
  players: T[],
  formation: string,
  savedStarting: number[],
  savedBench: number[],
): { starting: number[]; bench: number[] } {
  const availableKeys = new Set(
    players
      .filter((player) => player.availability === "Available")
      .map((player) => player.selection_key),
  );
  const assignedStarting = savedStarting.filter((playerKey) => playerKey >= 0);
  const savedStartingIsValid =
    savedStarting.length === 11 &&
    new Set(assignedStarting).size === assignedStarting.length &&
    assignedStarting.every((playerKey) => availableKeys.has(playerKey));
  const starting = savedStartingIsValid
    ? [...savedStarting]
    : autoSelectLineup(players, formation);
  const starters = new Set(starting);
  const bench = [...new Set(savedBench)].filter(
    (playerKey) => availableKeys.has(playerKey) && !starters.has(playerKey),
  );

  for (const playerKey of autoSelectBench(players, starting)) {
    if (bench.length >= 5) break;
    if (!bench.includes(playerKey)) bench.push(playerKey);
  }

  return { starting, bench: bench.slice(0, 5) };
}

export function benchWithoutStarters(
  bench: number[],
  starting: number[],
): number[] {
  const starters = new Set(starting);
  return [...new Set(bench)]
    .filter((playerKey) => !starters.has(playerKey))
    .slice(0, 5);
}

export function playersInFormationOrder<T extends { selection_key: number }>(
  players: T[],
  starting: number[],
): Array<T | undefined> {
  const byKey = new Map(
    players.map((player) => [player.selection_key, player]),
  );
  return starting.map((key) => byKey.get(key));
}

export function assignPlayerToSlot(
  starting: number[],
  playerKey: number,
  slotIndex: number,
): number[] {
  const next = [...starting];
  const currentIndex = next.indexOf(playerKey);
  const displaced = next[slotIndex];
  next[slotIndex] = playerKey;
  if (currentIndex >= 0 && currentIndex !== slotIndex) {
    next[currentIndex] = displaced;
  }
  return next;
}

export function clearPlayerFromLineupSlot(
  starting: number[],
  playerKey: number,
): number[] {
  return starting.map((key) => (key === playerKey ? -1 : key));
}

export function assignPlayerToBenchSlot(
  starting: number[],
  bench: number[],
  playerKey: number,
  slotIndex: number,
): { starting: number[]; bench: number[] } {
  const nextStarting = clearPlayerFromLineupSlot(starting, playerKey);
  const nextBench = [...bench];
  const currentIndex = nextBench.indexOf(playerKey);
  const boundedSlot = Math.max(0, Math.min(4, slotIndex));

  if (currentIndex === boundedSlot) {
    return { starting: nextStarting, bench: nextBench };
  }

  if (currentIndex >= 0) {
    if (boundedSlot < nextBench.length) {
      [nextBench[currentIndex], nextBench[boundedSlot]] = [
        nextBench[boundedSlot],
        nextBench[currentIndex],
      ];
    } else {
      nextBench.splice(currentIndex, 1);
      nextBench.push(playerKey);
    }
  } else if (boundedSlot < nextBench.length) {
    nextBench[boundedSlot] = playerKey;
  } else if (nextBench.length < 5) {
    nextBench.push(playerKey);
  }

  return { starting: nextStarting, bench: nextBench.slice(0, 5) };
}

export function lineupIssues(
  players: Array<{
    selection_key: number;
    name: string;
    position: string;
    availability: string;
  }>,
  starting: number[],
  bench: number[],
  formation: string,
): string[] {
  const slots = formationSlots(formation);
  const selected = playersInFormationOrder(players, starting);
  const issues: string[] = [];
  if (starting.length !== 11 || selected.some((player) => !player)) {
    issues.push(
      "Select exactly eleven starting players and fill every empty position.",
    );
  }
  if (
    new Set(starting).size !== starting.length ||
    new Set(bench).size !== bench.length ||
    bench.some((key) => starting.includes(key))
  ) {
    issues.push("Each player can occupy only one starting or substitute slot.");
  }
  if (bench.length > 5) issues.push("Select no more than five substitutes.");
  selected.forEach((player, index) => {
    if (
      player?.position === "Goalkeeper" &&
      slots[index]?.role !== "Goalkeeper"
    ) {
      issues.push(
        `Move ${player.name} out of ${slots[index]?.role ?? "the outfield"}. A goalkeeper may only occupy the GK slot.`,
      );
    }
  });
  for (const key of new Set([...starting, ...bench])) {
    const player = players.find((player) => player.selection_key === key);
    if (player && player.availability !== "Available") {
      issues.push(
        `${player.name} is unavailable and must be removed from the team or substitutes.`,
      );
    } else if (!player && bench.includes(key)) {
      issues.push(
        "A selected substitute is no longer in the squad and must be removed.",
      );
    }
  }
  return issues;
}

export function benchAfterStarterAssignment(
  players: Array<{ selection_key: number; availability: string }>,
  starting: number[],
  bench: number[],
  playerKey: number,
  slotIndex: number,
): number[] {
  if (starting.includes(playerKey)) return bench;
  const displaced = starting[slotIndex];
  const available = players.some(
    (player) =>
      player.selection_key === displaced && player.availability === "Available",
  );
  return [
    ...bench.filter((key) => key !== playerKey),
    ...(available && !bench.includes(displaced) ? [displaced] : []),
  ].slice(0, 5);
}

export function starterPlacementIssue(
  player: { name: string; position: string; availability: string },
  role: string,
): string | null {
  if (player.availability !== "Available")
    return `${player.name} is ${player.availability.toLowerCase()} and cannot be selected.`;
  if (player.position === "Goalkeeper" && role !== "Goalkeeper")
    return `${player.name} is a goalkeeper. Choose the GK position or a substitute slot.`;
  return null;
}
