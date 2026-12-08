import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixture from "./fixtures/native-third-friendly-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";
const mode =
  new URLSearchParams(window.location.search).get("mode") ?? "normal";
const calls: Record<string, unknown>[] = [];
const models = fixture.models as Record<string, unknown>;
const stages = fixture.stages as Record<
  string,
  {
    career: (typeof fixture.stages)["10"]["career"];
    credits: unknown;
    projections: Record<string, string>;
  }
>;
let stage =
  mode === "restore12"
    ? "12"
    : ["compact", "pending-third"].includes(mode)
      ? "11"
      : "10";
let pendingMatch = ["compact", "pending-third"].includes(mode);
let epoch = 3;
let admissionHeld = false;
const overlaps: string[] = [];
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
const decisionStatus = () =>
  base(
    (mode === "pending-third" && pendingMatch) || stage === "10"
      ? "confirmed"
      : "empty",
  );
const weeklyStatus = () =>
  base(
    mode === "pending-third" && pendingMatch
      ? "confirmed"
      : pendingMatch
        ? "empty"
        : stage === "11"
          ? "due"
          : stage === "12"
            ? "confirmed"
            : "empty",
  );
const matchStatus = () =>
  base(pendingMatch ? "unknown" : stage === "11" ? "confirmed" : "empty");
window.localStorage.setItem(
  `native-${fixture.accountID}-3:gaffer-lineup-1`,
  JSON.stringify({ ...fixture.selection, mentality: "balanced" }),
);
window.localStorage.setItem(
  `native-${fixture.accountID}-3:gaffer-playback-mode`,
  "full",
);
// Advance presentation only; no submission or recovery authority comes from the cursor.
window.sessionStorage.setItem(
  "gaffer-playback-1-1-3",
  String(fixture.match.match.timeline.length - 1),
);
Object.assign(window, {
  __thirdFriendlyCalls: calls,
  __thirdStatusOverlaps: overlaps,
  gafferNative: {
    version: 1,
    async request(message: Record<string, unknown>) {
      calls.push(message);
      if (message.action === "careerOfferReviewStatus") return {
        accountID: message.accountID, epoch: message.epoch, careerID: message.careerID,
        phase: "empty", reason: null, canCheckReceipt: false, canContinue: false, canResume: false,
      };
      if (
        [
          "careerDecisionStatus",
          "careerWeeklyStatus",
          "careerMatchStatus",
        ].includes(String(message.action))
      ) {
        if (admissionHeld) {
          overlaps.push(String(message.action));
          throw new Error("journal_busy");
        }
        admissionHeld = true;
        try {
          await new Promise<void>((resolve) => setTimeout(resolve, 10));
          return message.action === "careerDecisionStatus"
            ? decisionStatus()
            : message.action === "careerWeeklyStatus"
              ? weeklyStatus()
              : matchStatus();
        } finally {
          admissionHeld = false;
        }
      }
      switch (message.action) {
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
          return { ...base("consumed"), canResume: true };
        case "resumeCareerWithoutCharge":
          return {
            ...base("consumed"),
            canResume: true,
            career: { id: fixture.careerID, version: Number(stage) },
          };
        case "resumeDecisionWithoutSubmission":
          if (stage !== "10" || pendingMatch)
            throw new Error("historical decision is not current");
          return { ...base("confirmed"), result: fixture.priorDecision };
        case "beginThirdFriendly":
          if (stage !== "10" || pendingMatch || message.expected_version !== 10)
            throw new Error("wrong third predecessor");
          if (
            [
              "fixture_index",
              "operation_id",
              "source_match_operation_id",
              "url",
            ].some((key) => key in message)
          )
            throw new Error("caller identity forbidden");
          stage = "11";
          pendingMatch = ["unknown", "receiptfail"].includes(mode);
          if (mode === "epoch") epoch = 4;
          return base(pendingMatch ? "unknown" : "confirmed");
        case "checkMatchReceipt":
          if (mode === "receiptfail") throw new Error("receipt_unavailable");
          return {
            ...base("unknown"),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        case "confirmMatchReceipt":
          pendingMatch = false;
          return base("confirmed");
        case "resumeMatchWithoutSubmission":
          if (pendingMatch || stage !== "11")
            throw new Error("unacknowledged match");
          return {
            ...base("confirmed"),
            result:
              mode === "compact" || mode === "pending-third"
                ? fixture.compact
                : fixture.match,
          };
        case "beginWeeklyAccounts":
          if (stage !== "11" || pendingMatch || message.expected_version !== 11)
            throw new Error("wrong weekly source/version");
          stage = "12";
          return base("confirmed");
        case "resumeWeeklyWithoutSubmission":
          if (stage !== "12") throw new Error("wrong weekly source");
          return { ...base("confirmed"), result: fixture.weekly };
        case "read": {
          const path = String(message.path),
            current = stages[stage];
          let data: unknown;
          if (path === "/careers") data = { careers: [current.career] };
          else if (path === "/careers/1")
            data = {
              career: {
                ...current.career,
                version:
                  mode === "versionrace" && stage === "11"
                    ? 99
                    : current.career.version,
              },
            };
          else if (path === "/me/credits") data = current.credits;
          else if (path === "/career-setup")
            data = { countries: [], leagues: [] };
          else if (path === "/commerce/catalogue")
            data = { enabled: false, products: [], terms: {} };
          else {
            const tail = path.split("/").at(-1),
              key = tail === "living-career" ? "living" : tail;
            if (key && current.projections[key])
              data = models[current.projections[key]];
          }
          if (
            mode === "mixed-pair" &&
            stage === "10" &&
            path.endsWith("/fixtures")
          ) {
            const copy = structuredClone(data) as {
              fixtures: { fixture_index: number; round: number }[];
            };
            copy.fixtures.find((f) => f.fixture_index === -2)!.round = 2;
            data = copy;
          }
          if (
            mode === "freefail" &&
            stage === "11" &&
            path.endsWith("/economy")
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
                        "Free third-friendly reads unavailable. Resume saved match for free.",
                    },
                  },
            ),
          };
        }
        default:
          throw new Error("unsupported third fixture action");
      }
    },
  },
});
createRoot(document.getElementById("root")!).render(<NativeApp />);
