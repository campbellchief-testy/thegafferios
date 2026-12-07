<?php

namespace App\Domain\Football;

final class ContractClock
{
    public const GAMES_PER_YEAR = 52;

    /** @param array<string, mixed> $world */
    public static function ensure(array &$world): void
    {
        $world['calendar']['contract_tick'] ??= max(
            0,
            ((int) ($world['calendar']['season'] ?? 1) - 1) * self::GAMES_PER_YEAR
                + max(0, min(self::GAMES_PER_YEAR - 1, (int) ($world['calendar']['week'] ?? 1) - 1)),
        );

        foreach ($world['players'] as &$player) {
            $player['contract'] ??= [];
            if (! isset($player['contract']['expires_tick'])) {
                $legacySeason = (int) ($player['contract']['expires_season'] ?? 0);
                $playerKey = (int) ($player['player_key'] ?? 0);
                $player['contract']['expires_tick'] = $legacySeason > 0
                    ? self::legacySeasonExpiryTick($legacySeason, $playerKey)
                    : self::current($world) + (2 + ($playerKey % 3)) * self::GAMES_PER_YEAR;
            }
            unset($player['contract']['expires_season']);
        }
        unset($player);
    }

    /** @param array<string, mixed> $world */
    public static function advance(array &$world): int
    {
        self::ensure($world);
        $world['calendar']['contract_tick'] = self::current($world) + 1;

        return self::current($world);
    }

    /** @param array<string, mixed> $world */
    public static function current(array $world): int
    {
        return (int) ($world['calendar']['contract_tick'] ?? 0);
    }

    /** @param array<string, mixed> $world */
    public static function expiryAfterYears(array $world, int $years): int
    {
        return self::current($world) + max(1, $years) * self::GAMES_PER_YEAR;
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $player
     */
    public static function gamesRemaining(array $world, array $player): int
    {
        return max(0, (int) ($player['contract']['expires_tick'] ?? self::current($world)) - self::current($world));
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $player
     */
    public static function isExpired(array $world, array $player): bool
    {
        return self::gamesRemaining($world, $player) === 0;
    }

    public static function legacySeasonExpiryTick(int $season, int $playerKey): int
    {
        return max(0, ($season - 1) * self::GAMES_PER_YEAR + 12 + ($playerKey % 40));
    }
}
