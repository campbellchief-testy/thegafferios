export type StadiumPresentation = {
  size: "small" | "medium" | "large";
  capacity: number;
  variant: number;
  night: boolean;
};

function stableVariant(clubName: string): number {
  let hash = 0;
  for (const character of clubName) {
    hash = (hash * 31 + character.charCodeAt(0)) >>> 0;
  }
  return (hash % 3) + 1;
}

export function resolveStadiumPresentation(
  stadium: Partial<StadiumPresentation> | undefined,
  clubName: string,
): StadiumPresentation {
  const size = ["small", "medium", "large"].includes(stadium?.size ?? "")
    ? (stadium?.size as StadiumPresentation["size"])
    : "medium";
  const requestedVariant = Math.round(stadium?.variant ?? Number.NaN);
  const variant = [1, 2, 3].includes(requestedVariant)
    ? requestedVariant
    : stableVariant(clubName);

  return {
    size,
    capacity: Math.max(0, Math.round(stadium?.capacity ?? 0)),
    variant,
    night: stadium?.night ?? false,
  };
}
