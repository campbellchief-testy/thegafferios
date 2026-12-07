<?php

namespace App\Domain\Football;

final class ClubFinancialPackage
{
    public const TRANSFER_MARKET_MULTIPLIER = 2;

    public const OPENING_TRANSFER_BUDGET_PERCENT = 25;

    /** @param array<string, mixed> $world
     * @return array{balance_minor_units: int, transfer_budget_minor_units: int, available_transfer_funds_minor_units: int, wage_budget_minor_units: int, available_wage_budget_minor_units: int, weekly_payroll_minor_units: int, overdraft_limit_minor_units: int}
     */
    public static function forClub(array $world, int $clubKey): array
    {
        $club = $world['clubs'][$clubKey];
        $division = current(array_filter(
            $world['divisions'],
            fn (array $candidate): bool => $candidate['name'] === $club['division'],
        ));
        $divisionClubKeys = is_array($division) ? $division['clubs'] : [$clubKey];
        $rank = max(1, (int) ($world['tables'][$clubKey]['rank'] ?? self::initialDivisionRank($world['clubs'], $clubKey, (string) $club['division'])));
        $divisionSize = count($divisionClubKeys);
        $overallRank = self::initialOverallRank($world['clubs'], $clubKey);
        $transferBudget = match (true) {
            ($world['calendar']['tick'] ?? 0) !== 0 => self::transferBudget(
                $club['division'],
                $rank,
                $divisionSize,
                $overallRank,
                count($world['clubs']),
            ),
            is_int($club['opening_transfer_budget_minor_units'] ?? null) => $club['opening_transfer_budget_minor_units'],
            default => self::openingTransferBudget(
                $club['division'],
                $rank,
                $divisionSize,
                $overallRank,
                count($world['clubs']),
            ),
        };
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $clubKey),
        ));
        $wageBudget = max(500000, intdiv($weeklyPayroll * 23, 20));

        return [
            'balance_minor_units' => intdiv($transferBudget * 3, 2),
            'transfer_budget_minor_units' => $transferBudget,
            'available_transfer_funds_minor_units' => $transferBudget,
            'wage_budget_minor_units' => $wageBudget,
            'available_wage_budget_minor_units' => $wageBudget - $weeklyPayroll,
            'weekly_payroll_minor_units' => $weeklyPayroll,
            'overdraft_limit_minor_units' => ClubOverdraft::limitForClub($world, $clubKey),
        ];
    }

    public static function transferBudget(string $division, int $rank, int $divisionSize, ?int $overallRank = null, ?int $overallSize = null): int
    {
        [$topBudget, $bottomBudget] = match ($division) {
            'Euro Super League' => [12000000000, 4000000000],
            'Premier League' => [9000000000, 1500000000],
            'Championship' => [2800000000, 600000000],
            'League One' => [900000000, 150000000],
            default => [250000000, 20000000],
        };
        $rank = min(max(1, $rank), max(1, $divisionSize));
        if ($division === 'Premier League' && $rank <= 4) {
            $divisionBudget = intdiv($topBudget * [100, 92, 84, 76][$rank - 1], 100);
        } elseif ($division === 'Premier League') {
            $remaining = max(0, $divisionSize - $rank);
            $placesBelowTopFour = max(1, $divisionSize - 5);
            $fifthBudget = intdiv($topBudget * 52, 100);
            $divisionBudget = $bottomBudget + intdiv(
                ($fifthBudget - $bottomBudget) * $remaining * $remaining,
                $placesBelowTopFour * $placesBelowTopFour,
            );
        } else {
            $remaining = max(0, $divisionSize - $rank);
            $span = max(1, $divisionSize - 1);
            $divisionBudget = $bottomBudget + intdiv(
                ($topBudget - $bottomBudget) * $remaining * $remaining,
                $span * $span,
            );
        }

        if ($overallRank === null || $overallSize === null || $overallSize < 2) {
            return $divisionBudget * self::TRANSFER_MARKET_MULTIPLIER;
        }
        $overallRank = min(max(1, $overallRank), $overallSize);
        $overallPercent = 92 + intdiv(16 * ($overallSize - $overallRank), $overallSize - 1);

        return intdiv($divisionBudget * $overallPercent, 100) * self::TRANSFER_MARKET_MULTIPLIER;
    }

    public static function openingTransferBudget(
        string $division,
        int $rank,
        int $divisionSize,
        ?int $overallRank = null,
        ?int $overallSize = null,
    ): int {
        return intdiv(
            self::transferBudget($division, $rank, $divisionSize, $overallRank, $overallSize)
                * self::OPENING_TRANSFER_BUDGET_PERCENT,
            100,
        );
    }

    /**
     * Opening financial rank follows club stature rather than source-data order.
     *
     * @param  list<array<string, mixed>>  $clubs
     */
    public static function initialDivisionRank(array $clubs, int $clubKey, string $division): int
    {
        $divisionClubs = array_values(array_filter(
            $clubs,
            fn (array $club): bool => (string) $club['division'] === $division,
        ));
        usort($divisionClubs, fn (array $left, array $right): int => self::financialStanding($left) <=> self::financialStanding($right));
        $position = array_find_key($divisionClubs, fn (array $club): bool => (int) $club['club_key'] === $clubKey);

        return is_int($position) ? $position + 1 : count($divisionClubs);
    }

    /**
     * @param  list<array<string, mixed>>  $clubs
     */
    public static function initialOverallRank(array $clubs, int $clubKey): int
    {
        usort($clubs, fn (array $left, array $right): int => self::financialStanding($left) <=> self::financialStanding($right));
        $position = array_find_key($clubs, fn (array $club): bool => (int) $club['club_key'] === $clubKey);

        return is_int($position) ? $position + 1 : count($clubs);
    }

    /** @param array<string, mixed> $club
     * @return array{int, int, int}
     */
    private static function financialStanding(array $club): array
    {
        $reputation = ClubReputation::tryFrom((string) ($club['reputation'] ?? ''));
        $reputationRank = match ($reputation) {
            ClubReputation::World => 0,
            ClubReputation::Continental => 1,
            ClubReputation::National => 2,
            ClubReputation::Regional => 3,
            ClubReputation::Local => 4,
            ClubReputation::Obscure => 5,
            default => 6,
        };

        return [$reputationRank, -(int) $club['strength'], (int) $club['club_key']];
    }
}
