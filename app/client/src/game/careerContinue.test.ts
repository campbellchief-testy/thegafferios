import { describe, expect, it } from "vitest";
import {
  continueLabel,
  nextCareerStep,
  selectedMatchPlayback,
} from "./careerContinue";

describe("career continue routing", () => {
  it("keeps unsolicited approaches optional while employed", () => {
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("next-match");
  });
  it("prioritises decisions before the next fixture", () => {
    expect(
      nextCareerStep({
        pendingOffers: 1,
        pendingContracts: 1,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("transfer-offers");
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 1,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("contract-talks");
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        pendingRenewals: 1,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("routine-decisions");
    expect(continueLabel("routine-decisions")).toBe("Review club decisions");
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        pendingTrialistReviews: 1,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("routine-decisions");
    expect(continueLabel("routine-decisions")).toBe("Review club decisions");
  });

  it("falls through to match preparation and career progression", () => {
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("next-match");
    expect(
      continueLabel(
        nextCareerStep({
          pendingOffers: 0,
          pendingContracts: 0,
          hasJobOffer: false,
          hasJobApproach: false,
          hasFixture: false,
        }),
      ),
    ).toBe("Continue career");
  });

  it("prioritises interviews and approaches over club decisions", () => {
    expect(
      nextCareerStep({
        pendingOffers: 1,
        pendingContracts: 1,
        hasJobOffer: true,
        hasJobApproach: false,
        hasFixture: true,
      }),
    ).toBe("job-offer");
    expect(
      nextCareerStep({
        pendingOffers: 1,
        pendingContracts: 1,
        hasJobOffer: false,
        hasJobApproach: true,
        hasFixture: true,
      }),
    ).toBe("job-approach");
  });

  it("advances the football world instead of selecting a team while unemployed", () => {
    const step = nextCareerStep({
      pendingOffers: 0,
      pendingContracts: 0,
      hasJobOffer: false,
      hasJobApproach: false,
      hasFixture: true,
      canAdvanceUnemployedWeek: true,
    });

    expect(step).toBe("unemployed-week");
    expect(continueLabel(step)).toBe("Advance one week");
  });

  it("advances close-season weeks before preparing a fixture", () => {
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: false,
        canAdvancePreseason: true,
      }),
    ).toBe("preseason-week");
    expect(continueLabel("preseason-week", 0)).toBe(
      "Summer preseason training week 1",
    );
    expect(continueLabel("preseason-week", 4)).toBe(
      "Summer preseason training week 5",
    );
  });

  it("does not invent an unemployed or preseason route without a capability", () => {
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        hasJobOffer: false,
        hasJobApproach: false,
        hasFixture: false,
      }),
    ).toBe("career");
  });

  it("keeps watch playback but makes neutral simulation instant", () => {
    expect(selectedMatchPlayback("full", false)).toBe("full");
    expect(selectedMatchPlayback("critical-only", false)).toBe(
      "critical-only",
    );
    expect(selectedMatchPlayback("instant", false)).toBe("full");
    expect(selectedMatchPlayback("full", true)).toBe("instant");
  });
});
