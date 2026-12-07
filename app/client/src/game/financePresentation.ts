const clubLedgerCategoryLabels: Record<string, string> = {
  "opening-balance": "Opening balance",
  wages: "Player wages",
  "gate-and-commercial": "Matchday revenue",
  "television-income": "Broadcasting income",
  "operating-costs": "Club running costs",
  "transfer-fee": "Player purchase",
  "signing-on-fee": "Signing-on fee",
  "agent-fee": "Agent fee",
  "contract-release": "Contract settlement",
  "release-compensation": "Training compensation",
  "player-sale": "Player sale",
  "chairman-player-sale": "Board-approved player sale",
  "forced-player-sale": "Board-enforced player sale",
  "chairman-contribution": "Chairman investment",
  "chairman-cash-injection": "Chairman investment",
  "board-budget-reduction": "Board budget adjustment",
  "board-recapitalisation": "Board refinancing",
  "overdraft-interest": "Bank interest",
  "stadium-commitment": "Stadium improvements",
  "market-revaluation": "Financial adjustment",
};

export function clubLedgerCategoryLabel(category: string): string {
  return (
    clubLedgerCategoryLabels[category] ??
    category
      .replaceAll("-", " ")
      .replace(/\b\w/g, (letter) => letter.toUpperCase())
  );
}

export function wageRoomAfterRenewal(
  availableWageRoom: number,
  currentWage: number,
  proposedWage: number,
): number {
  return availableWageRoom - (proposedWage - currentWage);
}
