export type TimelineAction = Readonly<{
  id: string;
  minute: number;
  kind: string;
  side: "home" | "away";
  player_id: number;
}>;

export type PlaybackFrame = Readonly<{
  actionId: string;
  clockSeconds: number;
  focusPlayerId: number;
  ballOwnerPlayerId: number;
}>;

export function consumeTimeline(
  actions: readonly TimelineAction[],
): PlaybackFrame[] {
  let previousMinute = -1;
  const seen = new Set<string>();

  return actions.map((action) => {
    if (seen.has(action.id)) {
      throw new Error(`Duplicate action id: ${action.id}`);
    }
    if (
      action.minute < previousMinute ||
      action.minute < 0 ||
      action.minute > 130
    ) {
      throw new Error(`Invalid match clock at action: ${action.id}`);
    }

    seen.add(action.id);
    previousMinute = action.minute;

    return {
      actionId: action.id,
      clockSeconds: action.minute * 60,
      focusPlayerId: action.player_id,
      ballOwnerPlayerId: action.player_id,
    };
  });
}
