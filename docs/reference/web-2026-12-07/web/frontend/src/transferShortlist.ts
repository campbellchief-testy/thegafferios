export type ShortlistCosts = {
  fee: number;
  transfer_budget_charge?: number;
  weekly_wage: number;
  signing_fee: number;
  agent_fee: number;
  years: number;
  reserved_fee: number;
};

type SigningFinances = {
  cash_minor_units: number;
  transfer_budget_minor_units: number;
  reserved_transfer_funds_minor_units: number;
  available_wage_budget_minor_units: number;
};

export function shortlistBudgetAfter(
  costs: ShortlistCosts,
  finance: SigningFinances,
) {
  const upfront = costs.fee + costs.signing_fee + costs.agent_fee;
  const cashAfter = finance.cash_minor_units - upfront;
  const transferBudgetAfter =
    finance.transfer_budget_minor_units -
    (costs.transfer_budget_charge ?? costs.fee);
  const otherReservations = Math.max(
    0,
    finance.reserved_transfer_funds_minor_units - costs.reserved_fee,
  );
  return {
    upfront,
    commitment: upfront + costs.weekly_wage * costs.years * 52,
    cashAfter,
    transferBudgetAfter,
    fundsAfter: Math.min(cashAfter, transferBudgetAfter) - otherReservations,
    wageRoomAfter:
      finance.available_wage_budget_minor_units - costs.weekly_wage,
  };
}
