export type ContinueStep =
  | "job-offer"
  | "job-approach"
  | "transfer-offers"
  | "routine-decisions"
  | "contract-talks"
  | "unemployed-week"
  | "preseason-week"
  | "next-match"
  | "career";

export function nextCareerStep({
  pendingOffers,
  pendingContracts,
  pendingRenewals = 0,
  pendingTrialistReviews = 0,
  hasJobOffer,
  hasJobApproach,
  canAdvanceUnemployedWeek = false,
  hasFixture,
  canAdvancePreseason = false,
}: {
  pendingOffers: number;
  pendingContracts: number;
  pendingRenewals?: number;
  pendingTrialistReviews?: number;
  hasJobOffer: boolean;
  hasJobApproach: boolean;
  canAdvanceUnemployedWeek?: boolean;
  hasFixture: boolean;
  canAdvancePreseason?: boolean;
}): ContinueStep {
  if (hasJobOffer) return "job-offer";
  if (hasJobApproach) return "job-approach";
  if (canAdvanceUnemployedWeek) return "unemployed-week";
  if (pendingOffers > 0) return "transfer-offers";
  if (pendingRenewals > 0 || pendingTrialistReviews > 0)
    return "routine-decisions";
  if (pendingContracts > 0) return "contract-talks";
  if (canAdvancePreseason) return "preseason-week";
  if (hasFixture) return "next-match";
  return "career";
}

export function selectedMatchPlayback(
  selected: "full" | "critical-only" | "instant",
  simulateNeutral: boolean,
) {
  if (simulateNeutral) return "instant";
  return selected === "instant" ? "full" : selected;
}

export function continueLabel(
  step: ContinueStep,
  completedPreseasonWeeks = 0,
): string {
  return {
    "job-offer": "Decide job offer",
    "job-approach": "Review job approach",
    "transfer-offers": "Review transfer inbox",
    "routine-decisions": "Review club decisions",
    "contract-talks": "Continue contract talks",
    "unemployed-week": "Advance one week",
    "preseason-week": `Summer preseason training week ${completedPreseasonWeeks + 1}`,
    "next-match": "Prepare next match",
    career: "Continue career",
  }[step];
}
