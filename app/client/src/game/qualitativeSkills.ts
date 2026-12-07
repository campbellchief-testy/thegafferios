export const skillOrder = [
  "None",
  "Terrible",
  "Bad",
  "Not bad",
  "Good",
  "Very good",
  "Excellent",
  "Superb",
  "Supremo",
  "Ace",
] as const;

export function filledSkillSegments(value: string): number {
  const index = skillOrder.indexOf(value as (typeof skillOrder)[number]);
  if (index < 0) return 0;
  return index === skillOrder.length - 1 ? 10 : index;
}
