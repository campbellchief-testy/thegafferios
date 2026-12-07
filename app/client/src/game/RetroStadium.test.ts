import { describe, expect, it } from "vitest";
import { resolveStadiumPresentation } from "./retroStadiumPresentation";

describe("retro stadium", () => {
  it("uses the stadium profile supplied by the match report", () => {
    expect(
      resolveStadiumPresentation(
        { size: "large", capacity: 60800, variant: 3, night: true },
        "Northport",
      ),
    ).toEqual({ size: "large", capacity: 60800, variant: 3, night: true });
  });

  it("gives older reports a stable medium stadium", () => {
    const first = resolveStadiumPresentation(undefined, "Northport");
    const second = resolveStadiumPresentation(undefined, "Northport");

    expect(first.size).toBe("medium");
    expect(first.variant).toBeGreaterThanOrEqual(1);
    expect(first.variant).toBeLessThanOrEqual(3);
    expect(second).toEqual(first);
  });
});
