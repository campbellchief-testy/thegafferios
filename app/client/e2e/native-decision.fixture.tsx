import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixture from "./fixtures/native-decision-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";
const mode =
  new URLSearchParams(window.location.search).get("mode") ?? "normal";
const calls: Record<string, unknown>[] = [];
Object.assign(window, { __nativeDecisionCalls: calls });
let stage = mode === "restored5" ? "5" : mode === "restored7" ? "7" : "4";
let epoch = 3;
let phase = stage === "4" ? "due" : "confirmed";
const stages = fixture.stages as Record<
  string,
  {
    career: (typeof fixture.stages)["4"]["career"];
    projections: Record<string, string>;
    credits: unknown;
    result: unknown;
  }
>;
const models = fixture.models as Record<string, unknown>;
const common = () => ({
  accountID: fixture.accountID,
  epoch: 3,
  careerID: 1,
  phase,
  reason: null,
  canCheckReceipt: phase === "unknown",
  canContinue: false,
  canResume: phase === "confirmed",
});
const weeklyStatus = () => ({
  accountID: fixture.accountID,
  epoch: 3,
  careerID: 1,
  phase: "confirmed",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: true,
});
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
        case "status":
          return {
            account: {
              id: fixture.accountID,
              email: null,
              role: "player",
              account_state: "active",
            },
            epoch,
            uncertainAuthentication: false,
            domainWritesEnabled: false,
          };
        case "careerLoadStatus":
          return { ...weeklyStatus(), phase: "consumed" };
        case "careerWeeklyStatus":
          return weeklyStatus();
        case "resumeWeeklyWithoutSubmission":
          return { ...weeklyStatus(), result: fixture.stages["4"].result };
        case "careerDecisionStatus":
          return common();
        case "beginClubDecision": {
          if (phase === "unknown") throw new Error("pending decision");
          if (message.expected_version !== Number(stage))
            throw new Error("wrong version");
          if (
            stage === "4" &&
            message.decisionAction === "renew" &&
            message.player_key ===
              fixture.stages["5"].result.decision.player_key
          )
            stage = "5";
          else if (
            stage === "5" &&
            message.decisionAction === "renew" &&
            message.weekly_wage_minor_units ===
              fixture.stages["6"].result.decision.contract_outcome!
                .agreed_weekly_wage_minor_units &&
            message.signing_fee_minor_units ===
              -fixture.stages["6"].result.decision.ledger_entries[0]
                .amount_minor_units &&
            message.years === 3
          )
            stage = "6";
          else if (
            stage === "6" &&
            message.decisionAction === "retain-trialist" &&
            message.trialist_key ===
              fixture.stages["7"].result.decision.trialist_key
          )
            stage = "7";
          else throw new Error("unexpected explicit target/terms");
          phase = ["unknown", "receiptfail"].includes(mode)
            ? "unknown"
            : "confirmed";
          if (mode === "epoch") epoch = 4;
          if (mode === "view") window.location.hash = "/career/1/squad";
          return common();
        }
        case "checkClubDecisionReceipt": {
          if (mode === "receiptfail") throw new Error("receipt_unavailable");
          return {
            ...common(),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        }
        case "confirmClubDecision":
          phase = "confirmed";
          return common();
        case "resumeDecisionWithoutSubmission": {
          if (phase !== "confirmed" || stage === "4")
            throw new Error("unacknowledged decision");
          return { ...common(), result: stages[stage].result };
        }
        case "read": {
          const path = message.path as string;
          const dataStage = stages[stage];
          let data: unknown;
          if (path === "/careers") data = { careers: [dataStage.career] };
          else if (path === "/careers/1")
            data = {
              career: {
                ...dataStage.career,
                version:
                  mode === "versionrace" && stage !== "4"
                    ? 99
                    : dataStage.career.version,
              },
            };
          else if (path === "/me/credits") data = dataStage.credits;
          else if (path === "/career-setup")
            data = { countries: [], leagues: [] };
          else if (path === "/commerce/catalogue")
            data = { enabled: false, products: [], terms: {} };
          else {
            const route = path.split("/").at(-1);
            const key = route === "living-career" ? "living" : route;
            if (key && dataStage.projections[key])
              data = models[dataStage.projections[key]];
          }
          if (mode === "freefail" && stage !== "4" && path.endsWith("/economy"))
            data = undefined;
          return {
            epoch,
            status: data ? 200 : 503,
            body: JSON.stringify(
              data
                ? { data }
                : {
                    error: {
                      message:
                        "Free decision reads unavailable. Resume saved decision for free.",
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
