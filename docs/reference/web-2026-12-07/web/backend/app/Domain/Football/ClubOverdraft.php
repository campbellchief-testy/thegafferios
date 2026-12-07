<?php

namespace App\Domain\Football;

final class ClubOverdraft
{
    public const TICKS_PER_MONTH = 4;

    public const MONTHLY_INTEREST_RATE_PER_THOUSAND = 15;

    /** @param array<string, mixed> $world */
    public static function limitForClub(array $world, int $clubKey): int
    {
        $club = $world['clubs'][$clubKey];
        $reputation = ClubReputation::tryFrom((string) ($club['reputation'] ?? ''))
            ?? ClubReputation::Minnow;
        $baseLimit = match ($reputation) {
            ClubReputation::World => 1500000000,
            ClubReputation::Continental => 1000000000,
            ClubReputation::National => 700000000,
            ClubReputation::Regional => 250000000,
            ClubReputation::Local => 125000000,
            ClubReputation::Obscure => 50000000,
            ClubReputation::Minnow => 10000000,
        };
        $random = SeededRandom::named(
            (int) ($world['base_seed'] ?? 1),
            'club-overdraft-'.$clubKey,
        );
        $variedLimit = intdiv($baseLimit * $random->between(950, 1050), 1000);
        $rounding = match (true) {
            $variedLimit >= 100000000 => 10000000,
            $variedLimit >= 10000000 => 5000000,
            default => 1000000,
        };

        return max(10000000, intdiv($variedLimit + intdiv($rounding, 2), $rounding) * $rounding);
    }

    public static function interestCharge(int $cashMinorUnits): int
    {
        if ($cashMinorUnits >= 0) {
            return 0;
        }

        return intdiv(
            abs($cashMinorUnits) * self::MONTHLY_INTEREST_RATE_PER_THOUSAND + 999,
            1000,
        );
    }
}
