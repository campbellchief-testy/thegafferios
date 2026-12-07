<?php

namespace App\Domain\Football;

final class HumanSquad
{
    public const MAIN_LIMIT = 25;

    public const TOTAL_LIMIT = 35;

    public const MAIN = 'main';

    public const RESERVE = 'reserve';

    /** @param array<string, mixed> $player */
    public static function isReserve(array $player): bool
    {
        return ($player['squad_status'] ?? self::MAIN) === self::RESERVE;
    }

    /**
     * @param  array<string, mixed>  $world
     * @return array{main: int, reserve: int, total: int}
     */
    public static function counts(array $world, ?int $clubKey = null): array
    {
        $clubKey ??= (int) $world['human_club_key'];
        $main = 0;
        $reserve = 0;

        foreach ($world['players'] as $player) {
            if ((int) $player['club_key'] !== $clubKey) {
                continue;
            }
            if (self::isReserve($player)) {
                $reserve++;
            } else {
                $main++;
            }
        }

        return ['main' => $main, 'reserve' => $reserve, 'total' => $main + $reserve];
    }

    /** @param array<string, mixed> $world */
    public static function statusForNewSigning(array $world): string
    {
        $counts = self::counts($world);
        if ($counts['total'] >= self::TOTAL_LIMIT) {
            throw new \DomainException('The club squad is full. You may have up to 35 players across the main and reserve squads.');
        }

        return $counts['main'] >= self::MAIN_LIMIT ? self::RESERVE : self::MAIN;
    }

    /** @param array<string, mixed> $world */
    public static function move(array &$world, int $playerKey, string $status): void
    {
        if (! in_array($status, [self::MAIN, self::RESERVE], true)) {
            throw new \DomainException('Choose either the main squad or reserve squad.');
        }

        $human = (int) $world['human_club_key'];
        $playerIndex = array_find_key(
            $world['players'],
            fn (array $player): bool => (int) $player['player_key'] === $playerKey,
        );
        if (! is_int($playerIndex) || (int) $world['players'][$playerIndex]['club_key'] !== $human) {
            throw new \DomainException('Only a player at your current club can change squads.');
        }
        if (! ($world['players'][$playerIndex]['registered'] ?? true)) {
            throw new \DomainException('Only a registered player can change squads.');
        }
        if (($world['players'][$playerIndex]['squad_status'] ?? self::MAIN) === $status) {
            throw new \DomainException($status === self::MAIN
                ? 'The player is already in the main squad.'
                : 'The player is already in the reserve squad.');
        }
        if ($status === self::MAIN && self::counts($world)['main'] >= self::MAIN_LIMIT) {
            throw new \DomainException('The main squad is full. Move a player to the reserves before adding another to the 25-player main squad.');
        }

        $world['players'][$playerIndex]['squad_status'] = $status;
    }

    /** @param array<string, mixed> $world */
    public static function restoreMainSquad(array &$world, int $clubKey): void
    {
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] === $clubKey) {
                unset($player['squad_status']);
            }
        }
        unset($player);
    }
}
