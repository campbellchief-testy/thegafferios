import { describe, expect, it } from "vitest";
import { continueLabel, nextCareerStep } from "./careerContinue";

describe("career continue routing", () => {
  it("keeps unsolicited approaches optional while employed", () => {
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        hasJobOffer: false,
        pendingApproaches: 3,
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
        pendingApproaches: 0,
        hasFixture: true,
      }),
    ).toBe("transfer-offers");
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 1,
        hasJobOffer: false,
        pendingApproaches: 0,
        hasFixture: true,
      }),
    ).toBe("contract-talks");
    expect(
      nextCareerStep({
        pendingOffers: 0,
        pendingContracts: 0,
        pendingRenewals: 1,
        hasJobOffer: false,
        pendingApproaches: 0,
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
        pendingApproaches: 0,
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
        pendingApproaches: 0,
        hasFixture: true,
      }),
    ).toBe("next-match");
    expect(
      continueLabel(
        nextCareerStep({
          pendingOffers: 0,
          pendingContracts: 0,
          hasJobOffer: false,
          pendingApproaches: 0,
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
        pendingApproaches: 1,
        hasFixture: true,
      }),
    ).toBe("job-offer");
    expect(
      nextCareerStep({
        pendingOffers: 1,
        pendingContracts: 1,
        hasJobOffer: false,
        pendingApproaches: 1,
        hasFixture: true,
        unemployed: true,
      }),
    ).toBe("job-approach");
  });

  it("advances the football world instead of selecting a team while unemployed", () => {
    const step = nextCareerStep({
      pendingOffers: 0,
      pendingContracts: 0,
      hasJobOffer: false,
      pendingApproaches: 0,
      hasFixture: true,
      unemployed: true,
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
        pendingApproaches: 0,
        hasFixture: false,
        closeSeason: true,
      }),
    ).toBe("preseason-week");
    expect(continueLabel("preseason-week", 0)).toBe(
      "Summer preseason training week 1",
    );
    expect(continueLabel("preseason-week", 4)).toBe(
      "Summer preseason training week 5",
    );
  });
});
