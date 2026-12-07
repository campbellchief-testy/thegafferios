export type TacticKey =
  | "positioning"
  | "possession"
  | "passing"
  | "aggression"
  | "defence"
  | "offside"
  | "marking";

export type TeamTactics = Record<TacticKey, string>;

export const defaultTeamTactics: TeamTactics = {
  positioning: "stay-back",
  possession: "keep-ball",
  passing: "short-passes",
  aggression: "avoid-injury",
  defence: "half-pitch",
  offside: "play-safe",
  marking: "zonal",
};

export const tacticOptions: {
  key: TacticKey;
  label: string;
  options: [string, string][];
}[] = [
  {
    key: "positioning",
    label: "Positioning",
    options: [
      ["push-forward", "Push Forward"],
      ["stay-back", "Stay Back"],
    ],
  },
  {
    key: "possession",
    label: "Possession",
    options: [
      ["keep-ball", "Keep the Ball"],
      ["pass-quickly", "Pass Quickly"],
    ],
  },
  {
    key: "passing",
    label: "Passing",
    options: [
      ["long-passes", "Long Passes"],
      ["short-passes", "Short Passes"],
    ],
  },
  {
    key: "aggression",
    label: "Aggression",
    options: [
      ["go-in-hard", "Go In Hard"],
      ["avoid-injury", "Avoid Injury"],
    ],
  },
  {
    key: "defence",
    label: "Defence",
    options: [
      ["full-pitch", "Full Pitch"],
      ["half-pitch", "Half Pitch"],
    ],
  },
  {
    key: "offside",
    label: "Offside",
    options: [
      ["offside-trap", "Offside Trap"],
      ["play-safe", "Play Safe"],
    ],
  },
  {
    key: "marking",
    label: "Marking",
    options: [
      ["man-to-man", "Man to Man"],
      ["zonal", "Zonal"],
    ],
  },
];

export function tacticLabel(key: TacticKey, value: string): string {
  return (
    tacticOptions
      .find((item) => item.key === key)
      ?.options.find(([option]) => option === value)?.[1] ?? value
  );
}
