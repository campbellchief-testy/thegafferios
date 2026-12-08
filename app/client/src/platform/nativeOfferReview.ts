import { ApiRequestError } from "../game/apiRequestError";
import type { NativeBridge, NativeStatus } from "./nativeReadSession";
export type OfferReview = {
  source_match_operation_id: string;
  weekly_operation_id: string;
  offer_keys: string[];
  reviewed_offers: {
    offer_key: string;
    selection_key: number;
    club_name: string;
    amount_minor_units: number;
    status: "pending";
    reviewed: true;
  }[];
  pending_offer_count: number;
  unreviewed_pending_offer_count: 0;
};
export type OfferReviewStatus = {
  accountID: number;
  epoch: number;
  careerID: number | null;
  phase: "empty" | "due" | "unknown" | "confirmed" | "unavailable";
  reason: string | null;
  canCheckReceipt: boolean;
  canContinue: boolean;
  canResume: boolean;
  confirmationID?: string;
};
export type OfferReviewResult = {
  resultingVersion: number;
  review: OfferReview;
};
export type NativeOfferReview = ReturnType<typeof createNativeOfferReview>;
const reasons = [
  "offer_review_receipt_ready",
  "offer_review_check_saved_outcome",
  "offer_review_other_command_pending",
  "offer_review_batch_unavailable",
  ...[
    "forbidden",
    "busy",
    "context_changed",
    "unresolved",
    "unavailable",
    "stale_confirmation",
    "version_changed",
    "batch_changed",
  ].map((code) => `offer_review_${code}`),
];
const integer = (x: unknown, min = 0): x is number =>
  Number.isSafeInteger(x) && (x as number) >= min;
const record = (x: unknown): x is Record<string, unknown> =>
  typeof x === "object" && x !== null && !Array.isArray(x);
const exact = (x: Record<string, unknown>, keys: string[]) =>
  Object.keys(x).length === keys.length &&
  Object.keys(x).every((key) => keys.includes(key));
const text = (x: unknown, limit: number): x is string =>
  typeof x === "string" &&
  x.length > 0 &&
  new TextEncoder().encode(x).length <= limit;
const uuid = (x: unknown) =>
  typeof x === "string" &&
  /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/.test(
    x,
  );
const key = (x: unknown): x is string =>
  typeof x === "string" && /^[A-Za-z0-9._-]{1,50}$/.test(x);
const malformed = () =>
  new ApiRequestError(
    502,
    "The saved offer review could not be verified. No review was resubmitted.",
  );
const changed = () =>
  new ApiRequestError(409, "The native account changed. Reopen the game.");
export function validateOfferReview(value: unknown): OfferReview {
  if (
    !record(value) ||
    !exact(value, [
      "source_match_operation_id",
      "weekly_operation_id",
      "offer_keys",
      "reviewed_offers",
      "pending_offer_count",
      "unreviewed_pending_offer_count",
    ]) ||
    !uuid(value.source_match_operation_id) ||
    !uuid(value.weekly_operation_id) ||
    !Array.isArray(value.offer_keys) ||
    value.offer_keys.length < 1 ||
    value.offer_keys.length > 10 ||
    !value.offer_keys.every(key) ||
    new Set(value.offer_keys).size !== value.offer_keys.length ||
    !Array.isArray(value.reviewed_offers) ||
    value.reviewed_offers.length !== value.offer_keys.length ||
    !integer(value.pending_offer_count, value.offer_keys.length) ||
    value.unreviewed_pending_offer_count !== 0
  )
    throw malformed();
  for (const [index, row] of value.reviewed_offers.entries()) {
    if (
      !record(row) ||
      !exact(row, [
        "offer_key",
        "selection_key",
        "club_name",
        "amount_minor_units",
        "status",
        "reviewed",
      ]) ||
      row.offer_key !== value.offer_keys[index] ||
      !integer(row.selection_key) ||
      !text(row.club_name, 4096) ||
      !integer(row.amount_minor_units, 1) ||
      row.status !== "pending" ||
      row.reviewed !== true
    )
      throw malformed();
  }
  return value as OfferReview;
}
export function createNativeOfferReview(
  bridge: NativeBridge,
  current: () => Promise<NativeStatus>,
  owner: NativeStatus,
) {
  if (
    !owner.account ||
    !integer(owner.account.id, 1) ||
    !integer(owner.epoch) ||
    owner.uncertainAuthentication
  )
    throw changed();
  const accountID = owner.account.id,
    epoch = owner.epoch;
  let pending = false;
  let confirmation: { careerID: number; id: string } | undefined;
  async function assertCurrent() {
    const now = await current();
    if (
      now.account?.id !== accountID ||
      now.epoch !== epoch ||
      now.uncertainAuthentication
    ) {
      confirmation = undefined;
      throw changed();
    }
  }
  async function action(
    action: string,
    careerID: number,
    extra: Record<string, unknown> = {},
  ) {
    if (!integer(careerID, 1)) throw malformed();
    if (pending)
      throw new ApiRequestError(409, "Wait for the offer review check.");
    pending = true;
    try {
      await assertCurrent();
      const raw = await bridge.request({
        action,
        accountID,
        epoch,
        careerID,
        ...extra,
      });
      await assertCurrent();
      if (!record(raw)) throw malformed();
      const keys = [
        "accountID",
        "epoch",
        "careerID",
        "phase",
        "reason",
        "canCheckReceipt",
        "canContinue",
        "canResume",
      ];
      if (action === "checkOfferReviewReceipt" && raw.canContinue === true)
        keys.push("confirmationID");
      if (action === "resumeOfferReviewWithoutSubmission") keys.push("result");
      if (
        !exact(raw, keys) ||
        raw.accountID !== accountID ||
        raw.epoch !== epoch ||
        (raw.careerID !== careerID &&
          !(raw.phase === "unavailable" && raw.careerID === null)) ||
        !["empty", "due", "unknown", "confirmed", "unavailable"].includes(
          String(raw.phase),
        ) ||
        !(
          raw.reason === null ||
          (typeof raw.reason === "string" && reasons.includes(raw.reason))
        ) ||
        typeof raw.canCheckReceipt !== "boolean" ||
        typeof raw.canContinue !== "boolean" ||
        typeof raw.canResume !== "boolean" ||
        raw.canCheckReceipt !== (raw.phase === "unknown") ||
        raw.canResume !== (raw.phase === "confirmed") ||
        (raw.canContinue &&
          (action !== "checkOfferReviewReceipt" ||
            raw.phase !== "unknown" ||
            typeof raw.confirmationID !== "string" ||
            !/^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$/.test(raw.confirmationID)))
      )
        throw malformed();
      const reply = raw as OfferReviewStatus & { result?: OfferReviewResult };
      if (action === "resumeOfferReviewWithoutSubmission") {
        if (
          raw.phase !== "confirmed" ||
          !record(raw.result) ||
          !exact(raw.result, ["resultingVersion", "review"]) ||
          !integer(raw.result.resultingVersion, 2) ||
          new TextEncoder().encode(JSON.stringify(raw.result)).length >
            128 * 1024
        )
          throw malformed();
        reply.result = {
          resultingVersion: raw.result.resultingVersion,
          review: validateOfferReview(raw.result.review),
        };
      }
      return reply;
    } catch (error) {
      confirmation = undefined;
      if (error instanceof ApiRequestError) throw error;
      throw new ApiRequestError(
        503,
        "The offer review action could not be verified. Check saved offer review before continuing.",
      );
    } finally {
      pending = false;
    }
  }
  return {
    assertCurrent,
    status: (careerID: number) => action("careerOfferReviewStatus", careerID),
    async begin(careerID: number, expectedVersion: number) {
      confirmation = undefined;
      if (
        !integer(expectedVersion, 1) ||
        expectedVersion >= Number.MAX_SAFE_INTEGER
      )
        throw malformed();
      return action("beginOfferReview", careerID, {
        expected_version: expectedVersion,
      });
    },
    async check(careerID: number) {
      confirmation = undefined;
      const reply = await action("checkOfferReviewReceipt", careerID);
      if (reply.canContinue)
        confirmation = { careerID, id: reply.confirmationID! };
      return reply;
    },
    async confirm(careerID: number) {
      const saved = confirmation;
      confirmation = undefined;
      if (!saved || saved.careerID !== careerID)
        throw new ApiRequestError(
          409,
          "Check saved offer review again before continuing.",
        );
      return action("confirmOfferReview", careerID, {
        confirmationID: saved.id,
      });
    },
    async resume(careerID: number) {
      return (await action("resumeOfferReviewWithoutSubmission", careerID))
        .result!;
    },
  };
}
