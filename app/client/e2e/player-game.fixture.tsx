import { useState } from "react";
import { createRoot } from "react-dom/client";
import App from "../src/App";
import { UserManual } from "../src/game/PlayerGame";
import type { PlayerGamePlatform } from "../src/platform/playerGamePlatform";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";

declare global {
  interface Window {
    __playerFixtureCalls: { path: string; method: string }[];
  }
}
window.__playerFixtureCalls = [];
if (new URLSearchParams(window.location.search).has("payment-return")) {
  window.history.replaceState(
    null,
    "",
    "/payment/stripe/return?order_id=101#/store",
  );
}
const reads: Record<string, unknown> = {
  "/careers": {
    careers: [
      {
        id: 1,
        name: "API fixture career",
        club_name: "Fixture FC",
        season: 1,
        game_week: 1,
        version: 3,
        last_saved_at: null,
        recovery_status: "healthy",
        manual_saves: [],
      },
    ],
  },
  "/me/credits": { balance: 50, unlimited: false },
  "/commerce/catalogue": {
    enabled: true,
    provider: "stripe",
    products: [
      {
        key: "credits-50",
        name: "50 load game credits",
        kind: "credits",
        price_minor: 199,
        currency: "GBP",
        quantity: 50,
      },
    ],
    terms: {
      price_display: "Web reference terms",
      refunds: "Web reference terms",
    },
  },
  "/career-setup": {
    countries: [
      { code: "ENG", name: "England", playable: true },
      { code: "EUR", name: "Europe", playable: true },
    ],
    leagues: [
      {
        name: "Premier League",
        country: "England",
        clubs: [{ name: "Fixture FC", reputation: "National" }],
      },
      {
        name: "Euro Super League",
        country: "Europe",
        clubs: [{ name: "Fixture Europe", reputation: "Continental" }],
      },
    ],
  },
};
// Deliberately raw injection: PlayerGame itself must enforce the read-only policy, not trust this test provider.
const platform: PlayerGamePlatform = {
  connection: "read-only",
  async request<T>(path: string, init?: RequestInit) {
    const method = init?.method?.toUpperCase() ?? "GET";
    window.__playerFixtureCalls.push({ path, method });
    if (method !== "GET" || !(path in reads))
      throw new Error(`Unexpected fixture request: ${method} ${path}`);
    return { data: reads[path] as T };
  },
};
function FixtureHarness() {
  const [manual, setManual] = useState(false);
  return (
    <>
      <header className="connection-notice">
        <p>
          API fixture test · no real account, session or server transaction is
          verified.
        </p>
        <button
          onClick={() => {
            setManual(false);
            window.location.hash = "";
          }}
        >
          Fixture save room
        </button>
        <button
          onClick={() => {
            setManual(false);
            window.location.hash = "/store";
          }}
        >
          Fixture store
        </button>
        <button onClick={() => setManual(true)}>Fixture manual</button>
      </header>
      {manual ? (
        <main className="retro-app">
          <UserManual />
        </main>
      ) : (
        <App platform={platform} />
      )}
    </>
  );
}
createRoot(document.getElementById("root")!).render(<FixtureHarness />);
