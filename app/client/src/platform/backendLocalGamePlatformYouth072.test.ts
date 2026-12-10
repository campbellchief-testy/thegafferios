import { describe, expect, it, vi } from "vitest";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa072-account", expectedViewEpoch: "qa072-document" };
const rejected = { kind: "rejectedBeforeAcceptance", error: { code: "domainRejected", disposition: "rejectedBeforeAcceptance" } };

describe("typed youth and development actions072", () => {
  it("dispatches the two closed living messages", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    await expect(api.addLocalTrialist!(origin,id,7,"Centre midfield",2)).rejects.toMatchObject({code:"domainRejected"});
    await expect(api.setLocalDevelopmentPlan!(origin,id,7,2,"Centre midfield",900)).rejects.toMatchObject({code:"domainRejected"});
    expect(request.mock.calls.map(([message])=>message)).toEqual([
      {action:"addLocalTrialist",...origin,careerID:id,expectedAccountRevision:7,position:"Centre midfield",trialMatches:2},
      {action:"setLocalDevelopmentPlan",...origin,careerID:id,expectedAccountRevision:7,selectionKey:2,position:"Centre midfield",minutesGoal:900},
    ]);
  });

  it("rejects open positions and closed bounds before dispatch", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const invalid = [
      () => api.addLocalTrialist!(origin,id,7,"Sweeper",2),
      () => api.addLocalTrialist!(origin,id,7,"Goalkeeper",0),
      () => api.addLocalTrialist!(origin,id,7,"Striker",5),
      () => api.setLocalDevelopmentPlan!(origin,id,7,-1,"Striker",900),
      () => api.setLocalDevelopmentPlan!(origin,id,7,2,"Striker",89),
      () => api.setLocalDevelopmentPlan!(origin,id,7,2,"Striker",6001),
    ];
    for (const invoke of invalid) await expect(Promise.resolve().then(invoke)).rejects.toMatchObject({code:"invalidRequest"});
    expect(request).not.toHaveBeenCalled();
  });
});
