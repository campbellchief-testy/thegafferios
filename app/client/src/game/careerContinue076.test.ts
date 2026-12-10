import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

describe("capability-driven career continue integration", () => {
  const source = readFileSync(
    new URL("./PlayerGame.tsx", import.meta.url),
    "utf8",
  );
  const preseason = source.slice(
    source.indexOf("async function advancePreseasonWeek"),
    source.indexOf("function continueCareer"),
  );

  it("uses the shared ordering and routes contract talks to negotiations", () => {
    expect(source).toMatch(/const continueStep:\s*ContinueStep\s*=\s*nextCareerStep\(\{/);
    expect(source).toMatch(/if \(continueStep === "contract-talks"\)/);
    expect(source).toContain('setMarketSection("negotiations")');
  });

  it("gates preseason advancement and reports its exact week", () => {
    for (const gate of [
      "source.pendingAction",
      "localBusyRef.current",
      "localRefreshRequired.current",
      "processingLivingCommand",
      "processingEconomyCommand",
    ])
      expect(preseason).toContain(gate);
    expect(preseason).toContain("Advancing summer preseason training week ${week}…");
    expect(preseason).toContain("Summer preseason training week ${week} complete.");
  });

  it("offers distinct watch and forced-instant neutral final actions", () => {
    expect(source).toContain(
      "selectedMatchPlayback(playbackMode, simulateNeutral)",
    );
    expect(source).toContain('"CONTINUE → WATCH GAME"');
    expect(source).toContain('"CONTINUE → SIMULATE GAME"');
  });
});
