import { describe, expect, it, vi } from "vitest";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import fixture from "../../e2e/fixtures/native-offer-review-public.json";
import provenance from "../../e2e/fixtures/native-offer-review-public.provenance.json";
import {
  createNativeOfferReview,
  validateOfferReview,
} from "./nativeOfferReview";
import type { NativeStatus } from "./nativeReadSession";
const owner: NativeStatus = {
  account: { id: 8, email: null, role: "player", account_state: "active" },
  epoch: 3,
  uncertainAuthentication: false,
  domainWritesEnabled: false,
};
const status = (phase: string) => ({
  accountID: 8,
  epoch: 3,
  careerID: 1,
  phase,
  reason: null,
  canCheckReceipt: phase === "unknown",
  canContinue: false,
  canResume: phase === "confirmed",
});
const confirmed = status("confirmed");
const checked = {
  ...status("unknown"),
  canContinue: true,
  confirmationID: "A".repeat(43),
};
function port() {
  let context = structuredClone(owner),
    reply: unknown = status("due");
  const request = vi.fn(async (_message: Record<string, unknown>) => reply);
  return {
    api: createNativeOfferReview(
      { version: 1, request },
      async () => context,
      owner,
    ),
    request,
    reply: (value: unknown) => {
      reply = value;
    },
    context: (value: NativeStatus) => {
      context = value;
    },
  };
}
describe("strict native offer review boundary", () => {
  it("sends exactly five explicit actions with no JS source/weekly/keys/UUID selector or implicit resume", async () => {
    const f = port();
    await f.api.status(1);
    f.reply(confirmed);
    await f.api.begin(1, 12);
    f.reply(checked);
    await f.api.check(1);
    f.reply(confirmed);
    await f.api.confirm(1);
    f.reply({ ...confirmed, result: fixture.review });
    await expect(f.api.resume(1)).resolves.toEqual(fixture.review);
    expect(f.request.mock.calls.map(([message]) => message)).toEqual([
      {
        action: "careerOfferReviewStatus",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
      {
        action: "beginOfferReview",
        accountID: 8,
        epoch: 3,
        careerID: 1,
        expected_version: 12,
      },
      {
        action: "checkOfferReviewReceipt",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
      {
        action: "confirmOfferReview",
        accountID: 8,
        epoch: 3,
        careerID: 1,
        confirmationID: "A".repeat(43),
      },
      {
        action: "resumeOfferReviewWithoutSubmission",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
    ]);
  });
  it.each([
    0,
    -1,
    1.5,
    true,
    Number.MAX_SAFE_INTEGER,
    Number.MAX_SAFE_INTEGER + 1,
  ])("rejects invalid expected version %s before dispatch", async (version) => {
    const f = port();
    await expect(f.api.begin(1, version as number)).rejects.toMatchObject({
      status: 502,
    });
    expect(f.request).not.toHaveBeenCalled();
  });
  it("shares pending admission and never turns errors into success or retries", async () => {
    const f = port();
    const first = f.api.begin(1, 12);
    await expect(f.api.begin(1, 12)).rejects.toMatchObject({ status: 409 });
    await first;
    f.request.mockRejectedValueOnce(new Error("private body"));
    await expect(f.api.begin(1, 12)).rejects.toMatchObject({ status: 503 });
    expect(f.request).toHaveBeenCalledTimes(2);
  });
  it("requires latest one-use same-career confirmation, invalidated by failed observation", async () => {
    const f = port();
    await expect(f.api.confirm(1)).rejects.toMatchObject({ status: 409 });
    f.reply(checked);
    await f.api.check(1);
    await expect(f.api.confirm(2)).rejects.toMatchObject({ status: 409 });
    await expect(f.api.confirm(1)).rejects.toMatchObject({ status: 409 });
    await f.api.check(1);
    f.request.mockRejectedValueOnce(new Error("lookup unavailable"));
    await expect(f.api.check(1)).rejects.toMatchObject({ status: 503 });
    await expect(f.api.confirm(1)).rejects.toMatchObject({ status: 409 });
  });
  it.each([
    { ...confirmed, extra: "raw" },
    { ...confirmed, receipt: {} },
    { ...confirmed, accountID: 9 },
    { ...confirmed, epoch: 4 },
    { ...confirmed, careerID: 2 },
    {
      ...status("prepared"),
      canContinue: true,
      confirmationID: "A".repeat(43),
    },
    {
      ...status("rejected"),
      canContinue: true,
      confirmationID: "A".repeat(43),
    },
    { ...status("due"), canResume: true },
    { ...status("empty"), canCheckReceipt: true },
    { ...confirmed, reason: "private response body" },
    { ...confirmed, reason: "arbitrary_safe_code" },
    { ...status("unknown"), canContinue: true, confirmationID: "B".repeat(43) },
    { ...confirmed, confirmationID: "A".repeat(43) },
    { ...confirmed, canResume: 1 },
  ])("rejects malformed status/authority %#", async (reply) => {
    const f = port();
    f.reply(reply);
    await expect(f.api.status(1)).rejects.toMatchObject({ status: 502 });
  });
  it("accepts batch-unavailable as no authority rather than inventing empty or resume", async () => {
    const f = port();
    const reply = {
      ...status("unavailable"),
      reason: "offer_review_batch_unavailable",
    };
    f.reply(reply);
    await expect(f.api.status(1)).resolves.toEqual(reply);
  });
  it.each(["account", "epoch"])(
    "drops late %s changes before any later action",
    async (change) => {
      const f = port();
      f.request.mockImplementationOnce(async () => {
        f.context(
          change === "account"
            ? { ...owner, account: { ...owner.account!, id: 9 } }
            : { ...owner, epoch: 4 },
        );
        return confirmed;
      });
      await expect(f.api.begin(1, 12)).rejects.toMatchObject({ status: 409 });
      await expect(f.api.resume(1)).rejects.toMatchObject({ status: 409 });
      expect(f.request).toHaveBeenCalledTimes(1);
    },
  );
  it.each([
    { ...fixture.review, receipt: {} },
    { ...fixture.review, resultingVersion: true },
    { ...fixture.review, resultingVersion: 0 },
    { ...fixture.review, review: { ...fixture.review.review, cash: 1 } },
    {
      ...fixture.review,
      review: {
        ...fixture.review.review,
        source_match_operation_id: "not-uuid",
      },
    },
    {
      ...fixture.review,
      review: { ...fixture.review.review, weekly_operation_id: null },
    },
    { ...fixture.review, review: { ...fixture.review.review, offer_keys: [] } },
    {
      ...fixture.review,
      review: { ...fixture.review.review, offer_keys: ["white space"] },
    },
    {
      ...fixture.review,
      review: { ...fixture.review.review, pending_offer_count: 2 },
    },
    {
      ...fixture.review,
      review: { ...fixture.review.review, pending_offer_count: true },
    },
    {
      ...fixture.review,
      review: { ...fixture.review.review, unreviewed_pending_offer_count: 1 },
    },
    {
      ...fixture.review,
      review: {
        ...fixture.review.review,
        reviewed_offers: [...fixture.review.review.reviewed_offers].reverse(),
      },
    },
  ])("rejects result/effect envelope corruption %#", async (result) => {
    const f = port();
    f.reply({ ...confirmed, result });
    await expect(f.api.resume(1)).rejects.toMatchObject({ status: 502 });
  });
  it.each([
    { reviewed: "true" },
    { status: "accepted" },
    { offer_key: "other" },
    { selection_key: -1 },
    { selection_key: true },
    { amount_minor_units: 0 },
    { amount_minor_units: 1.5 },
    { amount_minor_units: Number.MAX_SAFE_INTEGER + 1 },
    { club_name: "" },
    { club_name: "é".repeat(2049) },
    { extra: 1 },
  ])("rejects strict nested row corruption %#", (changes) => {
    const effect = structuredClone(fixture.review.review);
    Object.assign(effect.reviewed_offers[0], changes);
    expect(() => validateOfferReview(effect)).toThrow();
  });
  it("rejects duplicate/oversized/invalid ASCII keys and preserves case/order without normalization", () => {
    for (const keys of [
      ["same", "same"],
      Array.from({ length: 11 }, (_, i) => `key-${i}`),
      ["é"],
      ["x".repeat(51)],
    ])
      expect(() =>
        validateOfferReview({ ...fixture.review.review, offer_keys: keys }),
      ).toThrow();
    expect(validateOfferReview(fixture.review.review)).toBe(
      fixture.review.review,
    );
  });
});
describe("genuine combined review/fourth capture provenance", () => {
  it("pins actual bytes and both original canonical identities", () => {
    const bytes = readFileSync(
      new URL(
        "../../e2e/fixtures/native-offer-review-public.json",
        import.meta.url,
      ),
    );
    expect(createHash("sha256").update(bytes).digest("hex")).toBe(
      provenance.fixture_sha256,
    );
    expect(
      createHash("sha256")
        .update(
          `career-offer-review:v1\n${JSON.stringify(provenance.review_canonical)}\n`,
        )
        .digest("hex"),
    ).toBe(provenance.review_intent_sha256);
    expect(
      createHash("sha256")
        .update(
          `career-match:v1\n${JSON.stringify(provenance.original_canonical)}\n`,
        )
        .digest("hex"),
    ).toBe(provenance.intent_sha256);
    expect(fixture.match.match.frames).toHaveLength(479);
    expect(fixture.match.match.timeline).toHaveLength(28);
    expect(provenance.original_canonical[5]).toBe(13);
    expect(JSON.stringify(provenance)).not.toContain("/Users/");
    expect(fixture).not.toHaveProperty("saved");
  });
  it("retains original3 reviewed/pending and actual new unreviewed1 at weekly15, without invented review16", () => {
    const models = fixture.models as Record<
      string,
      {
        incoming_offers?: {
          offer_key: string;
          status: string;
          reviewed?: boolean;
        }[];
      }
    >;
    const before =
      models[fixture.stages["12"].projections.economy].incoming_offers!;
    const reviewed =
      models[fixture.stages["13"].projections.economy].incoming_offers!;
    const after =
      models[fixture.stages["15"].projections.economy].incoming_offers!;
    expect(
      before.every((o) => !("reviewed" in o) && o.status === "pending"),
    ).toBe(true);
    expect(reviewed.map((o) => o.offer_key)).toEqual(
      fixture.review.review.offer_keys,
    );
    expect(
      reviewed.every((o) => o.reviewed === true && o.status === "pending"),
    ).toBe(true);
    expect(
      after.filter((o) => o.reviewed !== true).map((o) => o.offer_key),
    ).toEqual(["market-4-3"]);
    expect(
      after.filter((o) => o.reviewed === true).map((o) => o.offer_key),
    ).toEqual(fixture.review.review.offer_keys);
    expect(fixture.review.resultingVersion).toBe(13);
    expect(fixture.match.resultingVersion).toBe(14);
    expect(fixture.weekly.resultingVersion).toBe(15);
    for (const stage of Object.values(fixture.stages))
      expect(stage.credits.balance).toBe(499);
  });
});
