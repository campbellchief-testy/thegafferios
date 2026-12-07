<?php

namespace App\Domain\Football;

final class NewSeasonTransferAllocation
{
    /**
     * @param  array<string, mixed>  $world
     * @return array{budget_minor_units: int, proposed_budget_minor_units: int, chairman_cash_input_minor_units: int, decision: string}
     */
    public static function apply(array &$world, int $proposedBudget): array
    {
        $economy = &$world['economy'];
        $club = $world['clubs'][(int) $world['human_club_key']];
        $previousCash = (int) $economy['cash_minor_units'];
        $proposedBudget = max(0, $proposedBudget);
        $cashInput = 0;
        $decision = 'existing-funds';
        $budget = $proposedBudget;

        if ($previousCash < $proposedBudget) {
            if (self::chairmanWillInject($club)) {
                $cashInput = $proposedBudget - $previousCash;
                $economy['cash_minor_units'] = $proposedBudget;
                $decision = 'chairman-cash-injection';
                $economy['ledger'][] = [
                    'tick' => (int) $economy['market_tick'],
                    'category' => 'chairman-cash-injection',
                    'amount_minor_units' => $cashInput,
                    'balance_minor_units' => $proposedBudget,
                    'description' => 'Chairman cash input to fund the new-season transfer budget',
                ];
            } else {
                $budget = max(0, $previousCash);
                $decision = 'budget-reduced';
                $economy['ledger'][] = [
                    'tick' => (int) $economy['market_tick'],
                    'category' => 'board-budget-reduction',
                    'amount_minor_units' => 0,
                    'balance_minor_units' => $previousCash,
                    'description' => 'The board reduced the new-season transfer budget to match available club funds',
                ];
            }
        }

        $economy['transfer_budget_minor_units'] = $budget;

        return [
            'budget_minor_units' => $budget,
            'proposed_budget_minor_units' => $proposedBudget,
            'chairman_cash_input_minor_units' => $cashInput,
            'decision' => $decision,
        ];
    }

    /** @param array<string, mixed> $club */
    private static function chairmanWillInject(array $club): bool
    {
        $reputation = ClubReputation::tryFrom((string) ($club['reputation'] ?? '')) ?? ClubReputation::Local;
        if (in_array($reputation, [ClubReputation::World, ClubReputation::Continental], true)) {
            return true;
        }

        $profile = is_array($club['chairman_profile'] ?? null)
            ? $club['chairman_profile']
            : ChairmanProfile::forClub((string) ($club['source_name'] ?? $club['name'] ?? 'Unknown'));
        $ambition = (int) ($profile['ambition'] ?? 50);
        $prudence = (int) ($profile['prudence'] ?? 50);
        $requiredAmbitionAdvantage = match ($reputation) {
            ClubReputation::National => 0,
            ClubReputation::Regional => 15,
            ClubReputation::Local => 25,
            ClubReputation::Obscure => 35,
            ClubReputation::Minnow => 45,
        };

        return $ambition - $prudence >= $requiredAmbitionAdvantage;
    }
}
