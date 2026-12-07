import { describe, expect, it } from "vitest";
import { formationSlots } from "./formationLayout";
import {
  starterPlacementIssue,
  assignPlayerToBenchSlot,
  assignPlayerToSlot,
  autoSelectBench,
  autoSelectLineup,
  autoSelectionReasons,
  benchAfterStarterAssignment,
  lineupIssues,
  benchWithoutStarters,
  bestPlayerForRole,
  clearPlayerFromLineupSlot,
  fitPlayersToFormation,
  orderSelectionPlayers,
  playersInFormationOrder,
  reconcileSavedLineup,
} from "./lineupSelection";

const selectable = (
  selection_key: number,
  position: string,
  skill = "Good",
  condition = "Good",
  availability = "Available",
) => ({ selection_key, position, skill, condition, availability });

describe("lineup slot assignment", () => {
  const players = [
    { selection_key: 30, name: "Davidson" },
    { selection_key: 10, name: "Campbell" },
    { selection_key: 20, name: "Hopkirk" },
  ];

  it("renders players in tactical slot order rather than squad order", () => {
    expect(
      playersInFormationOrder(players, [10, 20, 30]).map(
        (player) => player?.name,
      ),
    ).toEqual(["Campbell", "Hopkirk", "Davidson"]);
  });

  it("reassigns the selected eleven to their best roles in a new formation", () => {
    const selected = [
      selectable(1, "Goalkeeper"),
      selectable(2, "Centre forward"),
      selectable(3, "Right wing"),
      selectable(4, "Left back"),
      selectable(5, "Centre back"),
      selectable(6, "Centre midfield"),
      selectable(7, "Right back"),
      selectable(8, "Left wing"),
      selectable(9, "Defensive midfield"),
      selectable(10, "Centre back"),
      selectable(11, "Centre midfield"),
    ];

    const fitted = fitPlayersToFormation(selected, "4-3-3");

    expect(fitted.map((player) => player.selection_key)).toEqual([
      1, 4, 5, 10, 7, 6, 9, 11, 8, 2, 3,
    ]);
  });

  it("swaps an existing player with the selected shirt", () => {
    expect(assignPlayerToSlot([10, 20, 30], 20, 2)).toEqual([10, 30, 20]);
  });

  it("replaces a shirt with a player from outside the eleven", () => {
    expect(assignPlayerToSlot([10, 20, 30], 40, 2)).toEqual([10, 20, 40]);
  });

  it("leaves the tactical slot empty when a starter moves to the bench", () => {
    expect(clearPlayerFromLineupSlot([10, 20, 30], 20)).toEqual([10, -1, 30]);
    expect(assignPlayerToSlot([10, -1, 30], 40, 1)).toEqual([10, 40, 30]);
  });

  it("moves a starter into an exact bench slot", () => {
    expect(assignPlayerToBenchSlot([10, 20, 30], [40, 50], 20, 1)).toEqual({
      starting: [10, -1, 30],
      bench: [40, 20],
    });
  });

  it("reorders existing substitutes without duplicating them", () => {
    expect(assignPlayerToBenchSlot([10, 20, 30], [40, 50, 60], 40, 2)).toEqual({
      starting: [10, 20, 30],
      bench: [60, 50, 40],
    });
  });

  it("prioritises a natural fit over a more skilled makeshift player", () => {
    const squad = formationSlots("4-3-3").map((slot, index) => ({
      selection_key: index,
      position: slot.role,
      skill: index === 8 ? "Terrible" : "Good",
      condition: "Good",
      availability: "Available",
    }));
    squad.push({
      selection_key: 99,
      position: "Centre midfield",
      skill: "Ace",
      condition: "Good",
      availability: "Available",
    });
    expect(autoSelectLineup(squad, "4-3-3")[8]).toBe(8);
  });

  it("chooses the most skilled player when suitability is equal", () => {
    const squad = formationSlots("4-3-3").map((slot, index) => ({
      selection_key: index,
      position: slot.role,
      skill: "Good",
      condition: "Good",
      availability: "Available",
    }));
    squad.push({
      selection_key: 99,
      position: "Left wing",
      skill: "Ace",
      condition: "Good",
      availability: "Available",
    });
    expect(autoSelectLineup(squad, "4-3-3")[8]).toBe(99);
  });

  it("auto-selects the fitter player before a more skilled equal fit", () => {
    const squad = formationSlots("4-3-3").map((slot, index) => ({
      selection_key: index,
      position: slot.role,
      skill: "Good",
      condition: index === 8 ? "Excellent" : "Good",
      availability: "Available",
    }));
    squad.push({
      selection_key: 99,
      position: "Left wing",
      skill: "Ace",
      condition: "Good",
      availability: "Available",
    });

    expect(autoSelectLineup(squad, "4-3-3")[8]).toBe(8);
  });

  it("keeps a natural full-back for the full-back slot when balancing the XI", () => {
    const fixedPlayers = formationSlots("4-3-3")
      .filter((_, index) => ![1, 2, 3, 4].includes(index))
      .map((slot, index) => selectable(index, slot.role));
    const defenders = [
      selectable(20, "Right back"),
      selectable(21, "Right back"),
      selectable(22, "Right back"),
      selectable(23, "Attacking midfield"),
    ];

    const selected = autoSelectLineup([...fixedPlayers, ...defenders], "4-3-3");

    expect([20, 21, 22]).toContain(selected[4]);
    expect(selected[4]).not.toBe(23);
  });

  it("keeps formation slots aligned when fewer than eleven players are available", () => {
    const selected = autoSelectLineup(
      [selectable(1, "Goalkeeper"), selectable(2, "Left back")],
      "4-4-2-standard",
    );

    expect(selected).toHaveLength(11);
    expect(selected[0]).toBe(1);
    expect(selected[1]).toBe(2);
    expect(selected.slice(2)).toEqual(Array(9).fill(-1));
  });

  it("never auto-picks a reserve even when they are the strongest option", () => {
    const squad = formationSlots("4-3-3").map((slot, index) => ({
      selection_key: index,
      position: slot.role,
      skill: "Good",
      condition: "Good",
      availability: "Available",
    }));
    squad.push({
      selection_key: 99,
      position: "Left wing",
      skill: "Ace",
      condition: "Good",
      availability: "Reserves",
    });
    expect(autoSelectLineup(squad, "4-3-3")).not.toContain(99);
  });

  it("builds a balanced five-player bench from the best broad position cover", () => {
    const squad = [
      [1, "Goalkeeper", "Good"],
      [2, "Centre back", "Bad"],
      [3, "Centre midfield", "Not bad"],
      [4, "Left midfield", "Good"],
      [5, "Striker", "Excellent"],
      [6, "Right back", "Ace"],
      [7, "Centre forward", "Supremo"],
    ].map(([selection_key, position, skill]) => ({
      selection_key: Number(selection_key),
      position: String(position),
      skill: String(skill),
      condition: "Good",
      availability: "Available",
    }));

    expect(autoSelectBench(squad, [])).toEqual([6, 4, 7, 1, 5]);
  });

  it("keeps one available goalkeeper without sacrificing the outfield blend", () => {
    const squad = [
      selectable(1, "Goalkeeper", "Bad"),
      selectable(2, "Goalkeeper", "Terrible"),
      selectable(3, "Right back", "Ace"),
      selectable(4, "Centre midfield", "Ace"),
      selectable(5, "Striker", "Ace"),
      selectable(6, "Left wing", "Supremo"),
      selectable(7, "Centre back", "Superb"),
    ];

    const bench = autoSelectBench(squad, []);

    expect(bench).toEqual([3, 4, 5, 1, 6]);
    expect(
      bench.filter(
        (playerKey) =>
          squad.find((player) => player.selection_key === playerKey)
            ?.position === "Goalkeeper",
      ),
    ).toEqual([1]);
  });

  it("never selects starters, reserves or suspended players for the bench", () => {
    const squad = [
      {
        selection_key: 1,
        position: "Centre back",
        skill: "Ace",
        condition: "Good",
        availability: "Available",
      },
      {
        selection_key: 2,
        position: "Centre midfield",
        skill: "Ace",
        condition: "Good",
        availability: "Reserves",
      },
      {
        selection_key: 3,
        position: "Right midfield",
        skill: "Good",
        condition: "Good",
        availability: "Available",
      },
      {
        selection_key: 4,
        position: "Striker",
        skill: "Supremo",
        condition: "Excellent",
        availability: "Suspended",
      },
    ];

    expect(autoSelectBench(squad, [1])).toEqual([3]);
  });

  it("keeps an auto-selected eleven and bench mutually exclusive", () => {
    const squad = Array.from({ length: 20 }, (_, index) =>
      selectable(
        index,
        index === 0 || index === 11
          ? "Goalkeeper"
          : formationSlots("4-4-2-standard")[index % 11].role,
      ),
    );
    const starting = autoSelectLineup(squad, "4-4-2-standard");
    const bench = autoSelectBench(squad, starting);

    expect(bench.filter((key) => starting.includes(key))).toEqual([]);
    expect(new Set([...starting, ...bench]).size).toBe(
      starting.length + bench.length,
    );
  });

  it("replaces a stale saved eleven before a match is requested", () => {
    const squad = Array.from({ length: 20 }, (_, index) =>
      selectable(
        index,
        index === 0 || index === 11
          ? "Goalkeeper"
          : formationSlots("4-4-2-standard")[index % 11].role,
      ),
    );
    const savedStarting = autoSelectLineup(squad, "4-4-2-standard");
    savedStarting[5] = 999;

    const selection = reconcileSavedLineup(
      squad,
      "4-4-2-standard",
      savedStarting,
      [],
    );

    expect(selection.starting).toHaveLength(11);
    expect(selection.starting).not.toContain(999);
    expect(selection.starting.every((key) => key >= 0 && key < 20)).toBe(true);
  });

  it("preserves empty tactical slots in a valid saved draft", () => {
    const squad = Array.from({ length: 12 }, (_, index) =>
      selectable(index, formationSlots("4-4-2-standard")[index % 11].role),
    );
    const savedStarting = autoSelectLineup(squad, "4-4-2-standard");
    savedStarting[5] = -1;

    const selection = reconcileSavedLineup(
      squad,
      "4-4-2-standard",
      savedStarting,
      [],
    );

    expect(selection.starting[5]).toBe(-1);
  });

  it("removes stale and duplicate substitutes then restores bench cover", () => {
    const squad = Array.from({ length: 20 }, (_, index) =>
      selectable(
        index,
        index === 0 || index === 11
          ? "Goalkeeper"
          : formationSlots("4-4-2-standard")[index % 11].role,
      ),
    );
    const starting = autoSelectLineup(squad, "4-4-2-standard");
    const selection = reconcileSavedLineup(squad, "4-4-2-standard", starting, [
      999,
      starting[0],
      12,
      12,
    ]);

    expect(selection.bench).toHaveLength(5);
    expect(selection.bench).not.toContain(999);
    expect(selection.bench.filter((key) => starting.includes(key))).toEqual([]);
    expect(new Set(selection.bench).size).toBe(5);
  });

  it("orders the team picker by the requested positional sequence", () => {
    const positions = [
      "Striker",
      "Left wing",
      "Centre forward",
      "Right wing",
      "Left midfield",
      "Right midfield",
      "Attacking midfield",
      "Centre midfield",
      "Defensive midfield",
      "Centre back",
      "Left back",
      "Right back",
      "Goalkeeper",
    ];

    expect(
      orderSelectionPlayers(
        positions.map((position, index) => selectable(index, position)),
      ).map((player) => player.position),
    ).toEqual([
      "Goalkeeper",
      "Right back",
      "Left back",
      "Centre back",
      "Defensive midfield",
      "Centre midfield",
      "Attacking midfield",
      "Right midfield",
      "Left midfield",
      "Right wing",
      "Left wing",
      "Centre forward",
      "Striker",
    ]);
  });

  it("chooses fitness before skill among equally suitable players", () => {
    const fitGoodPlayer = selectable(1, "Centre back", "Good", "Excellent");
    const tiredAce = selectable(2, "Centre back", "Ace", "Good");

    expect(
      bestPlayerForRole([tiredAce, fitGoodPlayer], "Centre back")
        ?.selection_key,
    ).toBe(1);
  });

  it("uses skill to break an equal-fitness and equal-suitability tie", () => {
    const goodPlayer = selectable(1, "Centre back", "Good", "Excellent");
    const ace = selectable(2, "Centre back", "Ace", "Excellent");

    expect(
      bestPlayerForRole([goodPlayer, ace], "Centre back")?.selection_key,
    ).toBe(2);
  });

  it("removes starters and duplicates from a saved bench", () => {
    expect(benchWithoutStarters([2, 3, 3, 4, 5, 6, 7], [1, 2])).toEqual([
      3, 4, 5, 6, 7,
    ]);
  });

  it("explains auto selection using the same role, fitness and skill order", () => {
    const players = [
      { ...selectable(1, "Goalkeeper", "Good", "Excellent"), name: "First" },
      {
        ...selectable(2, "Goalkeeper", "Not bad", "Excellent"),
        name: "Second",
      },
    ];

    const reason = autoSelectionReasons(players, [1], "4-4-2-standard")[0];
    expect(reason).toContain("stronger assessed skill (Good versus Not bad)");
    expect(reason).toContain("Second was Natural, Excellent, Not bad");
  });
});

describe("legal assistant selections", () => {
  it("uses an outfield replacement instead of a spare goalkeeper when forwards are unavailable", () => {
    const players = [
      selectable(1, "Goalkeeper"),
      selectable(2, "Goalkeeper", "Superb"),
      ...Array.from({ length: 10 }, (_, index) =>
        selectable(index + 3, "Centre back"),
      ),
      selectable(20, "Striker", "Good", "Good", "Injured"),
    ];
    const starting = autoSelectLineup(players, "4-4-2");
    expect(starting.filter((key) => key >= 0)).toHaveLength(11);
    expect(starting.slice(1)).not.toContain(1);
    expect(starting.slice(1)).not.toContain(2);
    expect(starting).not.toContain(20);
  });

  it("leaves a slot empty rather than selecting an illegal spare goalkeeper", () => {
    const players = [
      selectable(1, "Goalkeeper"),
      selectable(2, "Goalkeeper"),
      ...Array.from({ length: 9 }, (_, index) =>
        selectable(index + 3, "Centre back"),
      ),
    ];
    const starting = autoSelectLineup(players, "4-4-2");
    expect(starting.filter((key) => key >= 0)).toHaveLength(10);
    expect(starting.slice(1)).not.toContain(1);
    expect(starting.slice(1)).not.toContain(2);
  });
});

describe("kickoff eligibility", () => {
  const players = Array.from({ length: 13 }, (_, index) => ({
    ...selectable(index, index === 0 ? "Goalkeeper" : "Centre midfield"),
    name: `Player ${index}`,
  }));
  const starting = players.slice(0, 11).map((player) => player.selection_key);
  it("accepts a complete available team and bench", () => {
    expect(lineupIssues(players, starting, [11, 12], "4-4-2")).toEqual([]);
  });
  it("reports unavailable starters and substitutes together", () => {
    const squad = players.map((player) =>
      [3, 11].includes(player.selection_key)
        ? { ...player, availability: "Injured" }
        : player,
    );
    expect(lineupIssues(squad, starting, [11], "4-4-2").join(" ")).toContain(
      "Player 3",
    );
    expect(lineupIssues(squad, starting, [11], "4-4-2").join(" ")).toContain(
      "Player 11",
    );
    expect(
      benchAfterStarterAssignment(squad, starting, [11, 12], 12, 3),
    ).toEqual([11]);
  });
  it("keeps an available displaced starter on the bench", () => {
    expect(
      benchAfterStarterAssignment(players, starting, [11, 12], 12, 3),
    ).toEqual([11, 3]);
  });
  it("rejects missing and duplicate players and a goalkeeper outfield", () => {
    expect(
      lineupIssues(players, [...starting.slice(0, 10), -1], [99], "4-4-2"),
    ).toHaveLength(2);
    expect(lineupIssues(players, starting, [3], "4-4-2").join(" ")).toContain(
      "only one",
    );
    expect(
      lineupIssues(players, [1, 0, ...starting.slice(2)], [], "4-4-2").join(
        " ",
      ),
    ).toContain("GK slot");
  });
});

describe("manual player placement guidance", () => {
  it("blocks unavailable players and goalkeeper outfield assignments before placement", () => {
    const keeper = {
      name: "Reserve Keeper",
      position: "Goalkeeper",
      availability: "Available",
    };
    expect(starterPlacementIssue(keeper, "Striker")).toContain(
      "Choose the GK position",
    );
    expect(starterPlacementIssue(keeper, "Goalkeeper")).toBeNull();
    expect(
      starterPlacementIssue(
        { ...keeper, availability: "Injured" },
        "Goalkeeper",
      ),
    ).toContain("injured");
    expect(
      starterPlacementIssue(
        {
          name: "Defender",
          position: "Centre back",
          availability: "Available",
        },
        "Centre midfield",
      ),
    ).toBeNull();
  });
});
