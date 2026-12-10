import { lazy, Suspense, useEffect, useState } from "react";
import type { ReactNode } from "react";
import {
  disconnectedPlayerGame,
  type PlayerGamePlatform,
} from "./platform/playerGamePlatform";
import {
  loadPresentationPreferences,
  resolvedPresentationPreferences,
  savePresentationPreferences,
  type PresentationPreferences,
  type UpdatePresentationPreferences,
} from "./presentationPreferences";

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
  const [systemReducedMotion, setSystemReducedMotion] = useState(() =>
    window.matchMedia("(prefers-reduced-motion: reduce)").matches,
  );
  const [storedPreferences, setStoredPreferences] = useState(() =>
    loadPresentationPreferences(window.localStorage),
  );
  const presentationPreferences = resolvedPresentationPreferences(
    storedPreferences,
    systemReducedMotion,
  );
  const updatePresentationPreferences: UpdatePresentationPreferences = (
    patch,
  ) => {
    setStoredPreferences((current) => {
      const next = { ...current, ...patch, version: 1 as const };
      savePresentationPreferences(window.localStorage, next);
      return next;
    });
  };
  useEffect(() => {
    const media = window.matchMedia("(prefers-reduced-motion: reduce)");
    const changed = () => setSystemReducedMotion(media.matches);
    media.addEventListener("change", changed);
    return () => media.removeEventListener("change", changed);
  }, []);
  let content: ReactNode;
  if (screen === "preview") {
    content = (
      <>
        <button className="preview-return" onClick={() => setScreen("game")}>
          Return to game connection
        </button>
        <DevelopmentPreview
          presentationPreferences={presentationPreferences}
          updatePresentationPreferences={updatePresentationPreferences}
        />
      </>
    );
  } else if (screen === "manual") {
    content = (
      <main className="retro-app">
        <button onClick={() => setScreen("game")}>Return to game</button>
        <p className="status-line">
          Offline Apple guide · gameplay and saves remain on this device.
        </p>
        <UserManual />
      </main>
    );
  } else if (platform.connection === "local") {
    content = (
      <PlayerGame
        platform={platform}
        presentationPreferences={presentationPreferences}
        updatePresentationPreferences={updatePresentationPreferences}
      />
    );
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
        <PlayerGame
          platform={platform}
          presentationPreferences={presentationPreferences}
          updatePresentationPreferences={updatePresentationPreferences}
        />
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
    <>
      <PresentationPreferencesControls
        preferences={presentationPreferences}
        update={updatePresentationPreferences}
      />
      <Suspense
        fallback={
          <main className="retro-app">
            <p role="status">Loading game screen…</p>
          </main>
        }
      >
        {content}
      </Suspense>
    </>
  );
}

function PresentationPreferencesControls({
  preferences,
  update,
}: {
  preferences: PresentationPreferences;
  update: UpdatePresentationPreferences;
}) {
  const toggle = (
    key: "textOnly" | "effects" | "crowd" | "music" | "largeText",
  ) => update({ [key]: !preferences[key] });
  return (
    <details className="retro-app accessibility-strip">
      <summary>Presentation settings</summary>
      <label>
        Speed
        <select
          value={preferences.speed}
          onChange={(event) =>
            update({ speed: Number(event.target.value) as 1 | 2 | 3 | 16 })
          }
        >
          {[1, 2, 3, 16].map((speed) => (
            <option key={speed} value={speed}>
              {speed === 16 ? "Max" : `${speed}×`}
            </option>
          ))}
        </select>
      </label>
      <label>
        Camera
        <select
          value={preferences.camera}
          onChange={(event) =>
            update({ camera: event.target.value as "whole" | "follow" })
          }
        >
          <option value="whole">Whole pitch</option>
          <option value="follow">Follow ball</option>
        </select>
      </label>
      <label>
        Commentary
        <select
          value={preferences.filter}
          onChange={(event) =>
            update({ filter: event.target.value as PresentationPreferences["filter"] })
          }
        >
          <option value="all">All</option>
          <option value="promising">Promising+</option>
          <option value="major">Major+</option>
          <option value="critical">Critical</option>
        </select>
      </label>
      <label>
        Players
        <select
          value={preferences.playerStyle}
          onChange={(event) =>
            update({ playerStyle: event.target.value as "retro" | "classic" })
          }
        >
          <option value="retro">Pixel</option>
          <option value="classic">Classic</option>
        </select>
      </label>
      {(
        ["textOnly", "effects", "crowd", "music", "largeText"] as const
      ).map((key) => (
        <button
          aria-pressed={preferences[key]}
          key={key}
          onClick={() => toggle(key)}
        >
          {key.replace(/([A-Z])/g, " $1")} {preferences[key] ? "on" : "off"}
        </button>
      ))}
      <button
        aria-pressed={preferences.reducedMotion}
        onClick={() => update({ reducedMotion: !preferences.reducedMotion })}
      >
        Reduced motion {preferences.reducedMotion ? "on" : "off"}
      </button>
    </details>
  );
}
