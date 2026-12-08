import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import fixture from "../../e2e/fixtures/native-fourth-friendly-public.json";
import provenance from "../../e2e/fixtures/native-fourth-friendly-public.provenance.json";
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
describe("actual standalone fourth-cycle public fixture and reviewed adapter integration", () => {
  it("pins exact captured fixture bytes and original canonical/report identities", () => {
    const bytes = readFileSync(
      new URL(
        "../../e2e/fixtures/native-fourth-friendly-public.json",
        import.meta.url,
      ),
    );
    expect(createHash("sha256").update(bytes).digest("hex")).toBe(
      provenance.fixture_sha256,
    );
    expect(provenance.original_canonical[6]).toBe(-1);
    expect(provenance.intent_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(provenance.report_identity_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(fixture.match.match.frames).toHaveLength(479);
    expect(fixture.match.match.timeline).toHaveLength(28);
    expect([
      fixture.match.match.home_goals,
      fixture.match.match.away_goals,
    ]).toEqual([3, 2]);
  });
  it("keeps optional incoming offers pending across the actual standalone fourth cycle", () => {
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
      models[fixture.stages["12"].projections.economy].incoming_offers!;
    const after =
      models[fixture.stages["14"].projections.economy].incoming_offers!;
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
  it("passes exact recorded selection to beginFourth without client fixture/UUID/digest", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => status);
    const port = createNativeFirstFriendly(
      { version: 1, request },
      async () => owner,
      owner,
    );
    await port.beginFourth(1, fixture.selection as FirstFriendlySelection);
    expect(request).toHaveBeenCalledExactlyOnceWith({
      action: "beginFourthFriendly",
      accountID: fixture.accountID,
      epoch: 3,
      careerID: 1,
      ...fixture.selection,
    });
  });
  it.each([fixture.match, fixture.compact])(
    "accepts original actual -1/round4 result without converting compact to full %#",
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
  it("retains genuine three unreviewed offers and actual standalone13/14 ledger without authorizing UI admission", () => {
    const economy = fixture.models[
      fixture.stages["12"].projections.economy as keyof typeof fixture.models
    ] as {
      incoming_offers: {
        offer_key: string;
        status: string;
        reviewed?: unknown;
      }[];
    };
    expect(economy.incoming_offers.map((o) => o.offer_key)).toEqual([
      "opening-offer",
      "market-1-3",
      "market-2-3",
    ]);
    expect(
      economy.incoming_offers.every(
        (o) => o.status === "pending" && !("reviewed" in o),
      ),
    ).toBe(true);
    expect(
      economy.incoming_offers.some(
        (o) => o.status === "pending" && o.reviewed !== true,
      ),
    ).toBe(true);
    expect(fixture.priorWeekly.resultingVersion).toBe(12);
    expect(fixture.match.resultingVersion).toBe(13);
    expect(fixture.weekly.resultingVersion).toBe(14);
    for (const stage of Object.values(fixture.stages))
      expect(stage.credits.balance).toBe(499);
    expect(provenance.earlier_history).toHaveLength(3);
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
      "fourth-friendly022/http-run-002/backend.json",
    );
    expect(JSON.stringify(provenance)).not.toContain("/Users/");
    expect(fixture).not.toHaveProperty("saved");
  });
});
