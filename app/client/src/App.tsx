import { lazy, Suspense, useState } from "react";
import type { ReactNode } from "react";
import {
  disconnectedPlayerGame,
  type PlayerGamePlatform,
} from "./platform/playerGamePlatform";

const PlayerGame = lazy(() => import("./game/PlayerGame"));
const UserManual = lazy(() =>
  import("./game/PlayerGame").then((module) => ({
    default: module.UserManual,
  })),
);
const DevelopmentPreview = lazy(() => import("./DevelopmentPreview"));

export default function App({
  platform = disconnectedPlayerGame,
}: {
  platform?: PlayerGamePlatform;
}) {
  const [screen, setScreen] = useState<"game" | "manual" | "preview">(() =>
    new URLSearchParams(window.location.search).has("preview")
      ? "preview"
      : "game",
  );
  let content: ReactNode;
  if (screen === "preview") {
    content = (
      <>
        <button className="preview-return" onClick={() => setScreen("game")}>
          Return to game connection
        </button>
        <DevelopmentPreview />
      </>
    );
  } else if (screen === "manual") {
    content = (
      <main className="retro-app">
        <button onClick={() => setScreen("game")}>Return to game</button>
        <p className="status-line">
          Web reference guide · Apple purchases are unavailable in this build.
        </p>
        <UserManual />
      </main>
    );
  } else if (platform.connection === "local") {
    content = <PlayerGame platform={platform} />;
  } else if (platform.connection === "read-only") {
    content = (
      <>
        <p className="connection-notice" role="status">
          {platform.careerLoad ||
          platform.firstFriendly ||
          platform.weeklyAccounts ||
          platform.clubDecisions
            ? "Verified game connection · purchases are unavailable in this build."
            : "Read-only game connection · changes and purchases are unavailable."}
        </p>
        <PlayerGame platform={platform} />
      </>
    );
  } else {
    content = (
      <main className="retro-app connection-screen">
        <header className="top-bar">
          <div>
            <p>THE BEAUTIFUL GAME</p>
            <h1>The Gaffer</h1>
            <span>Football management</span>
          </div>
        </header>
        <section className="window" aria-labelledby="connection-title">
          <header className="window-title">
            <span>01</span>
            <h2 id="connection-title">Game connection</h2>
            <i />
          </header>
          <p role="status">
            A verified game connection is not available in this build. No
            account credentials or saved-career changes will be sent.
          </p>
          <div className="connection-actions">
            <button onClick={() => setScreen("manual")}>
              Read the game manual
            </button>
            <button onClick={() => setScreen("preview")}>
              Open read-only development preview
            </button>
          </div>
        </section>
      </main>
    );
  }
  return (
    <Suspense
      fallback={
        <main className="retro-app">
          <p role="status">Loading game screen…</p>
        </main>
      }
    >
      {content}
    </Suspense>
  );
}
