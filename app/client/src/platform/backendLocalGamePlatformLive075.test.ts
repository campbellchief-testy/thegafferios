import { describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";
import { defaultTeamTactics } from "../game/teamTactics";

const origin = { expectedNativeAccountEpoch: "qa075-account", expectedViewEpoch: "qa075-document" };
const careerID = "20000000-0000-4000-8000-000000000001" as CareerID;
const lineup = Array.from({ length: 11 }, (_, index) => index);
const rejected = { kind: "rejectedBeforeAcceptance", error: { code: "unsupportedProgression", disposition: "rejectedBeforeAcceptance" } };

describe("typed live match management adapter", () => {
  it("dispatches only the two closed schema2 live actions", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected), api = createBackendLocalGamePlatform({ version: 2, request });
    await expect(api.setLocalLiveFormation!(origin, careerID, 7, -4, 22, "4-4-2-standard", lineup, defaultTeamTactics)).rejects.toMatchObject({ code: "unsupportedProgression" });
    await expect(api.makeLocalLiveSubstitution!(origin, careerID, 7, -4, 61, "4-4-2-standard", lineup, defaultTeamTactics, 4, 14)).rejects.toMatchObject({ code: "unsupportedProgression" });
    expect(request.mock.calls.map(([message]) => message)).toEqual([
      expect.objectContaining({ action: "setLocalLiveFormation", careerID, expectedAccountRevision: 7, fixtureIndex: -4, minute: 22, formation: "4-4-2-standard", lineup, tactics: defaultTeamTactics }),
      expect.objectContaining({ action: "makeLocalLiveSubstitution", careerID, expectedAccountRevision: 7, fixtureIndex: -4, minute: 61, formation: "4-4-2-standard", lineup, tactics: defaultTeamTactics, outgoingPlayerKey: 4, incomingPlayerKey: 14 }),
    ]);
  });

  it.each([
    ["old fixture", -5, 22, lineup, defaultTeamTactics, 4, 14],
    ["late minute", -4, 121, lineup, defaultTeamTactics, 4, 14],
    ["short lineup", -4, 22, lineup.slice(1), defaultTeamTactics, 4, 14],
    ["duplicate lineup", -4, 22, [...lineup.slice(0, 10), 9], defaultTeamTactics, 4, 14],
    ["same substitution", -4, 22, lineup, defaultTeamTactics, 4, 4],
  ])("rejects %s before dispatch", async (_label, fixtureIndex, minute, players, tactics, outgoing, incoming) => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected), api = createBackendLocalGamePlatform({ version: 2, request });
    expect(() => api.makeLocalLiveSubstitution!(origin, careerID, 7, fixtureIndex as number, minute as number, "4-4-2-standard", players as number[], tactics, outgoing as number, incoming as number)).toThrow();
    expect(request).not.toHaveBeenCalled();
  });

  it("installs confirmed live state without replay restart or optimistic count", () => {
    const game = readFileSync(new URL("../game/PlayerGame.tsx", import.meta.url), "utf8");
    const viewer = readFileSync(new URL("../game/MatchViewer.tsx", import.meta.url), "utf8");
    expect(game).toContain("},applyLocalLiveSnapshot);");
    expect(viewer).toContain("setNativeSubstitutionsUsed(confirmed.substitutions_used)");
    expect(viewer).toContain("substitutes.filter(player=>!active.has(player.selection_key))");
    expect(viewer).not.toMatch(/setNativeSubstitutionsUsed\([^)]*\+\s*1/);
  });
});
