export type FormationName =
  | "4-4-2"
  | "4-4-2-standard"
  | "4-4-2-diamond"
  | "4-4-2-wingers"
  | "4-4-2-cf"
  | "4-4-2-dm"
  | "4-4-2-am"
  | "4-3-3"
  | "3-4-3-standard"
  | "3-4-3-diamond"
  | "3-5-2"
  | "3-5-2-cf"
  | "4-5-1"
  | "4-2-3-1"
  | "4-2-3-1-cf"
  | "4-3-2-1"
  | "4-3-2-1-cf"
  | "5-3-2"
  | "5-4-1";

export type FormationSlot = Readonly<{
  x: number;
  y: number;
  line: string;
  role: string;
  shortRole: string;
}>;

function slot(
  x: number,
  y: number,
  line: string,
  role: string,
  shortRole: string,
): FormationSlot {
  return { x, y, line, role, shortRole };
}

const goalkeeper = slot(50, 92, "Goalkeeper", "Goalkeeper", "GK");
const backFour = [
  slot(14, 72, "Defence", "Left back", "LB"),
  slot(38, 72, "Defence", "Centre back", "CB"),
  slot(62, 72, "Defence", "Centre back", "CB"),
  slot(86, 72, "Defence", "Right back", "RB"),
];
const backFive = [
  slot(8, 70, "Defence", "Left back", "LB"),
  slot(29, 74, "Defence", "Centre back", "CB"),
  slot(50, 76, "Defence", "Centre back", "CB"),
  slot(71, 74, "Defence", "Centre back", "CB"),
  slot(92, 70, "Defence", "Right back", "RB"),
];
const standard442 = [
  goalkeeper,
  ...backFour,
  slot(14, 45, "Midfield", "Left midfield", "LM"),
  slot(38, 45, "Midfield", "Centre midfield", "CM"),
  slot(62, 45, "Midfield", "Centre midfield", "CM"),
  slot(86, 45, "Midfield", "Right midfield", "RM"),
  slot(38, 16, "Attack", "Centre forward", "CF"),
  slot(62, 16, "Attack", "Striker", "ST"),
];

const layouts: Record<FormationName, FormationSlot[]> = {
  "4-4-2": standard442,
  "4-4-2-standard": standard442,
  "4-4-2-wingers": [
    goalkeeper,
    ...backFour,
    slot(10, 38, "Midfield", "Left wing", "LW"),
    slot(38, 48, "Midfield", "Centre midfield", "CM"),
    slot(62, 48, "Midfield", "Centre midfield", "CM"),
    slot(90, 38, "Midfield", "Right wing", "RW"),
    slot(38, 15, "Attack", "Striker", "ST"),
    slot(62, 15, "Attack", "Striker", "ST"),
  ],
  "4-4-2-diamond": [
    goalkeeper,
    ...backFour,
    slot(50, 58, "Midfield", "Defensive midfield", "DM"),
    slot(24, 44, "Midfield", "Left midfield", "LM"),
    slot(76, 44, "Midfield", "Right midfield", "RM"),
    slot(50, 31, "Midfield", "Attacking midfield", "AM"),
    slot(38, 13, "Attack", "Centre forward", "CF"),
    slot(62, 13, "Attack", "Striker", "ST"),
  ],
  "4-4-2-cf": [
    goalkeeper,
    ...backFour,
    slot(14, 45, "Midfield", "Left midfield", "LM"),
    slot(38, 45, "Midfield", "Centre midfield", "CM"),
    slot(62, 45, "Midfield", "Centre midfield", "CM"),
    slot(86, 45, "Midfield", "Right midfield", "RM"),
    slot(38, 16, "Attack", "Centre forward", "CF"),
    slot(62, 16, "Attack", "Centre forward", "CF"),
  ],
  "4-4-2-dm": [
    goalkeeper,
    ...backFour,
    slot(14, 45, "Midfield", "Left midfield", "LM"),
    slot(40, 52, "Midfield", "Defensive midfield", "DM"),
    slot(62, 43, "Midfield", "Centre midfield", "CM"),
    slot(86, 45, "Midfield", "Right midfield", "RM"),
    slot(38, 16, "Attack", "Centre forward", "CF"),
    slot(62, 16, "Attack", "Striker", "ST"),
  ],
  "4-4-2-am": [
    goalkeeper,
    ...backFour,
    slot(14, 45, "Midfield", "Left midfield", "LM"),
    slot(38, 47, "Midfield", "Centre midfield", "CM"),
    slot(62, 35, "Midfield", "Attacking midfield", "AM"),
    slot(86, 45, "Midfield", "Right midfield", "RM"),
    slot(38, 16, "Attack", "Centre forward", "CF"),
    slot(62, 16, "Attack", "Striker", "ST"),
  ],
  "4-3-3": [
    goalkeeper,
    ...backFour,
    slot(20, 42, "Midfield", "Centre midfield", "CM"),
    slot(50, 48, "Midfield", "Defensive midfield", "DM"),
    slot(80, 42, "Midfield", "Centre midfield", "CM"),
    slot(14, 18, "Attack", "Left wing", "LW"),
    slot(50, 12, "Attack", "Centre forward", "CF"),
    slot(86, 18, "Attack", "Right wing", "RW"),
  ],
  "3-4-3-standard": [
    goalkeeper,
    slot(26, 72, "Defence", "Centre back", "CB"),
    slot(50, 68, "Defence", "Centre back", "CB"),
    slot(74, 72, "Defence", "Centre back", "CB"),
    slot(12, 45, "Midfield", "Left midfield", "LM"),
    slot(38, 48, "Midfield", "Centre midfield", "CM"),
    slot(62, 48, "Midfield", "Centre midfield", "CM"),
    slot(88, 45, "Midfield", "Right midfield", "RM"),
    slot(14, 16, "Attack", "Left wing", "LW"),
    slot(50, 11, "Attack", "Centre forward", "CF"),
    slot(86, 16, "Attack", "Right wing", "RW"),
  ],
  "3-4-3-diamond": [
    goalkeeper,
    slot(26, 72, "Defence", "Centre back", "CB"),
    slot(50, 68, "Defence", "Centre back", "CB"),
    slot(74, 72, "Defence", "Centre back", "CB"),
    slot(50, 57, "Midfield", "Defensive midfield", "DM"),
    slot(24, 44, "Midfield", "Left midfield", "LM"),
    slot(76, 44, "Midfield", "Right midfield", "RM"),
    slot(50, 31, "Midfield", "Attacking midfield", "AM"),
    slot(14, 12, "Attack", "Left wing", "LW"),
    slot(50, 9, "Attack", "Centre forward", "CF"),
    slot(86, 12, "Attack", "Right wing", "RW"),
  ],
  "3-5-2": [
    goalkeeper,
    slot(26, 72, "Defence", "Centre back", "CB"),
    slot(50, 68, "Defence", "Centre back", "CB"),
    slot(74, 72, "Defence", "Centre back", "CB"),
    slot(10, 44, "Midfield", "Left midfield", "LM"),
    slot(30, 48, "Midfield", "Centre midfield", "CM"),
    slot(50, 54, "Midfield", "Defensive midfield", "DM"),
    slot(70, 48, "Midfield", "Centre midfield", "CM"),
    slot(90, 44, "Midfield", "Right midfield", "RM"),
    slot(38, 14, "Attack", "Centre forward", "CF"),
    slot(62, 14, "Attack", "Striker", "ST"),
  ],
  "3-5-2-cf": [
    goalkeeper,
    slot(26, 72, "Defence", "Centre back", "CB"),
    slot(50, 68, "Defence", "Centre back", "CB"),
    slot(74, 72, "Defence", "Centre back", "CB"),
    slot(10, 44, "Midfield", "Left midfield", "LM"),
    slot(30, 48, "Midfield", "Centre midfield", "CM"),
    slot(50, 54, "Midfield", "Defensive midfield", "DM"),
    slot(70, 48, "Midfield", "Centre midfield", "CM"),
    slot(90, 44, "Midfield", "Right midfield", "RM"),
    slot(38, 14, "Attack", "Centre forward", "CF"),
    slot(62, 14, "Attack", "Centre forward", "CF"),
  ],
  "4-5-1": [
    goalkeeper,
    ...backFour,
    slot(10, 43, "Midfield", "Left midfield", "LM"),
    slot(30, 48, "Midfield", "Centre midfield", "CM"),
    slot(50, 55, "Midfield", "Defensive midfield", "DM"),
    slot(70, 48, "Midfield", "Centre midfield", "CM"),
    slot(90, 43, "Midfield", "Right midfield", "RM"),
    slot(50, 13, "Attack", "Striker", "ST"),
  ],
  "4-2-3-1": [
    goalkeeper,
    ...backFour,
    slot(38, 56, "Midfield", "Defensive midfield", "DM"),
    slot(62, 56, "Midfield", "Defensive midfield", "DM"),
    slot(16, 34, "Midfield", "Left wing", "LW"),
    slot(50, 35, "Midfield", "Attacking midfield", "AM"),
    slot(84, 34, "Midfield", "Right wing", "RW"),
    slot(50, 12, "Attack", "Striker", "ST"),
  ],
  "4-2-3-1-cf": [
    goalkeeper,
    ...backFour,
    slot(38, 56, "Midfield", "Defensive midfield", "DM"),
    slot(62, 56, "Midfield", "Defensive midfield", "DM"),
    slot(16, 34, "Midfield", "Left wing", "LW"),
    slot(50, 35, "Midfield", "Attacking midfield", "AM"),
    slot(84, 34, "Midfield", "Right wing", "RW"),
    slot(50, 12, "Attack", "Centre forward", "CF"),
  ],
  "4-3-2-1": [
    goalkeeper,
    ...backFour,
    slot(27, 54, "Midfield", "Centre midfield", "CM"),
    slot(50, 59, "Midfield", "Defensive midfield", "DM"),
    slot(73, 54, "Midfield", "Centre midfield", "CM"),
    slot(36, 34, "Midfield", "Attacking midfield", "AM"),
    slot(64, 34, "Midfield", "Attacking midfield", "AM"),
    slot(50, 12, "Attack", "Striker", "ST"),
  ],
  "4-3-2-1-cf": [
    goalkeeper,
    ...backFour,
    slot(27, 54, "Midfield", "Centre midfield", "CM"),
    slot(50, 59, "Midfield", "Defensive midfield", "DM"),
    slot(73, 54, "Midfield", "Centre midfield", "CM"),
    slot(36, 34, "Midfield", "Attacking midfield", "AM"),
    slot(64, 34, "Midfield", "Attacking midfield", "AM"),
    slot(50, 12, "Attack", "Centre forward", "CF"),
  ],
  "5-3-2": [
    goalkeeper,
    ...backFive,
    slot(28, 45, "Midfield", "Centre midfield", "CM"),
    slot(50, 52, "Midfield", "Defensive midfield", "DM"),
    slot(72, 45, "Midfield", "Centre midfield", "CM"),
    slot(38, 15, "Attack", "Centre forward", "CF"),
    slot(62, 15, "Attack", "Striker", "ST"),
  ],
  "5-4-1": [
    goalkeeper,
    ...backFive,
    slot(12, 43, "Midfield", "Left midfield", "LM"),
    slot(38, 47, "Midfield", "Centre midfield", "CM"),
    slot(62, 47, "Midfield", "Centre midfield", "CM"),
    slot(88, 43, "Midfield", "Right midfield", "RM"),
    slot(50, 13, "Attack", "Striker", "ST"),
  ],
};

export function formationSlots(formation: string): FormationSlot[] {
  return layouts[formation as FormationName] ?? layouts["4-4-2-standard"];
}
