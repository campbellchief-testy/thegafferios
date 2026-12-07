import type { CSSProperties } from "react";
import type { ActionPlayKind } from "./matchPlayback";
import {
  inferRetroAnimation,
  type RetroPlayerFacing,
} from "./retroMatchAnimation";
import "./RetroMatchPlayer.css";

function paletteFor(name: string): { skin: string; hair: string } {
  let hash = 0;
  for (const character of name) {
    hash = (hash * 31 + character.charCodeAt(0)) >>> 0;
  }
  const skinTones = ["#f2c18d", "#cf8d5e", "#925738", "#5f3527"];
  const hairColours = ["#20150f", "#50301e", "#b17a3e", "#d7c0a3"];
  return {
    skin: skinTones[hash % skinTones.length],
    hair: hairColours[(hash >>> 3) % hairColours.length],
  };
}

function animationVariant(name: string): number {
  let hash = 0;
  for (const character of name) {
    hash = (hash * 33 + character.charCodeAt(0)) >>> 0;
  }
  return (hash % 3) + 1;
}

export default function RetroMatchPlayer({
  playerName,
  surname,
  role,
  side,
  actionSide,
  x,
  y,
  fallbackFacing,
  moving,
  active,
  receiving,
  goalkeeper,
  kitPattern,
  kitStyle,
  playKind,
  outcome,
  penaltyMissType,
  outcomeRevealed,
  progress,
  reducedMotion,
  showRole = true,
  className = "",
}: {
  playerName: string;
  surname: string;
  role: string;
  side: "home" | "away";
  actionSide: "home" | "away";
  x: number;
  y: number;
  fallbackFacing: RetroPlayerFacing;
  moving: boolean;
  active: boolean;
  receiving: boolean;
  goalkeeper: boolean;
  kitPattern: string;
  kitStyle: CSSProperties;
  playKind: ActionPlayKind;
  outcome: string;
  penaltyMissType?: string;
  outcomeRevealed: boolean;
  progress: number;
  reducedMotion: boolean;
  showRole?: boolean;
  className?: string;
}) {
  const facing = fallbackFacing;
  const animation = reducedMotion
    ? "idle"
    : inferRetroAnimation({
        moving,
        active,
        receiving,
        goalkeeper,
        side,
        actionSide,
        playKind,
        outcome,
        penaltyMissType,
        outcomeRevealed,
        progress,
      });
  const palette = paletteFor(playerName);
  const variant = animationVariant(playerName);

  return (
    <span
      className={`retro-match-player ${side} kit-${goalkeeper ? "solid" : kitPattern} facing-${facing} is-${animation} animation-variant-${variant} ${goalkeeper ? "goalkeeper" : ""} ${active ? "active" : ""} ${receiving ? "receiving" : ""} ${className}`}
      title={`${playerName}, ${role}`}
      aria-label={`${playerName}, ${role}${active ? ", active player" : ""}`}
      data-animation={animation}
      style={
        {
          "--x": `${x}%`,
          "--y": `${y}%`,
          "--depth": Math.round(y),
          "--player-skin": palette.skin,
          "--player-hair": palette.hair,
          ...kitStyle,
        } as CSSProperties
      }
    >
      <span className="retro-player-shadow" aria-hidden="true" />
      <span className="retro-player-figure" aria-hidden="true">
        <span className="retro-player-arm arm-left" />
        <span className="retro-player-arm arm-right" />
        <span className="retro-player-head">
          <span className="retro-player-hair" />
          <span className="retro-player-face-pixel" />
        </span>
        <span className="retro-player-shirt" />
        <span className="retro-player-shorts" />
        <span className="retro-player-leg leg-left" />
        <span className="retro-player-leg leg-right" />
      </span>
      {showRole && <i aria-hidden="true">{role}</i>}
      <small aria-hidden="true">{surname}</small>
    </span>
  );
}
