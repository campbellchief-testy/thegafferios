export function clampBidMillions(amount: number, maximum: number): number {
  return Math.min(maximum, Math.max(0.1, amount));
}

export function valuationMillions(valuationMinorUnits: number): number {
  return valuationMinorUnits / 100_000_000;
}

export function initialBidMillions(valuationMinorUnits: number): number {
  return Math.max(
    0.1,
    Math.ceil(valuationMillions(valuationMinorUnits) * 10) / 10,
  );
}

export function bidSliderMaximum(
  valuationMinorUnits: number,
  availableFundsMinorUnits: number,
): number {
  const valuation = valuationMillions(valuationMinorUnits);
  const available = availableFundsMinorUnits / 100_000_000;
  const maximumPremium = Math.ceil(valuation * 3 * 10) / 10;
  return Math.max(0.1, Math.min(available, maximumPremium));
}

export function adjustBidMillions(
  current: number,
  change: number,
  maximum: number,
): number {
  return clampBidMillions(Math.round((current + change) * 10) / 10, maximum);
}

export function canBidForPlayer(age: number): boolean {
  return age >= 18;
}

export function bidShouldOpenNegotiations(status?: string): boolean {
  return status === "contract_pending";
}

export function bidRejectionMessage(reason?: string): string {
  return reason === "transfer_fee"
    ? "Offer rejected: the selling club considers the transfer fee too low. Increase the bid and try again."
    : "Offer rejected: the selling club is not prepared to accept these terms. Improve the bid and try again.";
}
