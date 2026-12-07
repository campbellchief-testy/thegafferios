<?php

namespace App\Domain\Football;

final class WunderKid
{
    /** @param array<string, mixed> $player */
    public static function is(array $player): bool
    {
        return ($player['talent_tag'] ?? null) === 'Wunder Kid'
            || in_array($player['development_profile'] ?? null, ['late-superstar', 'wunder-kid'], true);
    }

    /** @param array<string, mixed> $player */
    public static function matchAbility(array $player): int
    {
        $ability = (int) ($player['ability'] ?? 0);
        if (! self::is($player)) {
            return $ability;
        }

        $potential = max($ability, (int) ($player['potential'] ?? 255));
        $uplift = max(20, intdiv($potential - $ability, 4));

        return min(255, $ability + $uplift);
    }
}
