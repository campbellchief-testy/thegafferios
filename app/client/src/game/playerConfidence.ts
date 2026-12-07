const confidenceLevels: Record<string, number> = {
  Depressed: 1,
  Low: 2,
  Steady: 3,
  Confident: 4,
  Flying: 5,
  "Over-confident": 6,
  Excellent: 6,
  "Very good": 5,
  Good: 4,
  "Not bad": 3,
  Bad: 2,
  Terrible: 1,
};

export function confidenceLevel(value: string): number {
  return confidenceLevels[value] ?? 0;
}

export function assistantConfidenceAdvice(players: { confidence: string }[]): {
  headline: string;
  detail: string;
  tone: "good" | "steady" | "warning";
} {
  if (players.length === 0)
    return {
      headline: "No XI selected",
      detail: "Pick the side before assessing the dressing-room mood.",
      tone: "steady",
    };
  const low = players.filter((player) =>
    ["Low", "Depressed"].includes(player.confidence),
  ).length;
  const overConfident = players.filter(
    (player) => player.confidence === "Over-confident",
  ).length;
  if (overConfident === players.length)
    return {
      headline: "Complacency warning",
      detail:
        "Every player expects this to be easy. Remind them that reputations do not win matches.",
      tone: "warning",
    };
  if (overConfident >= 3)
    return {
      headline: "Confidence is becoming complacency",
      detail: `${overConfident} selected players may be taking the opposition too lightly.`,
      tone: "warning",
    };
  if (low >= 4)
    return {
      headline: "The XI need lifting",
      detail: `${low} selected players are short of belief. A positive result could change the mood quickly.`,
      tone: "warning",
    };
  if (
    players.every((player) =>
      ["Confident", "Flying"].includes(player.confidence),
    )
  )
    return {
      headline: "The XI believe",
      detail: "The selected side are assured without losing focus.",
      tone: "good",
    };
  return {
    headline: "Confidence is balanced",
    detail: "The mood is mixed but there is no broad confidence concern.",
    tone: "steady",
  };
}
