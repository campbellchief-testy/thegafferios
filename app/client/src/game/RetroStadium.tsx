import type { CSSProperties } from "react";
import type { StadiumPresentation } from "./retroStadiumPresentation";
import "./RetroStadium.css";

function Stand({ side }: { side: "north" | "south" | "east" | "west" }) {
  return (
    <span className={`retro-stand stand-${side}`}>
      <span className="stand-roof" />
      <span className="stand-tier stand-tier-upper" />
      <span className="stand-tier stand-tier-lower" />
      <span className="stand-aisle stand-aisle-first" />
      <span className="stand-aisle stand-aisle-second" />
      <span className="stand-gantry" />
      <span className="stand-barrier" />
    </span>
  );
}

function Floodlight({ corner }: { corner: "nw" | "ne" | "sw" | "se" }) {
  return (
    <span className={`floodlight floodlight-${corner}`}>
      <span className="floodlight-tower" />
      <span className="floodlight-bank">
        {Array.from({ length: 8 }, (_, index) => (
          <i key={index} />
        ))}
      </span>
    </span>
  );
}

export default function RetroStadium({
  stadium,
  homeColour,
  awayColour,
  excited,
}: {
  stadium: StadiumPresentation;
  homeColour: string;
  awayColour: string;
  excited: boolean;
}) {
  return (
    <div
      className={`retro-stadium stadium-${stadium.size} stadium-variant-${stadium.variant} ${stadium.night ? "is-night" : "is-day"} ${excited ? "crowd-excited" : ""}`}
      style={
        {
          "--stadium-home": homeColour,
          "--stadium-away": awayColour,
        } as CSSProperties
      }
      aria-hidden="true"
    >
      <span className="stadium-sky" />
      <span className="stadium-outer-wall" />
      <span className="stadium-corner corner-nw" />
      <span className="stadium-corner corner-ne" />
      <span className="stadium-corner corner-sw" />
      <span className="stadium-corner corner-se" />
      <Stand side="north" />
      <Stand side="south" />
      <Stand side="west" />
      <Stand side="east" />
      <span className="stadium-tunnel" />
      <span className="stadium-service-gate gate-west" />
      <span className="stadium-service-gate gate-east" />
      <span className="stadium-dugout dugout-home" />
      <span className="stadium-dugout dugout-away" />
      <Floodlight corner="nw" />
      <Floodlight corner="ne" />
      <Floodlight corner="sw" />
      <Floodlight corner="se" />
    </div>
  );
}
