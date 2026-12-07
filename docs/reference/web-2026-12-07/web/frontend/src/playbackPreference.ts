export function savedPlaybackMode(value: string | null): "full" | "instant" {
  return value === "instant" ? "instant" : "full";
}
