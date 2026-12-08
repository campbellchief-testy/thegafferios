import { ApiRequestError } from "../game/apiRequestError";
import type { NativeBridge, NativeStatus } from "./nativeReadSession";
export type ClubDecisionInput =
  | {
      decisionAction: "renew";
      player_key: number;
      weekly_wage_minor_units: number;
      signing_fee_minor_units: number;
      years: number;
    }
  | { decisionAction: "release-expired-player"; player_key: number }
  | {
      decisionAction: "sign-trialist" | "retain-trialist" | "release-trialist";
      trialist_key: string;
    };
export type ContractOutcome = {
  status: "agreed" | "rejected" | "failed" | "released";
  attempts: number;
  attempts_remaining: number;
  minimum_weekly_wage_minor_units: number | null;
  minimum_signing_fee_minor_units: number | null;
  agreed_weekly_wage_minor_units: number | null;
  agreed_contract_years: number | null;
  agreed_contract_games: number | null;
  message: string;
  player_name: string;
};
export type ClubDecision = {
  source_match_operation_id: string;
  weekly_operation_id: string;
  action: ClubDecisionInput["decisionAction"];
  cash_before_minor_units: number;
  cash_after_minor_units: number;
  ledger_entries: {
    tick: number;
    category: string;
    amount_minor_units: number;
    balance_minor_units: number;
    description: string;
  }[];
  expired_contract_count: number;
  pending_academy_review_count: number;
  player_key: number | null;
  player_present: boolean | null;
  contract: {
    weekly_wage_minor_units: number;
    expires_tick: number;
    renewal_status: string;
    renewal_attempts: number;
    youth_contract: boolean;
  } | null;
  contract_outcome: ContractOutcome | null;
  trialist_key: string | null;
  trialist_present: boolean | null;
  trialist: {
    trial_matches_remaining: number;
    trial_matches_completed: number;
    review_pending: false;
  } | null;
  new_player_key: number | null;
  academy_outcome: "signed" | "retained" | "released" | null;
};
export type DecisionStatus = {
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
export type DecisionResult = {
  resultingVersion: number;
  decision: ClubDecision;
};
export type NativeClubDecisions = ReturnType<typeof createNativeClubDecisions>;
const integer = (x: unknown, min = 0): x is number =>
  Number.isSafeInteger(x) && (x as number) >= min;
const record = (x: unknown): x is Record<string, unknown> =>
  typeof x === "object" && x !== null && !Array.isArray(x);
const exact = (x: Record<string, unknown>, keys: string[]) =>
  Object.keys(x).length === keys.length &&
  Object.keys(x).every((k) => keys.includes(k));
const text = (x: unknown, limit: number): x is string =>
  typeof x === "string" &&
  x.length > 0 &&
  new TextEncoder().encode(x).length <= limit;
const uuid = (x: unknown) =>
  typeof x === "string" &&
  /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-4[0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$/.test(
    x,
  );
const trialKey = (x: unknown) =>
  typeof x === "string" && /^[A-Za-z0-9._-]{1,50}$/.test(x);
const malformed = () =>
  new ApiRequestError(
    502,
    "The saved club decision could not be verified. No decision was resubmitted.",
  );
const changed = () =>
  new ApiRequestError(409, "The native account changed. Reopen the game.");
export function validateClubDecisionInput(
  x: unknown,
): asserts x is ClubDecisionInput {
  if (!record(x)) throw malformed();
  if (x.decisionAction === "renew") {
    if (
      !exact(x, [
        "decisionAction",
        "player_key",
        "weekly_wage_minor_units",
        "signing_fee_minor_units",
        "years",
      ]) ||
      !integer(x.player_key) ||
      !integer(x.weekly_wage_minor_units, 1) ||
      !integer(x.signing_fee_minor_units) ||
      !integer(x.years, 1) ||
      x.years > 5
    )
      throw malformed();
  } else if (x.decisionAction === "release-expired-player") {
    if (!exact(x, ["decisionAction", "player_key"]) || !integer(x.player_key))
      throw malformed();
  } else if (
    ["sign-trialist", "retain-trialist", "release-trialist"].includes(
      String(x.decisionAction),
    )
  ) {
    if (
      !exact(x, ["decisionAction", "trialist_key"]) ||
      !trialKey(x.trialist_key)
    )
      throw malformed();
  } else throw malformed();
}
export function validateClubDecision(x: unknown): ClubDecision {
  if (
    !record(x) ||
    !exact(x, [
      "source_match_operation_id",
      "weekly_operation_id",
      "action",
      "cash_before_minor_units",
      "cash_after_minor_units",
      "ledger_entries",
      "expired_contract_count",
      "pending_academy_review_count",
      "player_key",
      "player_present",
      "contract",
      "contract_outcome",
      "trialist_key",
      "trialist_present",
      "trialist",
      "new_player_key",
      "academy_outcome",
    ]) ||
    !uuid(x.source_match_operation_id) ||
    !uuid(x.weekly_operation_id) ||
    !integer(x.cash_before_minor_units, -Number.MAX_SAFE_INTEGER) ||
    !integer(x.cash_after_minor_units, -Number.MAX_SAFE_INTEGER) ||
    !integer(x.expired_contract_count) ||
    !integer(x.pending_academy_review_count) ||
    !Array.isArray(x.ledger_entries) ||
    x.ledger_entries.length > 1
  )
    throw malformed();
  if (["renew", "release-expired-player"].includes(String(x.action))) {
    if (
      ![
        x.trialist_key,
        x.trialist_present,
        x.trialist,
        x.new_player_key,
        x.academy_outcome,
      ].every((v) => v === null) ||
      !integer(x.player_key) ||
      typeof x.player_present !== "boolean" ||
      !record(x.contract_outcome)
    )
      throw malformed();
    const o = x.contract_outcome;
    if (
      !exact(o, [
        "status",
        "attempts",
        "attempts_remaining",
        "minimum_weekly_wage_minor_units",
        "minimum_signing_fee_minor_units",
        "agreed_weekly_wage_minor_units",
        "agreed_contract_years",
        "agreed_contract_games",
        "message",
        "player_name",
      ]) ||
      ![
        ...(x.action === "renew"
          ? ["agreed", "rejected", "failed"]
          : ["released"]),
      ].includes(String(o.status)) ||
      !integer(o.attempts) ||
      o.attempts > 3 ||
      !integer(o.attempts_remaining) ||
      o.attempts_remaining > 3 ||
      !text(o.message, 2048) ||
      !text(o.player_name, 256) ||
      ![
        "minimum_weekly_wage_minor_units",
        "minimum_signing_fee_minor_units",
        "agreed_weekly_wage_minor_units",
        "agreed_contract_games",
      ].every((k) => o[k] === null || integer(o[k])) ||
      !(
        o.agreed_contract_years === null ||
        (integer(o.agreed_contract_years, 1) && o.agreed_contract_years <= 5)
      )
    )
      throw malformed();
    if (
      x.action === "renew" &&
      (o.attempts < 1 || (o.status === "rejected" && o.attempts >= 3))
    )
      throw malformed();
    if (
      o.status === "agreed" &&
      o.agreed_contract_games !== Number(o.agreed_contract_years) * 52
    )
      throw malformed();
    const present = o.status === "agreed" || o.status === "rejected";
    if (x.player_present !== present) throw malformed();
    if (present) {
      const c = x.contract;
      if (
        !record(c) ||
        !exact(c, [
          "weekly_wage_minor_units",
          "expires_tick",
          "renewal_status",
          "renewal_attempts",
          "youth_contract",
        ]) ||
        !integer(c.weekly_wage_minor_units) ||
        !integer(c.expires_tick) ||
        !text(c.renewal_status, 100) ||
        !integer(c.renewal_attempts) ||
        c.renewal_attempts > 3 ||
        typeof c.youth_contract !== "boolean"
      )
        throw malformed();
      if (
        o.status === "agreed" &&
        (o.agreed_weekly_wage_minor_units === null ||
          o.agreed_contract_years === null ||
          o.agreed_contract_games === null ||
          c.weekly_wage_minor_units !== o.agreed_weekly_wage_minor_units ||
          c.renewal_status !== "agreed" ||
          c.renewal_attempts !== 0 ||
          o.attempts_remaining !== 0)
      )
        throw malformed();
      if (
        o.status === "rejected" &&
        (c.renewal_status !== "rejected" ||
          c.renewal_attempts !== o.attempts ||
          o.attempts_remaining !== 3 - o.attempts)
      )
        throw malformed();
    } else if (
      x.contract !== null ||
      o.attempts_remaining !== 0 ||
      (o.status === "failed" && o.attempts !== 3)
    )
      throw malformed();
    if (
      o.status !== "agreed" &&
      [
        o.agreed_weekly_wage_minor_units,
        o.agreed_contract_years,
        o.agreed_contract_games,
      ].some((v) => v !== null)
    )
      throw malformed();
  } else {
    if (
      !["sign-trialist", "retain-trialist", "release-trialist"].includes(
        String(x.action),
      ) ||
      ![x.player_key, x.player_present, x.contract, x.contract_outcome].every(
        (v) => v === null,
      ) ||
      !trialKey(x.trialist_key) ||
      x.trialist_present !== (x.action === "retain-trialist") ||
      x.academy_outcome !==
        (
          {
            "sign-trialist": "signed",
            "retain-trialist": "retained",
            "release-trialist": "released",
          } as Record<string, string>
        )[String(x.action)]
    )
      throw malformed();
    if (x.action === "retain-trialist") {
      if (
        !record(x.trialist) ||
        !exact(x.trialist, [
          "trial_matches_remaining",
          "trial_matches_completed",
          "review_pending",
        ]) ||
        !integer(x.trialist.trial_matches_remaining, 1) ||
        !integer(x.trialist.trial_matches_completed) ||
        x.trialist.review_pending !== false
      )
        throw malformed();
    } else if (x.trialist !== null) throw malformed();
    if (
      x.action === "sign-trialist"
        ? !integer(x.new_player_key)
        : x.new_player_key !== null
    )
      throw malformed();
  }
  if (x.ledger_entries.length === 0) {
    if (x.cash_before_minor_units !== x.cash_after_minor_units)
      throw malformed();
  } else {
    const e = x.ledger_entries[0];
    if (
      x.action !== "renew" ||
      !record(x.contract_outcome) ||
      x.contract_outcome.status !== "agreed" ||
      !record(e) ||
      !exact(e, [
        "tick",
        "category",
        "amount_minor_units",
        "balance_minor_units",
        "description",
      ]) ||
      !integer(e.tick) ||
      e.category !== "signing-on-fee" ||
      !integer(e.amount_minor_units, -Number.MAX_SAFE_INTEGER) ||
      e.amount_minor_units >= 0 ||
      !integer(e.balance_minor_units, -Number.MAX_SAFE_INTEGER) ||
      !text(e.description, 2048) ||
      e.balance_minor_units !== x.cash_after_minor_units ||
      BigInt(x.cash_before_minor_units) + BigInt(e.amount_minor_units) !==
        BigInt(x.cash_after_minor_units)
    )
      throw malformed();
  }
  return x as ClubDecision;
}
export function createNativeClubDecisions(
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
      throw new ApiRequestError(409, "Wait for the club decision check.");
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
      if (action === "checkClubDecisionReceipt" && raw.canContinue === true)
        keys.push("confirmationID");
      if (action === "resumeDecisionWithoutSubmission") keys.push("result");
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
          (action !== "checkClubDecisionReceipt" ||
            raw.phase !== "unknown" ||
            typeof raw.confirmationID !== "string" ||
            !/^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$/.test(raw.confirmationID)))
      )
        throw malformed();
      const reply = raw as DecisionStatus & { result?: DecisionResult };
      if (action === "resumeDecisionWithoutSubmission") {
        if (
          raw.phase !== "confirmed" ||
          !record(raw.result) ||
          !exact(raw.result, ["resultingVersion", "decision"]) ||
          !integer(raw.result.resultingVersion, 2) ||
          new TextEncoder().encode(JSON.stringify(raw.result)).length >
            16 * 1024 * 1024
        )
          throw malformed();
        reply.result = {
          resultingVersion: raw.result.resultingVersion,
          decision: validateClubDecision(raw.result.decision),
        };
      }
      return reply;
    } catch (error) {
      confirmation = undefined;
      if (error instanceof ApiRequestError) throw error;
      throw new ApiRequestError(
        503,
        "The club decision action could not be verified. Check saved club decision before continuing.",
      );
    } finally {
      pending = false;
    }
  }
  return {
    assertCurrent,
    status: (careerID: number) => action("careerDecisionStatus", careerID),
    async begin(
      careerID: number,
      expectedVersion: number,
      input: ClubDecisionInput,
    ) {
      confirmation = undefined;
      if (
        !integer(expectedVersion, 1) ||
        expectedVersion >= Number.MAX_SAFE_INTEGER
      )
        throw malformed();
      validateClubDecisionInput(input);
      return action("beginClubDecision", careerID, {
        expected_version: expectedVersion,
        ...input,
      });
    },
    async check(careerID: number) {
      confirmation = undefined;
      const reply = await action("checkClubDecisionReceipt", careerID);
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
          "Check saved club decision again before continuing.",
        );
      return action("confirmClubDecision", careerID, {
        confirmationID: saved.id,
      });
    },
    async resume(careerID: number) {
      return (await action("resumeDecisionWithoutSubmission", careerID))
        .result!;
    },
  };
}
