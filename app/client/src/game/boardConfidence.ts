export function boardSupportLabel(confidence: number): string {
  if (confidence >= 85) return "Unshakeable";
  if (confidence >= 70) return "Strong";
  if (confidence >= 55) return "Steady";
  if (confidence >= 40) return "Uncertain";
  if (confidence >= 25) return "Fragile";
  return "Critical";
}
