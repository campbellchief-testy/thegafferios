const fitnessLevels: Record<string, number> = {
  Terrible: 1,
  Bad: 2,
  "Not bad": 3,
  Good: 4,
  "Very good": 5,
  Excellent: 6,
};

export function fitnessLevel(condition: string): number {
  return fitnessLevels[condition] ?? 0;
}

export function fitnessRisk(condition: string): "low" | "medium" | "high" {
  const level = fitnessLevel(condition);
  if (level <= 2) return "high";
  if (level <= 3) return "medium";
  return "low";
}

export function assistantFitnessAdvice(
  condition: string,
  availability: string,
): string | null {
  if (availability === "Injured")
    return "Assistant: This player is injured. Rest will serve their recovery time, but will not restore fitness until they are available again.";
  const risk = fitnessRisk(condition);
  if (risk === "high")
    return "Assistant: Fitness is dangerously low. Starting this player carries a serious injury risk; rest is strongly advised.";
  if (risk === "medium")
    return "Assistant: This player is below full fitness and has an increased injury risk. Consider resting them.";
  return null;
}
