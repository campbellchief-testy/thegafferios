import { describe, expect, it } from "vitest";
import { manualSections } from "./manualContent";

describe("user manual content", () => {
  it("covers the main playable systems", () => {
    expect(manualSections.map((section) => section.title)).toEqual(
      expect.arrayContaining([
        "Starting and Saving",
        "Selecting the Team",
        "Matchday",
        "Competitions",
        "Transfers and Contracts",
        "Finance and the Board",
      ]),
    );
  });

  it("does not reveal hidden discovery mechanics", () => {
    const manual = JSON.stringify(manualSections).toLowerCase();

    expect(manual).not.toContain("easter egg");
    expect(manual).not.toContain("double the agent fee");
    expect(manual).not.toContain("treble the agent fee");
    expect(manual).not.toContain("all players are over-confident");
  });

  it("explains the free-agent anti-shortcut rule", () => {
    const manual = JSON.stringify(manualSections);

    expect(manual).toContain("free agent under 28");
    expect(manual).toContain("best player in your current squad");
    expect(manual).toContain("club-reputation concerns");
  });

  it("explains tactical feedback and player ageing", () => {
    const manual = JSON.stringify(manualSections);

    expect(manual).toContain("assistant's opinion");
    expect(manual).toContain("mid-twenties");
    expect(manual).toContain("goalkeepers tend to peak later");
    expect(manual).toContain("gradually decline");
  });
});
