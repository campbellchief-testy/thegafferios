import type { CSSProperties } from "react";
import type { MatchAction } from "./matchPlayback";
import { penaltyKickResultLabel } from "./matchPlayback";
import RetroMatchPlayer from "./RetroMatchPlayer";
import "./RetroPenaltyCutaway.css";

const clamp = (value: number, minimum: number, maximum: number) =>
  Math.max(minimum, Math.min(maximum, value));

const surname = (name: string) => name.trim().split(/\s+/).at(-1) ?? name;

export default function RetroPenaltyCutaway({
  action,
  progress,
  outcomeRevealed,
  takerKitPattern,
  takerKitStyle,
  goalkeeperKitPattern,
  goalkeeperKitStyle,
  goalkeeperName,
  night,
  reducedMotion,
}: {
  action: MatchAction;
  progress: number;
  outcomeRevealed: boolean;
  takerKitPattern: string;
  takerKitStyle: CSSProperties;
  goalkeeperKitPattern: string;
  goalkeeperKitStyle: CSSProperties;
  goalkeeperName: string;
  night: boolean;
  reducedMotion: boolean;
}) {
  const runUp = clamp(progress / 0.4, 0, 1);
  const flight = clamp((progress - 0.4) / 0.28, 0, 1);
  const direction = (action.ball_to?.y ?? 50) < 50 ? -1 : 1;
  const targetX =
    action.penalty_miss_type === "crossbar" ||
    action.penalty_miss_type === "over"
      ? 50
      : 50 + direction * (action.penalty_miss_type === "wide" ? 25 : 17);
  const targetY =
    action.penalty_miss_type === "over"
      ? 19
      : action.penalty_miss_type === "crossbar"
        ? 28
        : 39;
  const ballX = 50 + (targetX - 50) * flight;
  const ballY = 70 + (targetY - 70) * flight;
  const keeperDive = clamp((progress - 0.46) / 0.2, 0, 1);
  const keeperX = 50 + direction * 14 * keeperDive;
  const penaltyOutcome = penaltyKickResultLabel(action);

  return (
    <div
      className={`retro-penalty-cutaway ${night ? "is-night" : "is-day"} ${outcomeRevealed ? "outcome-revealed" : ""} ${reducedMotion ? "motion-reduced" : ""}`}
      aria-hidden="true"
    >
      <div className="retro-penalty-stand">
        <span className="retro-penalty-roof" />
        <span className="retro-penalty-crowd" />
        <span className="retro-penalty-floodlight light-left" />
        <span className="retro-penalty-floodlight light-right" />
      </div>
      <div className="retro-penalty-turf">
        <span className="retro-penalty-box" />
        <span className="retro-penalty-spot" />
        <span className="retro-penalty-goal">
          <i />
        </span>
        <RetroMatchPlayer
          playerName={goalkeeperName}
          surname={surname(goalkeeperName)}
          role="GK"
          side={action.side === "home" ? "away" : "home"}
          actionSide={action.side}
          x={keeperX}
          y={38}
          fallbackFacing="left"
          moving={progress > 0.45 && progress < 0.72}
          active={false}
          receiving={action.penalty_miss_type === "saved"}
          goalkeeper
          kitPattern={goalkeeperKitPattern}
          kitStyle={goalkeeperKitStyle}
          playKind="shot"
          outcome={action.outcome}
          penaltyMissType={action.penalty_miss_type}
          outcomeRevealed={outcomeRevealed}
          progress={progress}
          reducedMotion={reducedMotion}
          showRole={false}
          className="retro-penalty-keeper"
        />
        <RetroMatchPlayer
          playerName={action.player_name}
          surname={surname(action.player_name)}
          role="ST"
          side={action.side}
          actionSide={action.side}
          x={50}
          y={82 - runUp * 13}
          fallbackFacing="right"
          moving={progress < 0.46}
          active
          receiving={false}
          goalkeeper={false}
          kitPattern={takerKitPattern}
          kitStyle={takerKitStyle}
          playKind="shot"
          outcome={action.outcome}
          penaltyMissType={action.penalty_miss_type}
          outcomeRevealed={outcomeRevealed}
          progress={progress}
          reducedMotion={reducedMotion}
          showRole={false}
          className="retro-penalty-taker"
        />
        <span
          className="retro-penalty-ball"
          style={
            {
              "--penalty-ball-x": `${ballX}%`,
              "--penalty-ball-y": `${ballY}%`,
              "--penalty-ball-lift": `${Math.sin(flight * Math.PI) * 9}px`,
            } as CSSProperties
          }
        >
          ●
        </span>
      </div>
      {!outcomeRevealed ? (
        <strong className="retro-penalty-call">PENALTY!</strong>
      ) : (
        <strong className="retro-penalty-result">{penaltyOutcome}</strong>
      )}
    </div>
  );
}
