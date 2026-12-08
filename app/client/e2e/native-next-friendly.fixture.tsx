import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixture from "./fixtures/native-next-friendly-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";
const mode =
  new URLSearchParams(window.location.search).get("mode") ?? "normal";
const calls: Record<string, unknown>[] = [];
let statusAdmissionHeld = false;
const statusOverlaps: string[] = [];
Object.assign(window, { __statusOverlaps: statusOverlaps });
Object.assign(window, { __nextFriendlyCalls: calls });
const stages = fixture.stages as Record<
  string,
  {
    career: (typeof fixture.stages)["7"]["career"];
    credits: unknown;
    projections: Record<string, string>;
  }
>;
const models = fixture.models as Record<string, unknown>;
let stage =
  mode === "restore9"
    ? "9"
    : mode === "restore10"
      ? "10"
      : ["pending-next", "compact"].includes(mode)
        ? "8"
        : "7";
let pendingMatch = ["pending-next", "compact"].includes(mode);
let pendingWeekly = false,
  pendingDecision = false;
let epoch = 3;
let matchResumed = false,
  statusDeferred = false;
let decisionResumeCount = 0;
let releaseStatus: (() => void) | undefined,
  releaseResume: (() => void) | undefined;
const base = (phase: string) => ({
  accountID: fixture.accountID,
  epoch: 3,
  careerID: 1,
  phase,
  reason: null,
  canCheckReceipt: phase === "unknown",
  canContinue: false,
  canResume: phase === "confirmed",
});
function decisionStatus() {
  if (mode === "pending-next" && pendingMatch) return base("confirmed"); // Historical7 must never mask pending match8.
  if (pendingMatch || pendingWeekly) return base("empty");
  if (pendingDecision) return base("unknown");
  return base(
    stage === "7" || stage === "10"
      ? "confirmed"
      : stage === "9"
        ? "due"
        : "empty",
  );
}
function weeklyStatus() {
  if (mode === "pending-next" && pendingMatch) return base("confirmed"); // Historical4 stays recorded, not current authority.
  if (pendingMatch || pendingDecision) return base("empty");
  if (pendingWeekly) return base("unknown");
  return base(stage === "8" ? "due" : stage === "9" ? "confirmed" : "empty");
}
const matchStatus = () =>
  base(pendingMatch ? "unknown" : stage === "8" ? "confirmed" : "empty");
window.localStorage.setItem(
  `native-${fixture.accountID}-3:gaffer-lineup-1`,
  JSON.stringify({ ...fixture.selection, mentality: "balanced" }),
);
window.localStorage.setItem(
  `native-${fixture.accountID}-3:gaffer-playback-mode`,
  "full",
);
window.sessionStorage.setItem(
  "gaffer-playback-1-1-2",
  String(fixture.match.match.timeline.length - 1),
);
Object.assign(window, {
  __releaseNextStatus: () => releaseStatus?.(),
  __releaseNextResume: () => releaseResume?.(),
  gafferNative: {
    version: 1,
    async request(message: Record<string, unknown>) {
      calls.push(message);
      if (message.action === "careerOfferReviewStatus") return {
        accountID: message.accountID, epoch: message.epoch, careerID: message.careerID,
        phase: "empty", reason: null, canCheckReceipt: false, canContinue: false, canResume: false,
      };
      if (mode === "shared-status-admission" && ["careerDecisionStatus", "careerWeeklyStatus", "careerMatchStatus"].includes(String(message.action))) {
        // Model the native actors' shared nonblocking journal admission, not independent mock locks.
        if (statusAdmissionHeld) {
          statusOverlaps.push(String(message.action));
          throw new Error("journal_busy");
        }
        statusAdmissionHeld = true;
        try {
          await new Promise<void>((resolve) => setTimeout(resolve, 25));
          return message.action === "careerDecisionStatus" ? decisionStatus() : message.action === "careerWeeklyStatus" ? weeklyStatus() : matchStatus();
        } finally {
          statusAdmissionHeld = false;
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
            career: { id: 1, version: Number(stage) },
          };
        case "careerDecisionStatus":
          return decisionStatus();
        case "careerWeeklyStatus": {
          if (
            ["late-status-view", "late-status-epoch"].includes(mode) &&
            matchResumed &&
            !statusDeferred
          ) {
            statusDeferred = true;
            Object.assign(window, { __nextStatusDeferred: true });
            await new Promise<void>((resolve) => {
              releaseStatus = resolve;
            });
            Object.assign(window, { __nextStatusReleased: true });
            if (mode === "late-status-epoch") epoch = 4;
          }
          return weeklyStatus();
        }
        case "careerMatchStatus":
          return matchStatus();
        case "beginNextFriendly": {
          if (stage !== "7" || pendingMatch || message.expected_version !== 7)
            throw new Error("blocked next intent");
          if ("fixture_index" in message || "operation_id" in message)
            throw new Error("caller identity forbidden");
          stage = "8";
          pendingMatch = mode === "unknown" || mode === "receiptfail";
          if (mode === "epoch") epoch = 4;
          return base(pendingMatch ? "unknown" : "confirmed");
        }
        case "checkMatchReceipt": {
          if (mode === "receiptfail") throw new Error("receipt_unavailable");
          return {
            ...base("unknown"),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        }
        case "confirmMatchReceipt":
          pendingMatch = false;
          return base("confirmed");
        case "resumeMatchWithoutSubmission": {
          if (pendingMatch || stage !== "8")
            throw new Error("unacknowledged match");
          matchResumed = true;
          return {
            ...base("confirmed"),
            result: mode === "compact" ? fixture.compact : fixture.match,
          };
        }
        case "beginWeeklyAccounts": {
          if (stage !== "8" || pendingMatch || message.expected_version !== 8)
            throw new Error("wrong weekly source/version");
          stage = "9";
          return base("confirmed");
        }
        case "resumeWeeklyWithoutSubmission": {
          if (stage !== "9" || pendingWeekly)
            throw new Error("wrong weekly source");
          return { ...base("confirmed"), result: fixture.weekly };
        }
        case "beginClubDecision": {
          if (
            stage !== "9" ||
            message.expected_version !== 9 ||
            message.decisionAction !== "sign-trialist" ||
            message.trialist_key !== fixture.decision.decision.trialist_key
          )
            throw new Error("wrong explicit academy choice");
          stage = "10";
          return base("confirmed");
        }
        case "resumeDecisionWithoutSubmission": {
          if (
            pendingMatch ||
            pendingWeekly ||
            pendingDecision ||
            !["7", "10"].includes(stage)
          )
            throw new Error("historical decision is not current");
          decisionResumeCount += 1;
          if (mode === "resume-aba" && decisionResumeCount === 2) {
            Object.assign(window, { __nextResumeDeferred: true });
            await new Promise<void>((resolve) => {
              releaseResume = resolve;
            });
            Object.assign(window, { __nextResumeReleased: true });
          }
          let result: unknown =
            stage === "7" ? fixture.firstDecision : fixture.decision;
          if (
            stage === "7" &&
            ["youth-expired", "queue-mismatch"].includes(mode)
          )
            result = {
              ...fixture.firstDecision,
              decision: {
                ...fixture.firstDecision.decision,
                expired_contract_count: mode === "youth-expired" ? 1 : 2,
              },
            };
          return { ...base("confirmed"), result };
        }
        case "read": {
          const path = message.path as string,
            current = stages[stage];
          let data: unknown;
          if (path === "/careers") data = { careers: [current.career] };
          else if (path === "/careers/1")
            data = {
              career: {
                ...current.career,
                version:
                  mode === "versionrace" && stage === "8"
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
            ["youth-expired", "queue-mismatch"].includes(mode) &&
            stage === "7" &&
            path.endsWith("/economy")
          ) {
            const copy = structuredClone(data) as {
              squad_contracts: {
                age: number;
                contract: { games_remaining: number; expires_tick: number };
                renewal: { expired: boolean };
              }[];
            };
            copy.squad_contracts[0].age = 17;
            copy.squad_contracts[0].contract.games_remaining = 0;
            copy.squad_contracts[0].contract.expires_tick = 1;
            copy.squad_contracts[0].renewal.expired = false;
            data = copy;
          }
          if (
            mode === "stale-news" &&
            stage === "7" &&
            path.endsWith("/living-career")
          ) {
            const copy = structuredClone(data) as {
              youth: { pending_review_count: number };
            };
            copy.youth.pending_review_count = 99;
            data = copy;
          }
          if (
            mode === "mixed-pair" &&
            stage === "7" &&
            path.endsWith("/fixtures")
          ) {
            const copy = structuredClone(data) as {
              fixtures: { fixture_index: number; round: number }[];
            };
            copy.fixtures.find((f) => f.fixture_index === -3)!.round = 1;
            data = copy;
          }
          if (mode === "freefail" && stage === "8" && path.endsWith("/economy"))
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
                        "Free next-friendly reads unavailable. Resume saved match for free.",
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
