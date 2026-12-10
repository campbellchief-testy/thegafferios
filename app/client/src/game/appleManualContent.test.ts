import { describe, expect, it } from "vitest";
import { appleManualSections } from "./appleManualContent";
import { manualSections } from "./manualContent";

describe("Apple manual adaptation", () => {
  it("retains every imported section and topic identity", () => {
    expect(
      appleManualSections.map(({ id, title, topics }) => ({
        id,
        title,
        topics: topics.map((topic) => topic.title),
      })),
    ).toEqual(
      manualSections.map(({ id, title, topics }) => ({
        id,
        title,
        topics: topics.map((topic) => topic.title),
      })),
    );
  });

  it("describes the shipped offline Apple behavior", () => {
    const manual = JSON.stringify(appleManualSections);

    expect(manual).toContain("500 durable load credits");
    expect(manual).toContain("offline Swift engine");
    expect(manual).toContain("Apple identity");
    expect(manual).toContain("500 to 499");
    expect(manual).toContain("never tops it up");
    expect(manual).toContain("credential revocation closes access");
    expect(manual).toContain("does not silently delete careers");
    expect(manual).toContain("Full account deletion is unavailable");
    expect(manual).toContain("background or an interruption pauses its presentation");
    expect(manual).toContain("portrait or landscape orientation");
    expect(manual).toContain("Touch controls and keyboard navigation");
    expect(manual).toContain("never rerun generated replay actions");
    expect(manual).toContain("no bulk season-skip action");
  });

  it("removes stale hosted-service instructions", () => {
    const manual = JSON.stringify(appleManualSections).toLowerCase();

    for (const stale of [
      "server",
      "email address",
      "password",
      "administrator",
      "stripe",
      "gbp",
      "checkout",
      "approved login",
    ]) {
      expect(manual).not.toContain(stale);
    }
  });
});
