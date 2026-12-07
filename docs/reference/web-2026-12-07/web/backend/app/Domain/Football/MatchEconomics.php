<?php

namespace App\Domain\Football;

final class MatchEconomics
{
    public static function weeklyMatchdayIncome(int $attendance): int
    {
        return max(0, $attendance) * 600;
    }

    public static function weeklyTelevisionIncome(string $division): int
    {
        return match ($division) {
            'Euro Super League' => 165000000,
            'Premier League' => 90000000,
            'Championship' => 45000000,
            'League One' => 30000000,
            'League Two' => 24000000,
            default => 12000000,
        };
    }
}
