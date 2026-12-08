import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixtureData from "./fixtures/native-match-public.json";
import navigation from "./fixtures/native-navigation-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";

const mode = new URLSearchParams(window.location.search).get("mode") ?? "full";
const calls: Record<string, unknown>[] = [];
Object.assign(window, { __nativeMatchCalls: calls });
let epoch = 3;
let committed = ["restored", "restored-unknown"].includes(mode);
let phase =
  mode === "restored-unknown" ? "unknown" : committed ? "confirmed" : "empty";
const { report: match, summary } = fixtureData;
const accountID =
  mode === "navigation" ? navigation.accountID : fixtureData.accountID;
if (mode !== "navigation")
  window.localStorage.setItem(
    `native-${accountID}-3:gaffer-lineup-1`,
    JSON.stringify({ ...fixtureData.selection, mentality: "balanced" }),
  );
window.localStorage.setItem(
  `native-${accountID}-3:gaffer-playback-mode`,
  "full",
);
const common = () => ({
  accountID,
  epoch: 3,
  careerID: 1,
  phase,
  reason: null,
  canCheckReceipt: phase === "unknown",
  canContinue: false,
  canResume: phase === "confirmed",
});
const loadStatus = () => ({
  accountID,
  epoch: 3,
  careerID: 1,
  phase: "consumed",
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
              id: accountID,
              email: null,
              role: "player",
              account_state: "active",
            },
            epoch,
            uncertainAuthentication: false,
            domainWritesEnabled: false,
          };
        case "careerLoadStatus":
          return loadStatus();
        case "resumeCareerWithoutCharge":
          return {
            ...loadStatus(),
            career: {
              id: 1,
              version: mode === "navigation" ? 2 : committed ? 2 : 1,
            },
          };
        case "careerMatchStatus":
          return common();
        case "beginFirstFriendly": {
          if (phase !== "empty") throw new Error("existing match");
          committed = mode !== "navigation";
          phase = ["unknown", "receiptfail", "compact", "navigation"].includes(
            mode,
          )
            ? "unknown"
            : "confirmed";
          if (mode === "epoch") epoch = 4;
          if (mode === "view") window.location.hash = "/career/1/squad";
          return common();
        }
        case "checkMatchReceipt": {
          if (mode === "receiptfail") throw new Error("receipt_unavailable");
          return {
            ...common(),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        }
        case "confirmMatchReceipt":
          phase = "confirmed";
          return common();
        case "resumeMatchWithoutSubmission": {
          if (phase !== "confirmed") throw new Error("not confirmed");
          const result =
            mode === "compact" || mode === "restored"
              ? { presentation: "compact", resultingVersion: 2, summary }
              : { presentation: "full", resultingVersion: 2, match };
          return { ...common(), result };
        }
        case "read": {
          const path = message.path as string;
          const reads = (
            mode === "navigation"
              ? navigation.before
              : committed
                ? fixtureData.after
                : fixtureData.before
          ) as Record<string, unknown>;
          let data: unknown = reads[path];
          if (path === "/commerce/catalogue")
            data = { enabled: false, products: [], terms: {} };
          if (path === "/career-setup") data = { countries: [], leagues: [] };
          if (path === "/careers/1" && mode === "versionrace" && committed)
            data = {
              career: { ...fixtureData.after["/careers/1"].career, version: 3 },
            };
          if (
            committed &&
            mode === "freefail" &&
            path === "/careers/1/football/squad"
          )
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
                        "Free match reads unavailable. Resume saved match for free.",
                    },
                  },
            ),
          };
        }
        default:
          throw new Error("unsupported fixture operation");
      }
    },
  },
});
createRoot(document.getElementById("root")!).render(<NativeApp />);
