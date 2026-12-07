import { describe, expect, it } from "vitest";
import {
  isMatchReportForClub,
  isPlayableMatchReport,
  matchRecoveryState,
} from "./matchReportRecovery";

const report = {
  home_club: "My Club",
  away_club: "Visitors",
  home_goals: 1,
  away_goals: 0,
  competition: "League",
  competition_round: 5,
  lineups: {
    home: [{ name: "Home Player", position: "Striker" }],
    away: [{ name: "Away Player", position: "Goalkeeper" }],
  },
  timeline: [
    {
      action_id: "action-1",
      minute: 1,
      side: "home",
      player_name: "Home Player",
      zone: "middle third",
      outcome: "pass",
      importance: "routine",
      commentary: "The match begins.",
    },
  ],
  ratings: [],
  man_of_the_match: { player_name: "Home Player", rating_tenths: 75 },
};

describe("match report recovery", () => {
  it("accepts a complete playable report", () => {
    expect(isPlayableMatchReport(report)).toBe(true);
    expect(isMatchReportForClub(report, "My Club")).toBe(true);
    expect(isMatchReportForClub(report, "Former Club")).toBe(false);
  });

  it("rejects a snapshot from before lineups were stored", () => {
    expect(isPlayableMatchReport({ ...report, lineups: undefined })).toBe(
      false,
    );
  });

  it("rejects a malformed timeline action before rendering it", () => {
    expect(
      isPlayableMatchReport({
        ...report,
        timeline: [{ ...report.timeline[0], outcome: undefined }],
      }),
    ).toBe(false);
  });

  it("restores a settled report without reopening the live match", () => {
    expect(
      matchRecoveryState({
        ...report,
        recovery_stage: "assistant",
        recovery_match_in_progress: true,
        recovery_accounts_processed: false,
      }),
    ).toEqual({
      stage: "assistant",
      matchInProgress: false,
      accountsProcessed: false,
    });
  });

  it("opens the assistant report for an old weekly summary without repeating the accounts", () => {
    expect(
      matchRecoveryState({
        ...report,
        recovery_stage: "weekly-summary",
        recovery_match_in_progress: false,
      }),
    ).toEqual({
      stage: "assistant",
      matchInProgress: false,
      accountsProcessed: true,
    });
  });

  it("opens the newspaper for stored Full Time or an instant result with no stage", () => {
    const expected = {
      stage: "newspaper",
      matchInProgress: false,
      accountsProcessed: false,
    };
    expect(
      matchRecoveryState({ ...report, recovery_stage: "statistics" }),
    ).toEqual(expected);
    expect(matchRecoveryState({ ...report, playback_mode: "instant" })).toEqual(
      expected,
    );
  });

  it("treats an older stored report as an active match", () => {
    expect(matchRecoveryState(report)).toEqual({
      stage: "none",
      matchInProgress: true,
      accountsProcessed: false,
    });
  });
});
