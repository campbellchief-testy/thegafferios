import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id="20000000-0000-4000-8000-000000000001" as CareerID;
const origin={expectedNativeAccountEpoch:"qa074-account",expectedViewEpoch:"qa074-document"};
const rejected={kind:"rejectedBeforeAcceptance",error:{code:"domainRejected",disposition:"rejectedBeforeAcceptance"}};

describe("typed stadium request074",()=>{
  it("dispatches only the closed positive integer target",async()=>{
    const request=vi.fn(async(_message:Record<string,unknown>)=>rejected);
    const api=createBackendLocalGamePlatform({version:2,request});
    await expect(api.requestLocalStadium!(origin,id,7,12345)).rejects.toMatchObject({code:"domainRejected"});
    expect(request).toHaveBeenCalledWith({action:"requestLocalStadium",...origin,careerID:id,expectedAccountRevision:7,capacity:12345});
  });

  it("rejects zero, fractional and unsafe targets before dispatch",async()=>{
    const request=vi.fn(async(_message:Record<string,unknown>)=>rejected);
    const api=createBackendLocalGamePlatform({version:2,request});
    for(const capacity of [0,12345.5,Number.MAX_SAFE_INTEGER+1])
      await expect(Promise.resolve().then(()=>api.requestLocalStadium!(origin,id,7,capacity))).rejects.toMatchObject({code:"invalidRequest"});
    expect(request).not.toHaveBeenCalled();
  });

  it("keeps the existing form behind exact quote, cash, capability and busy gates",()=>{
    const source=readFileSync(new URL("../game/PlayerGame.tsx",import.meta.url),"utf8");
    expect(source).toContain("expansionCostPerSeat!==85000");
    expect(source).toContain("expansionQuote>cashMinorUnits");
    expect(source).toContain("localCapabilities && !localCapabilities.requestStadium");
    expect(source).toContain("living.stadium.project !== null || invalidStadiumTarget || unaffordableStadiumTarget");
    expect(source).toContain("Math.floor(living.stadium.capacity*0.9)");
    expect(source).toContain("[living.manager.club_name, living.stadium.capacity]");
  });
});
