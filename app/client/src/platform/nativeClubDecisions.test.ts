import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import actual from "../../e2e/fixtures/native-decision-public.json";
import provenance from "../../e2e/fixtures/native-decision-public.provenance.json";
import { describe, expect, it, vi } from "vitest";
import {
  createNativeClubDecisions,
  validateClubDecision,
  validateClubDecisionInput,
  type ClubDecisionInput,
} from "./nativeClubDecisions";
import type { NativeStatus } from "./nativeReadSession";
const owner: NativeStatus = {
  account: { id: 8, email: null, role: "player", account_state: "active" },
  epoch: 3,
  uncertainAuthentication: false,
  domainWritesEnabled: false,
};
const due = {
  accountID: 8,
  epoch: 3,
  careerID: 1,
  phase: "due",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: false,
};
const unknown = { ...due, phase: "unknown", canCheckReceipt: true };
const checked = {
  ...unknown,
  canContinue: true,
  confirmationID: "A".repeat(43),
};
const confirmed = { ...due, phase: "confirmed", canResume: true };
const uuid = "00000000-0000-4000-8000-000000000001";
const rejected = {
  source_match_operation_id: uuid,
  weekly_operation_id: uuid,
  action: "renew",
  cash_before_minor_units: 1000000,
  cash_after_minor_units: 1000000,
  ledger_entries: [],
  expired_contract_count: 1,
  pending_academy_review_count: 3,
  player_key: 7,
  player_present: true,
  contract: {
    weekly_wage_minor_units: 100000,
    expires_tick: 0,
    renewal_status: "rejected",
    renewal_attempts: 1,
    youth_contract: false,
  },
  contract_outcome: {
    status: "rejected",
    attempts: 1,
    attempts_remaining: 2,
    minimum_weekly_wage_minor_units: 200000,
    minimum_signing_fee_minor_units: 10000,
    agreed_weekly_wage_minor_units: null,
    agreed_contract_years: null,
    agreed_contract_games: null,
    message: "I need a better offer.",
    player_name: "Controlled player",
  },
  trialist_key: null,
  trialist_present: null,
  trialist: null,
  new_player_key: null,
  academy_outcome: null,
};
const academy = {
  ...rejected,
  action: "retain-trialist",
  player_key: null,
  player_present: null,
  contract: null,
  contract_outcome: null,
  trialist_key: "trial-a",
  trialist_present: true,
  trialist: {
    trial_matches_remaining: 1,
    trial_matches_completed: 2,
    review_pending: false,
  },
  academy_outcome: "retained",
};
const renew: ClubDecisionInput = {
  decisionAction: "renew",
  player_key: 7,
  weekly_wage_minor_units: 100000,
  signing_fee_minor_units: 10000,
  years: 3,
};
function fixture() {
  let state = structuredClone(owner),
    response: unknown = due;
  const request = vi.fn(async (_message: Record<string, unknown>) => response);
  return {
    port: createNativeClubDecisions(
      { version: 1, request },
      async () => state,
      owner,
    ),
    request,
    reply: (v: unknown) => {
      response = v;
    },
    context: (v: NativeStatus) => {
      state = v;
    },
  };
}
describe("five exact native Club Decision actions", () => {
  it("sends only explicit terms/version and never JS operation/source IDs", async () => {
    const f = fixture();
    expect(f.request).not.toHaveBeenCalled();
    await f.port.status(1);
    f.reply(unknown);
    await f.port.begin(1, 3, renew);
    f.reply(checked);
    await f.port.check(1);
    f.reply(confirmed);
    await f.port.confirm(1);
    f.reply({
      ...confirmed,
      result: { resultingVersion: 4, decision: rejected },
    });
    await f.port.resume(1);
    expect(f.request.mock.calls.map(([m]) => m)).toEqual([
      { action: "careerDecisionStatus", accountID: 8, epoch: 3, careerID: 1 },
      {
        action: "beginClubDecision",
        accountID: 8,
        epoch: 3,
        careerID: 1,
        expected_version: 3,
        ...renew,
      },
      {
        action: "checkClubDecisionReceipt",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
      {
        action: "confirmClubDecision",
        accountID: 8,
        epoch: 3,
        careerID: 1,
        confirmationID: "A".repeat(43),
      },
      {
        action: "resumeDecisionWithoutSubmission",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
    ]);
  });
  it("keeps rejected renewal as a completed saved business outcome", async () => {
    const f = fixture();
    f.reply({
      ...confirmed,
      result: { resultingVersion: 4, decision: rejected },
    });
    await expect(f.port.resume(1)).resolves.toMatchObject({
      resultingVersion: 4,
      decision: { contract_outcome: { status: "rejected" } },
    });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("invalidates older confirmation after newer failed receipt lookup", async () => {
    const f = fixture();
    f.reply(checked);
    await f.port.check(1);
    f.reply({ ...checked, receipt: {} });
    await expect(f.port.check(1)).rejects.toMatchObject({ status: 502 });
    await expect(f.port.confirm(1)).rejects.toMatchObject({ status: 409 });
  });
  it("uses one confirmation once and blocks duplicate begin", async () => {
    const f = fixture();
    f.reply(checked);
    await f.port.check(1);
    f.reply(confirmed);
    await f.port.confirm(1);
    await expect(f.port.confirm(1)).rejects.toMatchObject({ status: 409 });
    const first = f.port.begin(1, 3, renew);
    await expect(f.port.begin(1, 3, renew)).rejects.toMatchObject({
      status: 409,
    });
    await first;
  });
  it.each([
    { ...renew, source_match_operation_id: uuid },
    { ...renew, operation_id: uuid },
    { ...renew, weekly_operation_id: uuid },
    { ...renew, expected_version: 4 },
    { ...renew, years: 6 },
    { ...renew, weekly_wage_minor_units: true },
    { ...renew, signing_fee_minor_units: -1 },
    { decisionAction: "release-expired-player", player_key: 1, years: 3 },
    { decisionAction: "retain-trialist", trialist_key: "bad key" },
    { decisionAction: "sign-trialist", trialist_key: "a", player_key: 1 },
    { decisionAction: "accept-all" },
  ])("rejects invalid/extra action-specific terms %#", async (input) => {
    const f = fixture();
    await expect(
      f.port.begin(1, 3, input as ClubDecisionInput),
    ).rejects.toMatchObject({ status: 502 });
    expect(f.request).not.toHaveBeenCalled();
  });
  it.each([0, 1.2, true, Number.MAX_SAFE_INTEGER])(
    "rejects invalid expected version %#",
    async (n) => {
      const f = fixture();
      await expect(f.port.begin(1, n as number, renew)).rejects.toMatchObject({
        status: 502,
      });
      expect(f.request).not.toHaveBeenCalled();
    },
  );
  it("accepts only the five explicit target shapes", () => {
    for (const x of [
      renew,
      { decisionAction: "release-expired-player", player_key: 7 },
      ...["sign-trialist", "retain-trialist", "release-trialist"].map(
        (decisionAction) => ({ decisionAction, trialist_key: "a-1" }),
      ),
    ])
      expect(() => validateClubDecisionInput(x)).not.toThrow();
  });
  it("discards a late confirmed begin after epoch changes", async () => {
    const f = fixture();
    f.request.mockImplementationOnce(async () => {
      f.context({ ...owner, epoch: 4 });
      return confirmed;
    });
    await expect(f.port.begin(1, 3, renew)).rejects.toMatchObject({
      status: 409,
    });
    await expect(f.port.resume(1)).rejects.toMatchObject({ status: 409 });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("does not translate network failure into a game outcome or retry", async () => {
    const f = fixture();
    f.request.mockRejectedValueOnce(new Error("private body"));
    await expect(f.port.begin(1, 3, renew)).rejects.toMatchObject({
      status: 503,
    });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
});
describe("fixed seventeen-field actual Decision effect", () => {
  it("accepts actual branch-shaped rejected and retained outcomes", () => {
    expect(validateClubDecision(rejected)).toEqual(rejected);
    expect(validateClubDecision(academy)).toEqual(academy);
  });
  it.each([
    { ...rejected, trialist_key: "mixed" },
    { ...rejected, contract_outcome: null },
    { ...rejected, player_present: false },
    { ...rejected, cash_after_minor_units: 999999 },
    { ...rejected, expired_contract_count: true },
    { ...rejected, raw_snapshot: {} },
    { ...rejected, contract: { ...rejected.contract, renewal_attempts: 2 } },
    {
      ...rejected,
      contract_outcome: { ...rejected.contract_outcome, status: "agreed" },
    },
    { ...academy, player_key: 1 },
    { ...academy, trialist: { ...academy.trialist, review_pending: true } },
    { ...academy, new_player_key: 0 },
    { ...academy, trialist_present: false },
    { ...academy, academy_outcome: "signed" },
  ])("rejects mixed/extra/invalid actual outcome %#", (value) => {
    expect(() => validateClubDecision(value)).toThrow();
  });
  it("rejects missing inactive branch fields rather than treating missing as null", () => {
    const { academy_outcome: _ignored, ...missing } = rejected;
    expect(() => validateClubDecision(missing)).toThrow();
  });
});

describe("actual controlled FIX-J02 outcomes", () => {
  it("accepts exact rejected/agreed/retained server effects and versioned public queue models", () => {
    for (const stage of [
      actual.stages["5"],
      actual.stages["6"],
      actual.stages["7"],
    ])
      expect(validateClubDecision(stage.result.decision)).toEqual(
        stage.result.decision,
      );
    expect(actual.stages["5"].result.decision.contract_outcome.status).toBe(
      "rejected",
    );
    expect(
      actual.stages["6"].result.decision.ledger_entries[0].amount_minor_units,
    ).toBe(-58723431);
    expect(
      actual.stages["7"].result.decision.pending_academy_review_count,
    ).toBe(0);
    const data = readFileSync(
      new URL(
        "../../e2e/fixtures/native-decision-public.json",
        import.meta.url,
      ),
    );
    expect(createHash("sha256").update(data).digest("hex")).toBe(
      provenance.fixture_sha256,
    );
    expect(provenance.source_sha256).not.toBe(
      provenance.backend_evidence_sha256,
    );
  });
  it("also validates failed/released contract and signed/released academy schema branches", () => {
    for (const status of ["failed", "released"]) {
      const value = {
        ...rejected,
        action: status === "failed" ? "renew" : "release-expired-player",
        player_present: false,
        contract: null,
        contract_outcome: {
          ...rejected.contract_outcome,
          status,
          attempts: 3,
          attempts_remaining: 0,
        },
      };
      expect(() => validateClubDecision(value)).not.toThrow();
    }
    for (const [action, outcome, key] of [
      ["sign-trialist", "signed", 25],
      ["release-trialist", "released", null],
    ])
      expect(() =>
        validateClubDecision({
          ...academy,
          action,
          academy_outcome: outcome,
          trialist_present: false,
          trialist: null,
          new_player_key: key,
        }),
      ).not.toThrow();
  });
  it.each([
    { ...due, raw_receipt: {} },
    { ...due, accountID: 99 },
    { ...due, careerID: 99 },
    { ...due, epoch: 4 },
    { ...due, canResume: true },
    { ...checked, phase: "due" },
    { ...due, phase: "prepared" },
  ])("rejects extra/mismatched Decision reply %#", async (reply) => {
    const f = fixture();
    f.reply(reply);
    await expect(f.port.status(1)).rejects.toMatchObject({ status: 502 });
  });
});
