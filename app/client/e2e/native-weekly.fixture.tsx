import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixture from "./fixtures/native-weekly-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";
const mode =
  new URLSearchParams(window.location.search).get("mode") ?? "normal";
const calls: Record<string, unknown>[] = [];
Object.assign(window, { __nativeWeeklyCalls: calls });
let epoch = 3;
let settled = mode === "restored";
let phase =
  mode === "restored"
    ? "confirmed"
    : mode === "restored-unknown"
      ? "unknown"
      : mode === "due"
        ? "due"
        : "empty";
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
const matchStatus = () => ({
  accountID: fixture.accountID,
  epoch: 3,
  careerID: 1,
  phase: "confirmed",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: true,
});
// Presentation-only cursor: the actual native due source is independently mocked, never inferred from this key.
window.sessionStorage.setItem(
  "gaffer-playback-1-1-1",
  String(fixture.match.timeline.length - 1),
);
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
          return { ...matchStatus(), phase: "consumed" };
        case "resumeCareerWithoutCharge":
          return {
            ...matchStatus(),
            phase: "consumed",
            career: { id: 1, version: settled ? 3 : 2 },
          };
        case "careerWeeklyStatus":
          return common();
        case "careerMatchStatus":
          return matchStatus();
        case "resumeMatchWithoutSubmission":
          phase = "due";
          return {
            ...matchStatus(),
            result: {
              presentation: "full",
              resultingVersion: 2,
              match: fixture.match,
            },
          };
        case "beginWeeklyAccounts": {
          if (phase !== "due" || message.expected_version !== 2)
            throw new Error("wrong financial source/version");
          settled = true;
          phase = ["unknown", "receiptfail"].includes(mode)
            ? "unknown"
            : "confirmed";
          if (mode === "epoch") epoch = 4;
          if (mode === "view") window.location.hash = "/career/1/squad";
          return common();
        }
        case "checkWeeklyAccountsReceipt": {
          if (mode === "receiptfail") throw new Error("receipt_unavailable");
          return {
            ...common(),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        }
        case "confirmWeeklyAccounts":
          phase = "confirmed";
          return common();
        case "resumeWeeklyWithoutSubmission": {
          if (phase !== "confirmed") throw new Error("not acknowledged");
          return { ...common(), result: fixture.result };
        }
        case "read": {
          const path = message.path as string;
          const reads = (settled ? fixture.after : fixture.before) as Record<
            string,
            unknown
          >;
          let data: unknown = reads[path];
          if (path === "/career-setup") data = { countries: [], leagues: [] };
          if (path === "/commerce/catalogue")
            data = { enabled: false, products: [], terms: {} };
          if (settled && mode === "freefail" && path === "/careers/1/economy")
            data = undefined;
          if (settled && mode === "versionrace" && path === "/careers/1")
            data = {
              career: { ...fixture.after["/careers/1"].career, version: 4 },
            };
          return {
            epoch,
            status: data ? 200 : 503,
            body: JSON.stringify(
              data
                ? { data }
                : {
                    error: {
                      message:
                        "Free weekly reads unavailable. Resume saved weekly accounts for free.",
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
