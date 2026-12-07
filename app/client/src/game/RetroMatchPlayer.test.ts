import { describe, expect, it } from "vitest";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import RetroMatchPlayer from "./RetroMatchPlayer";
import {
  inferRetroAnimation,
  inferRetroMovement,
  retroFacingFromDegrees,
} from "./retroMatchAnimation";

describe("retro match player", () => {
  it("infers running direction from successive pitch positions", () => {
    expect(
      inferRetroMovement({ x: 40, y: 50 }, { x: 43, y: 51 }, "left"),
    ).toEqual({ moving: true, facing: "right" });
    expect(
      inferRetroMovement({ x: 40, y: 50 }, { x: 40, y: 47 }, "right"),
    ).toEqual({ moving: true, facing: "up" });
  });

  it("keeps the previous facing direction while a player is still", () => {
    expect(
      inferRetroMovement({ x: 40, y: 50 }, { x: 40, y: 50 }, "left"),
    ).toEqual({ moving: false, facing: "left" });
  });

  it("turns engine headings into sprite directions without keeping state", () => {
    expect(retroFacingFromDegrees(0)).toBe("right");
    expect(retroFacingFromDegrees(90)).toBe("down");
    expect(retroFacingFromDegrees(180)).toBe("left");
    expect(retroFacingFromDegrees(270)).toBe("up");
    expect(retroFacingFromDegrees(Number.NaN)).toBe("right");
  });

  it("turns the active player's action into an animation", () => {
    expect(
      inferRetroAnimation({
        moving: false,
        active: true,
        receiving: false,
        goalkeeper: false,
        side: "home",
        actionSide: "home",
        playKind: "shot",
        outcome: "wide",
        outcomeRevealed: false,
        progress: 0.65,
      }),
    ).toBe("kick");
  });

  it("gives saves and goals their own reactions", () => {
    expect(
      inferRetroAnimation({
        moving: false,
        active: false,
        receiving: false,
        goalkeeper: true,
        side: "away",
        actionSide: "home",
        playKind: "shot",
        outcome: "save",
        outcomeRevealed: false,
        progress: 0.7,
      }),
    ).toBe("keeper-dive");
    expect(
      inferRetroAnimation({
        moving: false,
        active: false,
        receiving: false,
        goalkeeper: true,
        side: "away",
        actionSide: "home",
        playKind: "shot",
        outcome: "save",
        outcomeRevealed: true,
        progress: 1,
      }),
    ).toBe("keeper-catch");
    expect(
      inferRetroAnimation({
        moving: false,
        active: false,
        receiving: false,
        goalkeeper: false,
        side: "home",
        actionSide: "home",
        playKind: "shot",
        outcome: "goal",
        outcomeRevealed: true,
        progress: 1,
      }),
    ).toBe("celebrate");
  });

  it("shows whether the goalkeeper was beaten or won a penalty duel", () => {
    const goalkeeper = {
      moving: false,
      active: false,
      receiving: false,
      goalkeeper: true,
      side: "away" as const,
      actionSide: "home" as const,
      playKind: "shot" as const,
      outcomeRevealed: true,
      progress: 1,
    };

    expect(
      inferRetroAnimation({ ...goalkeeper, outcome: "penalty-kick-scored" }),
    ).toBe("keeper-beaten");
    expect(
      inferRetroAnimation({ ...goalkeeper, outcome: "penalty-kick-missed" }),
    ).toBe("keeper-celebrate");
    expect(
      inferRetroAnimation({
        ...goalkeeper,
        outcome: "penalty-kick-missed",
        penaltyMissType: "saved",
      }),
    ).toBe("keeper-catch");
  });
});

describe("club strip rendering", () => {
  it("keeps the club shirt pattern on outfield players and a solid goalkeeper shirt", () => {
    const props = {
      playerName: "Kit Test",
      surname: "Test",
      role: "GK",
      side: "home" as const,
      actionSide: "away" as const,
      x: 10,
      y: 50,
      fallbackFacing: "right" as const,
      moving: false,
      active: false,
      receiving: false,
      kitPattern: "sleeves",
      kitStyle: { "--kit-primary": "#16834A" } as React.CSSProperties,
      playKind: "shot" as const,
      outcome: "save",
      outcomeRevealed: true,
      progress: 1,
      reducedMotion: true,
    };

    const outfield = renderToStaticMarkup(
      createElement(RetroMatchPlayer, { ...props, goalkeeper: false }),
    );
    const goalkeeper = renderToStaticMarkup(
      createElement(RetroMatchPlayer, { ...props, goalkeeper: true }),
    );

    expect(outfield).toContain("kit-sleeves");
    expect(goalkeeper).toContain("kit-solid");
    expect(goalkeeper).not.toContain("kit-sleeves");
  });
});
