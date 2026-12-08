import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";

const calls: Record<string, unknown>[] = [];
Object.assign(window, { __nativeLoadCalls: calls });
let load = {
  accountID: 1,
  epoch: 3,
  careerID: null as number | null,
  phase: "empty",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: false,
};
const career = {
  id: 7,
  version: 4,
  name: "Native fixture career",
  club_name: "Fixture FC",
  season: 1,
  game_week: 1,
  last_saved_at: null,
  recovery_status: "healthy",
  manual_saves: [],
};
const query = new URLSearchParams(window.location.search);
let epoch = 3;
if (query.has("confirmed"))
  load = { ...load, careerID: 7, phase: "consumed", canResume: true };
const reads: Record<string, unknown> = {
  "/careers": { careers: [career] },
  "/careers/7": { career },
  "/me/credits": {
    balance: load.phase === "empty" ? 500 : 499,
    unlimited: false,
  },
  "/commerce/catalogue": { enabled: false, products: [], terms: {} },
  "/career-setup": { countries: [], leagues: [] },
};
Object.assign(window, {
  gafferNative: {
    version: 1,
    async request(message: Record<string, unknown>) {
      calls.push(message);
      if (message.action === "careerOfferReviewStatus") return {
        accountID: message.accountID, epoch: message.epoch, careerID: message.careerID,
        phase: "empty", reason: null, canCheckReceipt: false, canContinue: false, canResume: false,
      };
      switch (message.action) {
        case "careerMatchStatus":
          return {
            accountID: message.accountID,
            epoch: message.epoch,
            careerID: message.careerID,
            phase: "empty",
            reason: null,
            canCheckReceipt: false,
            canContinue: false,
            canResume: false,
          };
        case "careerDecisionStatus":
          return {
            accountID: message.accountID,
            epoch: message.epoch,
            careerID: message.careerID,
            phase: "empty",
            reason: null,
            canCheckReceipt: false,
            canContinue: false,
            canResume: false,
          };
        case "careerWeeklyStatus":
          return {
            accountID: message.accountID,
            epoch: message.epoch,
            careerID: message.careerID,
            phase: "empty",
            reason: null,
            canCheckReceipt: false,
            canContinue: false,
            canResume: false,
          };
        case "status":
          return {
            account: {
              id: 1,
              email: null,
              role: "player",
              account_state: "active",
            },
            epoch,
            uncertainAuthentication: false,
            domainWritesEnabled: false,
          };
        case "careerLoadStatus": {
          if (query.has("unsupported")) throw new Error("unsupported action");
          return load;
        }
        case "beginCareerLoad": {
          if (load.phase !== "empty")
            throw new Error("blocked existing intent");
          load = {
            ...load,
            careerID: 7,
            phase: "unknown",
            canCheckReceipt: true,
          };
          reads["/me/credits"] = { balance: 499, unlimited: false };
          if (query.has("normal") || query.has("stale-begin"))
            load = {
              ...load,
              phase: "confirmed",
              canCheckReceipt: false,
              canResume: true,
            };
          if (query.has("stale-begin")) epoch = 4;
          return load;
        }
        case "checkCareerLoadReceipt": {
          if (query.has("unresolved")) return load;
          return { ...load, canContinue: true, confirmationID: "A".repeat(43) };
        }
        case "confirmCareerLoad": {
          if (message.confirmationID !== "A".repeat(43))
            throw new Error("invalid confirmation");
          load = {
            ...load,
            phase: "confirmed",
            canCheckReceipt: false,
            canResume: true,
          };
          return load;
        }
        case "resumeCareerWithoutCharge": {
          if (!load.canResume) throw new Error("requires confirmation");
          return { ...load, career: { id: 7, version: 4 } };
        }
        case "read": {
          const path = message.path as string;
          const payload = reads[path];
          // Deliberate GET outage tests durable free retry; this fixture does not claim actual Office acceptance.
          return {
            epoch: 3,
            status: payload ? 200 : 503,
            body: JSON.stringify(
              payload
                ? { data: payload }
                : {
                    error: {
                      message:
                        "Career reads unavailable. Resume saved career again for free.",
                    },
                  },
            ),
          };
        }
        default:
          throw new Error("unsupported fixture action");
      }
    },
  },
});
createRoot(document.getElementById("root")!).render(<NativeApp />);
