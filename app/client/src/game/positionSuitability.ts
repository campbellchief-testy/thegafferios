import { filledSkillSegments } from "./qualitativeSkills";

export type Suitability =
  "Natural" | "Accomplished" | "Competent" | "Makeshift" | "Unsuitable";

export function positionSuitabilityLabel(suitability: Suitability): string {
  return {
    Natural: "Natural",
    Accomplished: "Accomplished",
    Competent: "Can do it",
    Makeshift: "Can do it",
    Unsuitable: "No fit",
  }[suitability];
}

const related = [
  ["Left back", "Left midfield", "Left wing"],
  ["Right back", "Right midfield", "Right wing"],
  ["Centre back", "Defensive midfield", "Centre midfield"],
  ["Centre midfield", "Defensive midfield", "Attacking midfield"],
  ["Attacking midfield", "Centre forward"],
  ["Centre forward", "Striker"],
];

function unit(position: string) {
  if (position === "Goalkeeper") return "goalkeeper";
  if (position.includes("back")) return "defence";
  if (position.includes("midfield")) return "midfield";
  return "attack";
}

export function positionSuitability(
  naturalPosition: string,
  assignedRole: string,
  formation?: string,
  playerKey?: number,
  skill?: string,
): Suitability {
  if (naturalPosition === assignedRole) return "Natural";
  if (
    (formation?.startsWith("4-4-2") || formation?.startsWith("3-5-2")) &&
    ["Centre forward", "Striker"].includes(naturalPosition) &&
    ["Centre forward", "Striker"].includes(assignedRole)
  )
    return "Natural";
  if (naturalPosition === "Goalkeeper" || assignedRole === "Goalkeeper")
    return "Unsuitable";
  const specialistRoles = ["Attacking midfield", "Defensive midfield"];
  if (
    (naturalPosition === "Centre midfield" &&
      specialistRoles.includes(assignedRole)) ||
    (assignedRole === "Centre midfield" &&
      specialistRoles.includes(naturalPosition))
  ) {
    const adaptability =
      (skill === "Ace" ? 10 : filledSkillSegments(skill ?? "Good")) +
      (((playerKey ?? 0) * 37 + 11) % 3) -
      1;
    if (adaptability >= 7) return "Accomplished";
    if (adaptability >= 4) return "Competent";
    return "Makeshift";
  }
  if (
    related.some(
      (family) =>
        family.includes(naturalPosition) && family.includes(assignedRole),
    )
  )
    return "Accomplished";
  if (unit(naturalPosition) === unit(assignedRole)) return "Competent";
  const units = ["defence", "midfield", "attack"];
  if (
    Math.abs(
      units.indexOf(unit(naturalPosition)) - units.indexOf(unit(assignedRole)),
    ) === 1
  )
    return "Makeshift";
  return "Unsuitable";
}
