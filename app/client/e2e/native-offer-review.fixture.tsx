import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import fixture from "./fixtures/native-offer-review-public.json";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";
const mode =
  new URLSearchParams(window.location.search).get("mode") ?? "normal";
const calls: Record<string, unknown>[] = [],
  overlaps: string[] = [];
const models = fixture.models as Record<string, unknown>;
const stages = fixture.stages as Record<
  string,
  {
    career: (typeof fixture.stages)["12"]["career"];
    credits: unknown;
    projections: Record<string, string>;
  }
>;
let stage = ["pending-review", "restore-review"].includes(mode)
  ? "13"
  : mode === "restore15"
    ? "15"
    : mode === "compact"
      ? "14"
      : "12";
let pendingReview = mode === "pending-review",
  pendingMatch = mode === "compact",
  epoch = 3;
let admissionHeld = false,
  reviewResumed = false,
  deferred = false,
  checkCount = 0;
let release: (() => void) | undefined;
const base = (phase: string, reason: string | null = null) => ({
  accountID: fixture.accountID,
  epoch: 3,
  careerID: 1,
  phase,
  reason,
  canCheckReceipt: phase === "unknown",
  canContinue: false,
  canResume: phase === "confirmed",
});
const reviewStatus = () =>
  pendingMatch
    ? base("empty")
    : pendingReview
      ? base("unknown", "offer_review_check_saved_outcome")
      : stage === "13"
        ? base("confirmed")
        : stage === "12" || stage === "15"
          ? ["oversize", "corrupt-flags", "zero"].includes(mode)
            ? base("unavailable", "offer_review_batch_unavailable")
            : base("due")
          : base("unavailable", "offer_review_batch_unavailable");
const decisionStatus = () =>
  base(mode === "pending-review" ? "confirmed" : "empty"); // Stress pending-any-family over historical completions.
const weeklyStatus = () =>
  base(
    pendingMatch
      ? "empty"
      : pendingReview
        ? mode === "pending-review"
          ? "confirmed"
          : "empty"
        : stage === "12" || stage === "15"
          ? "confirmed"
          : stage === "14"
            ? "due"
            : "empty",
  );
const matchStatus = () =>
  base(pendingMatch ? "unknown" : stage === "14" ? "confirmed" : "empty");
window.localStorage.setItem(
  `native-${fixture.accountID}-3:gaffer-playback-mode`,
  "full",
);
window.sessionStorage.setItem(
  "gaffer-playback-1-1-4",
  String(fixture.match.match.timeline.length - 1),
);
Object.assign(window, {
  __offerReviewCalls: calls,
  __offerStatusOverlaps: overlaps,
  __releaseOfferReply: () => release?.(),
  gafferNative: {
    version: 1,
    async request(message: Record<string, unknown>) {
      calls.push(message);
      if (
        [
          "careerOfferReviewStatus",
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
          if (
            ["late-status-view", "late-status-epoch"].includes(mode) &&
            reviewResumed &&
            !deferred &&
            message.action === "careerOfferReviewStatus"
          ) {
            deferred = true;
            Object.assign(window, { __offerDeferred: true });
            await new Promise<void>((resolve) => {
              release = resolve;
            });
            if (mode === "late-status-epoch") epoch = 4;
            Object.assign(window, { __offerReleased: true });
          }
          return message.action === "careerOfferReviewStatus"
            ? reviewStatus()
            : message.action === "careerDecisionStatus"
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
            career: { id: 1, version: Number(stage) },
          };
        case "beginOfferReview": {
          if (
            stage !== "12" ||
            pendingReview ||
            message.expected_version !== 12
          )
            throw new Error("uncaptured or stale review generation");
          if (
            Object.keys(message).some(
              (key) =>
                ![
                  "action",
                  "accountID",
                  "epoch",
                  "careerID",
                  "expected_version",
                ].includes(key),
            )
          )
            throw new Error("caller selector forbidden");
          stage = "13";
          pendingReview = ["unknown", "receiptfail", "stale-confirm"].includes(
            mode,
          );
          if (mode === "late-begin-epoch") {
            Object.assign(window, { __offerDeferred: true });
            await new Promise<void>((resolve) => {
              release = resolve;
            });
            epoch = 4;
          }
          return reviewStatus();
        }
        case "checkOfferReviewReceipt":
          checkCount += 1;
          if (
            mode === "receiptfail" ||
            (mode === "stale-confirm" && checkCount > 1)
          )
            throw new Error("lookup_unavailable");
          return {
            ...base("unknown", "offer_review_receipt_ready"),
            canContinue: true,
            confirmationID: "A".repeat(43),
          };
        case "confirmOfferReview":
          pendingReview = false;
          return base("confirmed");
        case "resumeOfferReviewWithoutSubmission":
          if (pendingReview || stage !== "13")
            throw new Error("old review is not current");
          reviewResumed = true;
          if (mode === "resume-aba" && !deferred) {
            deferred = true;
            Object.assign(window, { __offerDeferred: true });
            await new Promise<void>((resolve) => {
              release = resolve;
            });
            Object.assign(window, { __offerReleased: true });
          }
          return { ...base("confirmed"), result: fixture.review };
        case "resumeWeeklyWithoutSubmission":
          if (!["12", "15"].includes(stage) || pendingReview || pendingMatch)
            throw new Error("old weekly is not current");
          return {
            ...base("confirmed"),
            result: stage === "12" ? fixture.priorWeekly : fixture.weekly,
          };
        case "beginFourthFriendly":
          if (
            stage !== "13" ||
            pendingReview ||
            message.expected_version !== 13
          )
            throw new Error("review acknowledgement required");
          if ("fixture_index" in message || "operation_id" in message)
            throw new Error("caller selector forbidden");
          stage = "14";
          return base("confirmed");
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
          if (stage !== "14" || pendingMatch)
            throw new Error("old match is not current");
          return {
            ...base("confirmed"),
            result: mode === "compact" ? fixture.compact : fixture.match,
          };
        case "beginWeeklyAccounts":
          if (stage !== "14" || message.expected_version !== 14)
            throw new Error("wrong current source");
          stage = "15";
          return base("confirmed");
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
                  mode === "versionrace" && stage === "13"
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
            stage === "12" &&
            path.endsWith("/economy") &&
            ["false-flags", "corrupt-flags", "oversize", "zero"].includes(mode)
          ) {
            const copy = structuredClone(data) as {
              incoming_offers: { offer_key: string; reviewed?: unknown }[];
            };
            if (mode === "zero") copy.incoming_offers = [];
            else if (mode === "oversize")
              copy.incoming_offers = Array.from({ length: 11 }, (_, i) => ({
                ...copy.incoming_offers[0],
                offer_key: `oversize-${i}`,
              }));
            else
              copy.incoming_offers.forEach((offer) => {
                offer.reviewed = mode === "false-flags" ? false : "true";
              });
            data = copy;
          }
          if (
            mode === "read-flags" &&
            stage === "13" &&
            path.endsWith("/economy")
          ) {
            const copy = structuredClone(data) as {
              incoming_offers: { reviewed?: boolean }[];
            };
            copy.incoming_offers[0].reviewed = false;
            data = copy;
          }
          if (
            mode === "freefail" &&
            stage === "13" &&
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
                        "Free offer review reads unavailable. Resume saved offer review again for free.",
                    },
                  },
            ),
          };
        }
        default:
          throw new Error("unsupported offer fixture action");
      }
    },
  },
});
createRoot(document.getElementById("root")!).render(<NativeApp />);
