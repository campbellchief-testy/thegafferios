import type { CSSProperties } from "react";
import type {
  GoalCelebrationPlayer,
  GoalCelebrationPresentation,
  GoalCelebrationStyle,
} from "./goalCelebration";
import RetroMatchPlayer from "./RetroMatchPlayer";
import "./RetroGoalCelebration.css";

type CelebrationSpot = Readonly<{
  x: number;
  y: number;
  facing: "left" | "right";
  entryX: number;
  entryY: number;
}>;

const celebrationLayouts: Record<
  GoalCelebrationStyle,
  readonly CelebrationSpot[]
> = {
  "knee-slide": [
    { x: 44, y: 67, facing: "right", entryX: -230, entryY: 0 },
    { x: 56, y: 63, facing: "left", entryX: 50, entryY: 12 },
    { x: 62, y: 69, facing: "left", entryX: 90, entryY: 18 },
    { x: 68, y: 61, facing: "left", entryX: 130, entryY: 24 },
    { x: 74, y: 70, facing: "left", entryX: 170, entryY: 28 },
  ],
  "jump-turn": [
    { x: 50, y: 58, facing: "right", entryX: 0, entryY: 0 },
    { x: 39, y: 65, facing: "right", entryX: -45, entryY: 12 },
    { x: 61, y: 65, facing: "left", entryX: 45, entryY: 12 },
    { x: 29, y: 70, facing: "right", entryX: -85, entryY: 20 },
    { x: 71, y: 70, facing: "left", entryX: 85, entryY: 20 },
  ],
  "arms-up-run": [
    { x: 43, y: 61, facing: "right", entryX: -260, entryY: 8 },
    { x: 56, y: 64, facing: "left", entryX: 45, entryY: 12 },
    { x: 62, y: 70, facing: "left", entryX: 90, entryY: 18 },
    { x: 69, y: 62, facing: "left", entryX: 135, entryY: 24 },
    { x: 76, y: 70, facing: "left", entryX: 180, entryY: 28 },
  ],
  "pile-on": [
    { x: 50, y: 70, facing: "right", entryX: 0, entryY: 0 },
    { x: 43, y: 65, facing: "right", entryX: -180, entryY: 18 },
    { x: 57, y: 65, facing: "left", entryX: 180, entryY: 18 },
    { x: 36, y: 70, facing: "right", entryX: -250, entryY: 26 },
    { x: 64, y: 70, facing: "left", entryX: 250, entryY: 26 },
  ],
};

function celebrationSpots(
  presentation: GoalCelebrationPresentation,
): readonly CelebrationSpot[] {
  const spots = celebrationLayouts[presentation.style];
  if (presentation.direction === "from-left") return spots;

  return spots.map((spot) => ({
    ...spot,
    x: 100 - spot.x,
    facing: spot.facing === "left" ? "right" : "left",
    entryX: -spot.entryX,
  }));
}

const confettiSpots = [
  [8, 18],
  [17, 35],
  [26, 12],
  [35, 28],
  [45, 16],
  [55, 32],
  [64, 10],
  [73, 25],
  [82, 14],
  [91, 34],
  [31, 43],
  [69, 45],
] as const;

export default function RetroGoalCelebration({
  commentary,
  presentation,
  side,
  players,
  kitPattern,
  kitStyle,
  primary,
  secondary,
  shorts,
  homePrimary,
  homeSecondary,
  awayPrimary,
  awaySecondary,
  night,
  reducedMotion,
}: {
  commentary: string;
  presentation: GoalCelebrationPresentation;
  side: "home" | "away";
  players: readonly GoalCelebrationPlayer[];
  kitPattern: string;
  kitStyle: CSSProperties;
  primary: string;
  secondary: string;
  shorts: string;
  homePrimary: string;
  homeSecondary: string;
  awayPrimary: string;
  awaySecondary: string;
  night: boolean;
  reducedMotion: boolean;
}) {
  const spots = celebrationSpots(presentation);

  return (
    <div
      className={`retro-goal-celebration celebration-${presentation.style} ${presentation.direction} ${night ? "is-night" : "is-day"} ${reducedMotion ? "motion-reduced" : ""}`}
      style={
        {
          "--celebration-primary": primary,
          "--celebration-secondary": secondary,
          "--celebration-shorts": shorts,
          "--celebration-home-primary": homePrimary,
          "--celebration-home-secondary": homeSecondary,
          "--celebration-away-primary": awayPrimary,
          "--celebration-away-secondary": awaySecondary,
        } as CSSProperties
      }
      aria-hidden="true"
    >
      <div className="retro-celebration-stand">
        <span className="retro-celebration-roof" />
        <span className="retro-celebration-crowd crowd-upper" />
        <span className="retro-celebration-crowd crowd-lower" />
        <span className="retro-celebration-stand-aisle aisle-left" />
        <span className="retro-celebration-stand-aisle aisle-right" />
        <span className="retro-celebration-stand-front" />
      </div>
      <span className="retro-celebration-light celebration-light-left">
        {Array.from({ length: 6 }, (_, index) => (
          <i key={index} />
        ))}
      </span>
      <span className="retro-celebration-light celebration-light-right">
        {Array.from({ length: 6 }, (_, index) => (
          <i key={index} />
        ))}
      </span>
      <div className="retro-celebration-turf" />
      <div className="retro-celebration-benches">
        {(["home", "away"] as const).map((benchSide) => (
          <span
            className={`retro-celebration-bench celebration-bench-${benchSide}`}
            key={benchSide}
          >
            <strong>{benchSide.toUpperCase()}</strong>
            <span>
              {Array.from({ length: 5 }, (_, index) => (
                <i key={index} />
              ))}
            </span>
          </span>
        ))}
      </div>
      {confettiSpots.map(([x, y], index) => (
        <i
          className="retro-celebration-confetti"
          key={`${x}-${y}`}
          style={
            {
              "--confetti-x": `${x}%`,
              "--confetti-y": `${y}%`,
              "--confetti-delay": `${(index % 4) * 70}ms`,
            } as CSSProperties
          }
        />
      ))}
      <div className="retro-celebration-players">
        {players.map((player, index) => {
          const spot = spots[index] ?? spots[0];
          const role = player.assigned_role ?? player.position;
          const playerStyle = {
            ...kitStyle,
            "--celebration-entry-x": `${spot.entryX}px`,
            "--celebration-entry-y": `${spot.entryY}px`,
          } as CSSProperties;

          return (
            <RetroMatchPlayer
              key={`${player.name}-${index}`}
              playerName={player.name}
              surname={player.name}
              role={role}
              side={side}
              actionSide={side}
              x={spot.x}
              y={spot.y}
              fallbackFacing={spot.facing}
              moving={false}
              active={false}
              receiving={false}
              goalkeeper={false}
              kitPattern={kitPattern}
              kitStyle={playerStyle}
              playKind="shot"
              outcome="goal"
              outcomeRevealed
              progress={1}
              reducedMotion={reducedMotion}
              showRole={false}
              className={
                index === 0 ? "celebration-scorer" : "celebration-teammate"
              }
            />
          );
        })}
      </div>
      <strong className="retro-celebration-caption">{commentary}</strong>
    </div>
  );
}
