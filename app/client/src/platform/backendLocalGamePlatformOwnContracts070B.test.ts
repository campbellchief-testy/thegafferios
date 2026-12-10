import { describe, expect, it, vi } from "vitest";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa070b-account", expectedViewEpoch: "qa070b-document" };
const rejected = { kind: "rejectedBeforeAcceptance", error: { code: "domainRejected", disposition: "rejectedBeforeAcceptance" } };

describe("typed ordinary own-player contracts070B", () => {
  it("dispatches distinct ordinary renewal and release messages", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    await expect(api.renewLocalPlayer!(origin,id,7,2,1_000_000,3,0)).rejects.toMatchObject({code:"domainRejected"});
    await expect(api.releaseLocalPlayer!(origin,id,7,2)).rejects.toMatchObject({code:"domainRejected"});
    expect(request.mock.calls.map(([message])=>message)).toEqual([
      {action:"renewLocalPlayer",...origin,careerID:id,expectedAccountRevision:7,selectionKey:2,weeklyWageMinorUnits:1_000_000,years:3,signingFeeMinorUnits:0},
      {action:"releaseLocalPlayer",...origin,careerID:id,expectedAccountRevision:7,selectionKey:2},
    ]);
  });

  it("rejects closed-bound violations before dispatch", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const invalid = [
      () => api.renewLocalPlayer!(origin,id,7,-1,1,1,0),
      () => api.renewLocalPlayer!(origin,id,7,2,0,1,0),
      () => api.renewLocalPlayer!(origin,id,7,2,1,6,0),
      () => api.renewLocalPlayer!(origin,id,7,2,1,1,1_000_000_000_001),
      () => api.releaseLocalPlayer!(origin,id,7,1_000_000_000_001),
    ];
    for (const invoke of invalid) await expect(Promise.resolve().then(invoke)).rejects.toMatchObject({code:"invalidRequest"});
    expect(request).not.toHaveBeenCalled();
  });
});
