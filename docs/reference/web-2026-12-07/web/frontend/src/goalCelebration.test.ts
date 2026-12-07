import { describe, expect, it } from "vitest";
import {
  goalCelebrationPresentation,
  selectGoalCelebrationPlayers,
} from "./goalCelebration";

const lineup = [
  { name: "Alex Keeper", position: "Goalkeeper", assigned_role: "GK" },
  { name: "Rui Mendes", position: "Right back", assigned_role: "RB" },
  {
    name: "Carlos Sanchis",
    engine_name: "Carlos Sanchis 2",
    position: "Striker",
    assigned_role: "ST",
  },
  { name: "Dennis Volmer", position: "Striker", assigned_role: "CF" },
  { name: "Alan Smith", position: "Midfielder", assigned_role: "CM" },
  { name: "Gordon Weir", position: "Winger", assigned_role: "LW" },
  { name: "Stuart Ferguson", position: "Defender", assigned_role: "CB" },
];

describe("goal celebration", () => {
  it("puts the scorer first and gathers outfield teammates", () => {
    expect(
      selectGoalCelebrationPlayers(lineup, "Carlos Sanchis 2").map(
        (player) => player.name,
      ),
    ).toEqual([
      "Carlos Sanchis",
      "Rui Mendes",
      "Dennis Volmer",
      "Alan Smith",
      "Gordon Weir",
    ]);
  });

  it("never includes the goalkeeper and respects the player limit", () => {
    const players = selectGoalCelebrationPlayers(lineup, "Unknown scorer", 3);

    expect(players).toHaveLength(3);
    expect(players.map((player) => player.name)).not.toContain("Alex Keeper");
  });

  it("selects stable varied celebration scenes and approach directions", () => {
    const presentations = Array.from({ length: 100 }, (_, index) =>
      goalCelebrationPresentation(`goal-action-${index}`),
    );

    expect(goalCelebrationPresentation("goal-action-17")).toEqual(
      goalCelebrationPresentation("goal-action-17"),
    );
    expect(new Set(presentations.map(({ style }) => style))).toEqual(
      new Set(["knee-slide", "jump-turn", "arms-up-run", "pile-on"]),
    );
    expect(new Set(presentations.map(({ direction }) => direction))).toEqual(
      new Set(["from-left", "from-right"]),
    );
  });
});
