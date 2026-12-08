import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import fixture from "../../e2e/fixtures/native-next-friendly-public.json";
import provenance from "../../e2e/fixtures/native-next-friendly-public.provenance.json";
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
describe("actual two-cycle public fixture and reviewed adapter integration", () => {
  it("pins exact captured fixture bytes and original canonical/report identities", () => {
    const bytes = readFileSync(
      new URL(
        "../../e2e/fixtures/native-next-friendly-public.json",
        import.meta.url,
      ),
    );
    expect(createHash("sha256").update(bytes).digest("hex")).toBe(
      provenance.fixture_sha256,
    );
    expect(provenance.original_canonical[6]).toBe(-3);
    expect(provenance.intent_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(provenance.report_identity_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(fixture.match.match.frames).toHaveLength(482);
    expect(fixture.match.match.timeline).toHaveLength(31);
    expect([
      fixture.match.match.home_goals,
      fixture.match.match.away_goals,
    ]).toEqual([0, 2]);
  });
  it("keeps optional incoming offers pending across the actual next cycle", () => {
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
      models[fixture.stages["7"].projections.economy].incoming_offers!;
    const after =
      models[fixture.stages["10"].projections.economy].incoming_offers!;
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
  it("passes exact recorded selection to beginNext without client fixture/UUID/digest", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => status);
    const port = createNativeFirstFriendly(
      { version: 1, request },
      async () => owner,
      owner,
    );
    await port.beginNext(1, fixture.selection as FirstFriendlySelection);
    expect(request).toHaveBeenCalledExactlyOnceWith({
      action: "beginNextFriendly",
      accountID: fixture.accountID,
      epoch: 3,
      careerID: 1,
      ...fixture.selection,
    });
  });
  it.each([fixture.match, fixture.compact])(
    "accepts original actual -3/round2 result without converting compact to full %#",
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
  it("preserves actual second weekly and explicit registration checkpoints", () => {
    expect(fixture.weekly.resultingVersion).toBe(9);
    expect(fixture.decision.resultingVersion).toBe(10);
    expect(fixture.decision.decision.action).toBe("sign-trialist");
    expect(fixture.decision.decision.new_player_key).toBe(3520);
    for (const stage of Object.values(fixture.stages))
      expect(stage.credits.balance).toBe(499);
  });
});
