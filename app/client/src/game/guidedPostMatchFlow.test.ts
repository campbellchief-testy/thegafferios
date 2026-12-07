import { describe, expect, it } from "vitest";
import {
  locksCareerNavigationDuringPostMatch,
  postMatchAutoContinueSeconds,
  postMatchCountdownRemaining,
  type MatchDayStage,
} from "./guidedPostMatchFlow";

describe("guided post-match flow", () => {
  it.each<MatchDayStage>([
    "newspaper",
    "league-table",
    "european-results",
    "finance",
    "transfers",
    "trialists",
    "assistant",
    "season-review",
  ])("locks career navigation during the %s stage", (stage) => {
    expect(locksCareerNavigationDuringPostMatch(stage, true, false)).toBe(true);
  });

  it.each<MatchDayStage>(["none", "appointment", "preview", "lineups"])(
    "does not lock ordinary navigation during the %s stage",
    (stage) => {
      expect(locksCareerNavigationDuringPostMatch(stage, true, false)).toBe(
        false,
      );
    },
  );

  it("keeps a completed season launch locked until the office transition", () => {
    expect(
      locksCareerNavigationDuringPostMatch("season-launch", true, true),
    ).toBe(true);
  });

  it("does not treat a pre-match season launch as post-match", () => {
    expect(
      locksCareerNavigationDuringPostMatch("season-launch", true, false),
    ).toBe(false);
  });

  it("starts a fifteen-second timer on enabled post-match continue steps", () => {
    expect(postMatchAutoContinueSeconds("newspaper", true, false)).toBe(15);
  });

  it("waits for the full fifteen seconds before automatically continuing", () => {
    expect(postMatchCountdownRemaining(0)).toBe(15);
    expect(postMatchCountdownRemaining(14_999)).toBe(1);
    expect(postMatchCountdownRemaining(15_000)).toBeNull();
  });

  it("does not auto-continue from the assistant report", () => {
    expect(postMatchAutoContinueSeconds("assistant", true, false)).toBeNull();
  });

  it("does not auto-continue in the manager office or past a blocked decision", () => {
    expect(postMatchAutoContinueSeconds("none", true, false)).toBeNull();
    expect(
      postMatchAutoContinueSeconds("trialists", true, false, true),
    ).toBeNull();
  });
});
