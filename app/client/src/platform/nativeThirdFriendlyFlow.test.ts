import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import fixture from "../../e2e/fixtures/native-third-friendly-public.json";
import provenance from "../../e2e/fixtures/native-third-friendly-public.provenance.json";
import {
  createNativeFirstFriendly,
  type FirstFriendlySelection,
} from "./nativeFirstFriendly";
import type { NativeStatus } from "./nativeReadSession";
const owner: NativeStatus = {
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
const status = {
  accountID: fixture.accountID,
  epoch: 3,
  careerID: 1,
  phase: "confirmed",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: true,
};
describe("actual third-cycle public fixture and reviewed adapter integration", () => {
  it("pins exact captured fixture bytes and original canonical/report identities", () => {
    const bytes = readFileSync(
      new URL(
        "../../e2e/fixtures/native-third-friendly-public.json",
        import.meta.url,
      ),
    );
    expect(createHash("sha256").update(bytes).digest("hex")).toBe(
      provenance.fixture_sha256,
    );
    expect(provenance.original_canonical[6]).toBe(-2);
    expect(provenance.intent_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(provenance.report_identity_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(fixture.match.match.frames).toHaveLength(495);
    expect(fixture.match.match.timeline).toHaveLength(30);
    expect([
      fixture.match.match.home_goals,
      fixture.match.match.away_goals,
    ]).toEqual([2, 1]);
  });
  it("keeps optional incoming offers pending across the actual third cycle", () => {
    const models = fixture.models as Record<
      string,
      {
        incoming_offers?: {
          offer_key: string;
          reviewed?: boolean;
          status: string;
        }[];
      }
    >;
    const before =
      models[fixture.stages["10"].projections.economy].incoming_offers!;
    const after =
      models[fixture.stages["12"].projections.economy].incoming_offers!;
    expect(
      before.filter((o) => o.status === "pending" && !o.reviewed).length,
    ).toBeGreaterThan(0);
    expect(
      after
        .filter((o) => o.status === "pending" && !o.reviewed)
        .map((o) => o.offer_key),
    ).toEqual(
      expect.arrayContaining(
        before
          .filter((o) => o.status === "pending" && !o.reviewed)
          .map((o) => o.offer_key),
      ),
    );
  });
  it("passes exact recorded selection to beginThird without client fixture/UUID/digest", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => status);
    const port = createNativeFirstFriendly(
      { version: 1, request },
      async () => owner,
      owner,
    );
    await port.beginThird(1, fixture.selection as FirstFriendlySelection);
    expect(request).toHaveBeenCalledExactlyOnceWith({
      action: "beginThirdFriendly",
      accountID: fixture.accountID,
      epoch: 3,
      careerID: 1,
      ...fixture.selection,
    });
  });
  it.each([fixture.match, fixture.compact])(
    "accepts original actual -2/round3 result without converting compact to full %#",
    async (result) => {
      const request = vi.fn(async () => ({ ...status, result }));
      const port = createNativeFirstFriendly(
        { version: 1, request },
        async () => owner,
        owner,
      );
      await expect(port.resume(1)).resolves.toEqual(result);
    },
  );
  it("preserves actual third ledger and truthful queue-empty weekly12 without inventing decisions", () => {
    expect(fixture.weekly.resultingVersion).toBe(12);
    expect(fixture.priorDecision.resultingVersion).toBe(10);
    expect(fixture.priorDecision.decision.action).toBe("release-trialist");
    expect(fixture.priorDecision.decision.academy_outcome).toBe("released");
    const living = fixture.models[
      fixture.stages["12"].projections.living as keyof typeof fixture.models
    ] as { youth: { trialists: { review_pending: boolean }[] } };
    expect(living.youth.trialists.filter((p) => p.review_pending)).toEqual([]);
    for (const stage of Object.values(fixture.stages))
      expect(stage.credits.balance).toBe(499);
    expect(provenance.earlier_history).toHaveLength(2);
    expect(fixture).not.toHaveProperty("decision");
  });
  it("pins exact canonical intent preimage and original compact/full commentary agreement", () => {
    expect(
      createHash("sha256")
        .update(
          `career-match:v1\n${JSON.stringify(provenance.original_canonical)}\n`,
        )
        .digest("hex"),
    ).toBe(provenance.intent_sha256);
    expect(fixture.compact.summary.timeline).toEqual(
      fixture.match.match.timeline.map(({ action_id, minute, commentary }) => ({
        action_id,
        minute,
        commentary,
      })),
    );
    expect(provenance.capture_label).toBe(
      "third-friendly020/http-run-003/backend.json",
    );
    expect(JSON.stringify(provenance)).not.toContain("/Users/");
    expect(fixture).not.toHaveProperty("saved");
  });
});
