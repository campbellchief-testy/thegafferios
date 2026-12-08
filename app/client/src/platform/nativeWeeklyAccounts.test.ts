import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import {
  createNativeWeeklyAccounts,
  validateWeeklyAccounts,
  weeklyFinanceReport,
} from "./nativeWeeklyAccounts";
import type { NativeStatus } from "./nativeReadSession";
import publicFixture from "../../e2e/fixtures/native-weekly-public.json";
import provenance from "../../e2e/fixtures/native-weekly-public.provenance.json";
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
const effect = publicFixture.result.accounts;
function fixture() {
  let state = structuredClone(owner);
  let reply: unknown = due;
  const request = vi.fn(async (_message: Record<string, unknown>) => reply);
  return {
    port: createNativeWeeklyAccounts(
      { version: 1, request },
      async () => state,
      owner,
    ),
    request,
    reply: (value: unknown) => {
      reply = value;
    },
    context: (value: NativeStatus) => {
      state = value;
    },
  };
}
describe("native weekly action boundary", () => {
  it("never dispatches on construction/status and carries no caller source/operation UUID", async () => {
    const f = fixture();
    expect(f.request).not.toHaveBeenCalled();
    await f.port.status(1);
    f.reply(unknown);
    await f.port.begin(1, 2);
    f.reply(checked);
    await f.port.check(1);
    f.reply(confirmed);
    await f.port.confirm(1);
    f.reply({ ...confirmed, result: publicFixture.result });
    await expect(f.port.resume(1)).resolves.toEqual(publicFixture.result);
    expect(f.request.mock.calls.map(([m]) => m)).toEqual([
      { action: "careerWeeklyStatus", accountID: 8, epoch: 3, careerID: 1 },
      {
        action: "beginWeeklyAccounts",
        accountID: 8,
        epoch: 3,
        careerID: 1,
        expected_version: 2,
      },
      {
        action: "checkWeeklyAccountsReceipt",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
      {
        action: "confirmWeeklyAccounts",
        accountID: 8,
        epoch: 3,
        careerID: 1,
        confirmationID: "A".repeat(43),
      },
      {
        action: "resumeWeeklyWithoutSubmission",
        accountID: 8,
        epoch: 3,
        careerID: 1,
      },
    ]);
  });
  it("returns direct confirmed begin without implicit resume/financial retry", async () => {
    const f = fixture();
    f.reply(confirmed);
    await expect(f.port.begin(1, 2)).resolves.toEqual(confirmed);
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("blocks a second concurrent begin", async () => {
    const f = fixture();
    f.reply(unknown);
    const first = f.port.begin(1, 2);
    await expect(f.port.begin(1, 2)).rejects.toMatchObject({ status: 409 });
    await first;
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it.each([
    0,
    -1,
    true,
    1.2,
    Number.MAX_SAFE_INTEGER,
    { source_match_operation_id: "caller" },
  ])(
    "rejects invalid version/source input %# before dispatch",
    async (value) => {
      const f = fixture();
      await expect(f.port.begin(1, value as number)).rejects.toMatchObject({
        status: 502,
      });
      expect(f.request).not.toHaveBeenCalled();
    },
  );
  it("invalidates latest confirmation on failed newer check and consumes it once", async () => {
    const f = fixture();
    f.reply(checked);
    await f.port.check(1);
    f.reply({ ...checked, receipt: {} });
    await expect(f.port.check(1)).rejects.toMatchObject({ status: 502 });
    await expect(f.port.confirm(1)).rejects.toMatchObject({ status: 409 });
    f.reply(checked);
    await f.port.check(1);
    f.reply(confirmed);
    await f.port.confirm(1);
    await expect(f.port.confirm(1)).rejects.toMatchObject({ status: 409 });
  });
  it.each([
    { ...due, canResume: true },
    { ...checked, phase: "due" },
    { ...due, canCheckReceipt: true },
    { ...confirmed, canCheckReceipt: true },
    { ...due, accounts: effect },
    { ...due, epoch: 4 },
    { ...due, accountID: 9 },
    { ...due, careerID: 2 },
    { ...due, reason: "raw network body" },
  ])("rejects invalid/mismatched/extra DTO %#", async (value) => {
    const f = fixture();
    f.reply(value);
    await expect(f.port.status(1)).rejects.toMatchObject({ status: 502 });
  });
  it("discards account/epoch change after positive dispatch", async () => {
    const f = fixture();
    f.request.mockImplementationOnce(async () => {
      f.context({ ...owner, epoch: 4 });
      return confirmed;
    });
    await expect(f.port.begin(1, 2)).rejects.toMatchObject({ status: 409 });
    await expect(f.port.resume(1)).rejects.toMatchObject({ status: 409 });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("keeps unknown transport failure unresolved without automatic resend", async () => {
    const f = fixture();
    f.request.mockRejectedValueOnce(new Error("private network body"));
    await expect(f.port.begin(1, 2)).rejects.toMatchObject({ status: 503 });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it.each([
    { ...publicFixture.result, resultingVersion: true },
    { ...publicFixture.result, raw_snapshot: {} },
    { accounts: effect },
  ])("rejects invalid bounded resume result %#", async (result) => {
    const f = fixture();
    f.reply({ ...confirmed, result });
    await expect(f.port.resume(1)).rejects.toMatchObject({ status: 502 });
  });
});
describe("actual weekly ledger and financial UI projection", () => {
  it("retains actual entries and wages rather than forecasts", () => {
    expect(validateWeeklyAccounts(effect)).toEqual(effect);
    const ui = weeklyFinanceReport(effect);
    expect(ui.entries).toEqual(effect.entries);
    expect(ui.actualWages).toBe(effect.weekly_payroll_minor_units);
    expect(ui.closingBalance).toBe(effect.closing_balance_minor_units);
    expect(ui.computerTransfers).toEqual(effect.computer_transfers);
  });
  it.each([
    { ...effect, source_match_operation_id: "invented" },
    { ...effect, closing_market_tick: effect.opening_market_tick },
    { ...effect, opening_balance_minor_units: true },
    {
      ...effect,
      closing_balance_minor_units: effect.closing_balance_minor_units + 1,
    },
    { ...effect, entries: [] },
    { ...effect, entries: [...effect.entries].reverse() },
    {
      ...effect,
      entries: [
        {
          ...effect.entries[0],
          amount_minor_units: Number.MAX_SAFE_INTEGER + 1,
        },
      ],
    },
    {
      ...effect,
      entries: [{ ...effect.entries[0], tick: effect.closing_market_tick + 1 }],
    },
    { ...effect, entries: [{ ...effect.entries[0], raw_state: {} }] },
    {
      ...effect,
      wage_variance_minor_units: effect.wage_variance_minor_units + 1,
    },
    { ...effect, weekly_payroll_minor_units: -1 },
    { ...effect, chairman_warning: "x".repeat(2049) },
    {
      ...effect,
      computer_transfers: [
        {
          player_name: "A",
          position: "B",
          from_club: "C",
          to_club: "D",
          fee: 5,
        },
      ],
    },
    { ...effect, receipt: {} },
  ])("rejects invalid financial effect %#", (value) => {
    expect(() => validateWeeklyAccounts(value)).toThrow();
  });
  it("pins exact public fixture bytes without credentials or raw save state", () => {
    const bytes = readFileSync(
      new URL("../../e2e/fixtures/native-weekly-public.json", import.meta.url),
    );
    expect(createHash("sha256").update(bytes).digest("hex")).toBe(
      provenance.fixture_sha256,
    );
    expect(publicFixture.before["/careers/1"].career.version).toBe(2);
    expect(publicFixture.after["/careers/1"].career.version).toBe(3);
    expect(publicFixture.before["/me/credits"].balance).toBe(499);
    expect(publicFixture.after["/me/credits"].balance).toBe(499);
  });
});
