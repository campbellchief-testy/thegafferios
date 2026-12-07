export function lastSavedLabel(lastSavedAt: string | null): string {
  if (!lastSavedAt) return "NOT YET SAVED";

  const savedAt = new Date(lastSavedAt);
  if (Number.isNaN(savedAt.getTime())) return "SAVE TIME UNKNOWN";

  return new Intl.DateTimeFormat("en-GB", {
    dateStyle: "medium",
    timeStyle: "short",
  }).format(savedAt);
}

export function careerPeriodLabel(
  stage: string | null | undefined,
  gameWeek: number,
  competitiveSeasonStarted: boolean,
): string {
  const preseason = ["preseason-weeks", "pre-season"].includes(stage ?? "");

  return preseason && !competitiveSeasonStarted
    ? "Preseason"
    : `Week ${gameWeek}`;
}

export type CareerHeaderClock = {
  season: number;
  week: number;
};

export function careerHeaderClock(
  career: CareerHeaderClock,
  calendar?: CareerHeaderClock | null,
  livingCareer?: CareerHeaderClock | null,
): CareerHeaderClock {
  return livingCareer ?? calendar ?? career;
}
