import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixture from "./fixtures/native-fourth-friendly-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";
const mode =
  new URLSearchParams(window.location.search).get("mode") ?? "normal";
const calls: Record<string, unknown>[] = [];
const models = fixture.models as Record<string, unknown>;
const stage = mode === "compact" ? fixture.stages["13"] : fixture.stages["12"];
let pendingMatch = mode === "compact";
const base = (phase: string) => ({
  accountID: fixture.accountID,
  epoch: 3,
  careerID: fixture.careerID,
  phase,
  reason: null,
  canCheckReceipt: phase === "unknown",
  canContinue: false,
  canResume: phase === "confirmed",
});
Object.assign(window, {
  __fourthFriendlyCalls: calls,
  gafferNative: {
    version: 1,
    async request(message: Record<string, unknown>) {
      calls.push(message);
      if (message.action === "careerOfferReviewStatus") return {
        accountID: message.accountID, epoch: message.epoch, careerID: message.careerID,
        phase: "empty", reason: null, canCheckReceipt: false, canContinue: false, canResume: false,
      };
      switch (message.action) {
        case "status":
          return {
            account: {
              id: fixture.accountID,
              email: null,
              role: "player",
              account_state: "active",
            },
            epoch: 3,
            uncertainAuthentication: false,
            domainWritesEnabled: false,
          };
        case "careerLoadStatus":
          return { ...base("consumed"), canResume: true };
        case "resumeCareerWithoutCharge":
          return {
            ...base("consumed"),
            canResume: true,
            career: { id: 1, version: stage.career.version },
          };
        case "careerDecisionStatus":
          return base("empty");
        case "careerWeeklyStatus":
          return base(
            mode === "compact" ? (pendingMatch ? "empty" : "due") : "confirmed",
          );
        case "careerMatchStatus":
          return base(
            mode === "compact"
              ? pendingMatch
                ? "unknown"
                : "confirmed"
              : "empty",
          );
        case "resumeWeeklyWithoutSubmission":
          return { ...base("confirmed"), result: fixture.priorWeekly };
        case "checkMatchReceipt":
          return {
            ...base("unknown"),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        case "confirmMatchReceipt":
          pendingMatch = false;
          return base("confirmed");
        case "resumeMatchWithoutSubmission":
          if (pendingMatch || mode !== "compact")
            throw new Error("unacknowledged standalone result");
          return { ...base("confirmed"), result: fixture.compact };
        case "read": {
          const path = String(message.path);
          let data: unknown;
          if (path === "/careers") data = { careers: [stage.career] };
          else if (path === "/careers/1") data = { career: stage.career };
          else if (path === "/me/credits") data = stage.credits;
          else if (path === "/career-setup")
            data = { countries: [], leagues: [] };
          else if (path === "/commerce/catalogue")
            data = { enabled: false, products: [], terms: {} };
          else {
            const tail = path.split("/").at(-1),
              key = tail === "living-career" ? "living" : tail;
            const projections = stage.projections as Record<string, string>;
            if (key && projections[key]) data = models[projections[key]];
          }
          if (
            ["explicit-false", "corrupt-true"].includes(mode) &&
            path.endsWith("/economy")
          ) {
            const copy = structuredClone(data) as {
              incoming_offers: { reviewed?: unknown }[];
            };
            copy.incoming_offers.forEach((o) => {
              o.reviewed = mode === "explicit-false" ? false : "true";
            });
            data = copy;
          }
          return {
            epoch: 3,
            status: data ? 200 : 503,
            body: JSON.stringify(
              data
                ? { data }
                : { error: { message: "Fixture read unavailable" } },
            ),
          };
        }
        // Deliberately no beginFourth or review operation: current real offers cannot authorize either.
        default:
          throw new Error("unsupported fourth preparation action");
      }
    },
  },
});
createRoot(document.getElementById("root")!).render(<NativeApp />);
