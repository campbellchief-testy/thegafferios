import { describe, expect, it, vi } from "vitest";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa071-account", expectedViewEpoch: "qa071-document" };
const rejected = { kind: "rejectedBeforeAcceptance", error: { code: "domainRejected", disposition: "rejectedBeforeAcceptance" } };

describe("typed finance allocation071", () => {
  it("dispatches the two closed finance messages", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    await expect(api.reallocateLocalWageBudget!(origin,id,7)).rejects.toMatchObject({code:"domainRejected"});
    await expect(api.allocateLocalBudget!(origin,id,7,"wage-to-transfer",250_000)).rejects.toMatchObject({code:"domainRejected"});
    expect(request.mock.calls.map(([message])=>message)).toEqual([
      {action:"reallocateLocalWageBudget",...origin,careerID:id,expectedAccountRevision:7},
      {action:"allocateLocalBudget",...origin,careerID:id,expectedAccountRevision:7,allocationDirection:"wage-to-transfer",weeklyWageMinorUnits:250_000},
    ]);
  });

  it("rejects open directions and amount bounds before dispatch", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const invalid = [
      () => api.allocateLocalBudget!(origin,id,7,"cash-to-wage" as "transfer-to-wage",1),
      () => api.allocateLocalBudget!(origin,id,7,"transfer-to-wage",0),
      () => api.allocateLocalBudget!(origin,id,7,"wage-to-transfer",1_000_000_000_001),
    ];
    for (const invoke of invalid) await expect(Promise.resolve().then(invoke)).rejects.toMatchObject({code:"invalidRequest"});
    expect(request).not.toHaveBeenCalled();
  });
});
