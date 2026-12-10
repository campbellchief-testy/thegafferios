import { describe, expect, it, vi } from "vitest";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa070-account", expectedViewEpoch: "qa070-document" };
const rejected = { kind: "rejectedBeforeAcceptance", error: { code: "domainRejected", disposition: "rejectedBeforeAcceptance" } };

describe("typed acquisition negotiations070A", () => {
  it("dispatches eight closed action-specific messages", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const terms = [1_000_000, 3, 0, 50_000, "First team"] as const;
    const actions: [() => Promise<unknown>, string, Record<string, unknown>][] = [
      [() => api.submitLocalTransferBid!(origin,id,7,2,100_000_000),"submitLocalTransferBid",{selectionKey:2,amountMinorUnits:100_000_000}],
      [() => api.offerLocalTransferContract!(origin,id,7,2,...terms),"offerLocalTransferContract",{selectionKey:2,weeklyWageMinorUnits:terms[0],years:terms[1],signingFeeMinorUnits:terms[2],agentFeeMinorUnits:terms[3],promisedRole:terms[4]}],
      [() => api.reopenLocalTransferContract!(origin,id,7,2),"reopenLocalTransferContract",{selectionKey:2}],
      [() => api.cancelLocalTransferContract!(origin,id,7,2),"cancelLocalTransferContract",{selectionKey:2}],
      [() => api.negotiateLocalFreeAgent!(origin,id,7,"fa-1"),"negotiateLocalFreeAgent",{freeAgentKey:"fa-1"}],
      [() => api.offerLocalFreeAgentContract!(origin,id,7,"fa-1",...terms),"offerLocalFreeAgentContract",{freeAgentKey:"fa-1",weeklyWageMinorUnits:terms[0],years:terms[1],signingFeeMinorUnits:terms[2],agentFeeMinorUnits:terms[3],promisedRole:terms[4]}],
      [() => api.reopenLocalFreeAgentContract!(origin,id,7,"fa-1"),"reopenLocalFreeAgentContract",{freeAgentKey:"fa-1"}],
      [() => api.cancelLocalFreeAgentContract!(origin,id,7,"fa-1"),"cancelLocalFreeAgentContract",{freeAgentKey:"fa-1"}],
    ];
    for (const [invoke,action,fields] of actions) {
      await expect(invoke()).rejects.toMatchObject({code:"domainRejected"});
      expect(request.mock.calls.at(-1)?.[0]).toMatchObject({action,careerID:id,expectedAccountRevision:7,...fields});
    }
    expect(request).toHaveBeenCalledTimes(8);
  });

  it("rejects out-of-range and open-vocabulary input before dispatch", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const invalid = [
      () => api.submitLocalTransferBid!(origin,id,7,2,0),
      () => api.submitLocalTransferBid!(origin,id,7,1_000_000_000_001,1),
      () => api.offerLocalTransferContract!(origin,id,7,2,1,6,0,0,"First team"),
      () => api.offerLocalTransferContract!(origin,id,7,2,1,3,0,0,"Captain"),
      () => api.negotiateLocalFreeAgent!(origin,id,7,""),
      () => api.offerLocalFreeAgentContract!(origin,id,7,"fa-1",1_000_000_000_001,3,0,0,"Prospect"),
    ];
    for (const invoke of invalid) await expect(Promise.resolve().then(invoke)).rejects.toMatchObject({code:"invalidRequest"});
    expect(request).not.toHaveBeenCalled();
  });
});
