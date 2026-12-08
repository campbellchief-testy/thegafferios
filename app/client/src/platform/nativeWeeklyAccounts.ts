import { ApiRequestError } from "../game/apiRequestError";
import type { NativeBridge, NativeStatus } from "./nativeReadSession";

export type WeeklyAccounts = {
  source_match_operation_id: string;
  opening_market_tick: number;
  closing_market_tick: number;
  opening_balance_minor_units: number;
  closing_balance_minor_units: number;
  entries: {
    tick: number;
    category: string;
    amount_minor_units: number;
    balance_minor_units: number;
    description: string;
  }[];
  transfer_budget_minor_units: number;
  wage_budget_minor_units: number;
  weekly_payroll_minor_units: number;
  wage_variance_minor_units: number;
  chairman_warning: string | null;
  computer_transfers: {
    player_name: string;
    position: string;
    from_club: string;
    to_club: string;
  }[];
};
export type WeeklyStatus = {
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
export type WeeklyResult = {
  resultingVersion: number;
  accounts: WeeklyAccounts;
};
export type NativeWeeklyAccounts = ReturnType<
  typeof createNativeWeeklyAccounts
>;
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
const malformed = () =>
  new ApiRequestError(
    502,
    "The saved weekly accounts could not be verified. No accounts were resubmitted.",
  );
const changed = () =>
  new ApiRequestError(409, "The native account changed. Reopen the game.");
export function validateWeeklyAccounts(value: unknown): WeeklyAccounts {
  if (
    !record(value) ||
    !exact(value, [
      "source_match_operation_id",
      "opening_market_tick",
      "closing_market_tick",
      "opening_balance_minor_units",
      "closing_balance_minor_units",
      "entries",
      "transfer_budget_minor_units",
      "wage_budget_minor_units",
      "weekly_payroll_minor_units",
      "wage_variance_minor_units",
      "chairman_warning",
      "computer_transfers",
    ]) ||
    typeof value.source_match_operation_id !== "string" ||
    !/^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-4[0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$/.test(
      value.source_match_operation_id,
    ) ||
    !integer(value.opening_market_tick) ||
    value.opening_market_tick >= Number.MAX_SAFE_INTEGER ||
    value.closing_market_tick !== value.opening_market_tick + 1 ||
    !integer(value.opening_balance_minor_units, -Number.MAX_SAFE_INTEGER) ||
    !integer(value.closing_balance_minor_units, -Number.MAX_SAFE_INTEGER) ||
    !integer(value.transfer_budget_minor_units) ||
    !integer(value.wage_budget_minor_units) ||
    !integer(value.weekly_payroll_minor_units) ||
    !integer(value.wage_variance_minor_units, -Number.MAX_SAFE_INTEGER) ||
    BigInt(value.wage_variance_minor_units) !==
      BigInt(value.wage_budget_minor_units) -
        BigInt(value.weekly_payroll_minor_units) ||
    !(value.chairman_warning === null || text(value.chairman_warning, 2048)) ||
    !Array.isArray(value.entries) ||
    value.entries.length < 1 ||
    value.entries.length > 260 ||
    !Array.isArray(value.computer_transfers) ||
    value.computer_transfers.length > 1000
  )
    throw malformed();
  let balance = BigInt(value.opening_balance_minor_units);
  for (const row of value.entries) {
    if (
      !record(row) ||
      !exact(row, [
        "tick",
        "category",
        "amount_minor_units",
        "balance_minor_units",
        "description",
      ]) ||
      row.tick !== value.closing_market_tick ||
      !integer(row.tick, 1) ||
      !integer(row.amount_minor_units, -Number.MAX_SAFE_INTEGER) ||
      !integer(row.balance_minor_units, -Number.MAX_SAFE_INTEGER) ||
      !text(row.category, 100) ||
      !text(row.description, 2048)
    )
      throw malformed();
    balance += BigInt(row.amount_minor_units);
    if (
      balance !== BigInt(row.balance_minor_units) ||
      balance < BigInt(-Number.MAX_SAFE_INTEGER) ||
      balance > BigInt(Number.MAX_SAFE_INTEGER)
    )
      throw malformed();
  }
  if (
    balance !== BigInt(value.closing_balance_minor_units) ||
    !value.computer_transfers.every(
      (row) =>
        record(row) &&
        exact(row, ["player_name", "position", "from_club", "to_club"]) &&
        Object.values(row).every((s) => text(s, 256)),
    )
  )
    throw malformed();
  return value as WeeklyAccounts;
}
export function weeklyFinanceReport(accounts: WeeklyAccounts) {
  return {
    openingBalance: accounts.opening_balance_minor_units,
    closingBalance: accounts.closing_balance_minor_units,
    entries: accounts.entries,
    transferBudget: accounts.transfer_budget_minor_units,
    wageBudget: accounts.wage_budget_minor_units,
    actualWages: accounts.weekly_payroll_minor_units,
    wageVariance: accounts.wage_variance_minor_units,
    chairmanWarning: accounts.chairman_warning,
    computerTransfers: accounts.computer_transfers,
  };
}
export function createNativeWeeklyAccounts(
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
      throw new ApiRequestError(409, "Wait for the weekly accounts check.");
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
      if (action === "checkWeeklyAccountsReceipt" && raw.canContinue === true)
        keys.push("confirmationID");
      if (action === "resumeWeeklyWithoutSubmission") keys.push("result");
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
          (typeof raw.reason === "string" &&
            /^[a-zA-Z][a-zA-Z0-9_-]{0,79}$/.test(raw.reason))
        ) ||
        typeof raw.canCheckReceipt !== "boolean" ||
        typeof raw.canContinue !== "boolean" ||
        typeof raw.canResume !== "boolean" ||
        raw.canCheckReceipt !== (raw.phase === "unknown") ||
        raw.canResume !== (raw.phase === "confirmed") ||
        (raw.canContinue &&
          (action !== "checkWeeklyAccountsReceipt" ||
            raw.phase !== "unknown" ||
            typeof raw.confirmationID !== "string" ||
            !/^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$/.test(raw.confirmationID)))
      )
        throw malformed();
      const reply = raw as WeeklyStatus & { result?: WeeklyResult };
      if (action === "resumeWeeklyWithoutSubmission") {
        if (
          raw.phase !== "confirmed" ||
          !record(raw.result) ||
          !exact(raw.result, ["resultingVersion", "accounts"]) ||
          !integer(raw.result.resultingVersion, 2) ||
          new TextEncoder().encode(JSON.stringify(raw.result)).length >
            16 * 1024 * 1024
        )
          throw malformed();
        reply.result = {
          resultingVersion: raw.result.resultingVersion,
          accounts: validateWeeklyAccounts(raw.result.accounts),
        };
      }
      return reply;
    } catch (error) {
      confirmation = undefined;
      if (error instanceof ApiRequestError) throw error;
      throw new ApiRequestError(
        503,
        "The weekly accounts action could not be verified. Check saved weekly accounts before continuing.",
      );
    } finally {
      pending = false;
    }
  }
  return {
    assertCurrent,
    status: (careerID: number) => action("careerWeeklyStatus", careerID),
    async begin(careerID: number, expectedVersion: number) {
      confirmation = undefined;
      if (
        !integer(expectedVersion, 1) ||
        expectedVersion >= Number.MAX_SAFE_INTEGER
      )
        throw malformed();
      return action("beginWeeklyAccounts", careerID, {
        expected_version: expectedVersion,
      });
    },
    async check(careerID: number) {
      confirmation = undefined;
      const reply = await action("checkWeeklyAccountsReceipt", careerID);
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
          "Check saved weekly accounts again before continuing.",
        );
      return action("confirmWeeklyAccounts", careerID, {
        confirmationID: saved.id,
      });
    },
    async resume(careerID: number) {
      return (await action("resumeWeeklyWithoutSubmission", careerID)).result!;
    },
  };
}
