import { describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa073-account", expectedViewEpoch: "qa073-document" };
const rejected = { kind: "rejectedBeforeAcceptance", error: { code: "domainRejected", disposition: "rejectedBeforeAcceptance" } };

describe("typed employment recovery actions073", () => {
  it("dispatches six closed employment messages using immutable IDs", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const calls = [
      () => api.advanceLocalUnemployedWeek!(origin,id,7),
      () => api.acknowledgeLocalAppointment!(origin,id,7,"appointment-1"),
      () => api.setLocalJobInterest!(origin,id,7,false),
      () => api.applyLocalJob!(origin,id,7,"AFC Wimbledon"),
      () => api.respondLocalJobOffer!(origin,id,7,"job-1",true),
      () => api.respondLocalApproach!(origin,id,7,"approach-1",false),
    ];
    for (const invoke of calls) await expect(invoke()).rejects.toMatchObject({code:"domainRejected"});
    expect(request.mock.calls.map(([message])=>message)).toEqual([
      {action:"advanceLocalUnemployedWeek",...origin,careerID:id,expectedAccountRevision:7},
      {action:"acknowledgeLocalAppointment",...origin,careerID:id,expectedAccountRevision:7,appointmentID:"appointment-1"},
      {action:"setLocalJobInterest",...origin,careerID:id,expectedAccountRevision:7,consideringMoves:false},
      {action:"applyLocalJob",...origin,careerID:id,expectedAccountRevision:7,clubName:"AFC Wimbledon"},
      {action:"respondLocalJobOffer",...origin,careerID:id,expectedAccountRevision:7,offerID:"job-1",accept:true},
      {action:"respondLocalApproach",...origin,careerID:id,expectedAccountRevision:7,approachID:"approach-1",accept:false},
    ]);
  });

  it("rejects open identifiers, non-booleans and empty clubs before dispatch", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const invalid = [
      () => api.acknowledgeLocalAppointment!(origin,id,7,"appointment 1"),
      () => api.respondLocalJobOffer!(origin,id,7,"job/1",true),
      () => api.respondLocalApproach!(origin,id,7,"",false),
      () => api.setLocalJobInterest!(origin,id,7,1 as unknown as boolean),
      () => api.applyLocalJob!(origin,id,7,"   "),
    ];
    for (const invoke of invalid) await expect(Promise.resolve().then(invoke)).rejects.toMatchObject({code:"invalidRequest"});
    expect(request).not.toHaveBeenCalled();
  });

  it("keeps every existing job surface behind its matching capability and busy gate", () => {
    const source=readFileSync(new URL("../game/PlayerGame.tsx",import.meta.url),"utf8");
    expect(source).toContain("employmentBusy || Boolean(localCapabilities && !localCapabilities.respondApproach)");
    expect(source).toContain("employmentBusy || Boolean(activeOffer) || Boolean(localCapabilities && !localCapabilities.applyJob)");
    expect(source).toContain("processing || Boolean(localCapabilities && !localCapabilities.respondApproach)");
    expect(source).toContain("processingLivingCommand || !snapshot?.capabilities.respondJobOffer");
    expect(source).toContain("jobsDisabled={localBusy || localRefreshRequired.current || Boolean(uncertainWrite) || recoveringCareer");
  });
});
