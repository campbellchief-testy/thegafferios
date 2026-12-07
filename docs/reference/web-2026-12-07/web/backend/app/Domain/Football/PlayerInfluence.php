<?php

namespace App\Domain\Football;

final class PlayerInfluence
{
    public const TOP_EXPERIENCE = 225;

    /** @param array<string, mixed> $player */
    public static function experience(array $player): int
    {
        if (Journeyman::is($player)) {
            return 255;
        }

        return isset($player['experience'])
            ? max(0, min(255, (int) $player['experience']))
            : self::experienceFor($player);
    }

    /** @param array<string, mixed> $player */
    public static function leadership(array $player): int
    {
        if (Journeyman::is($player)) {
            return 255;
        }

        return isset($player['leadership'])
            ? max(0, min(255, (int) $player['leadership']))
            : self::leadershipFor($player);
    }

    /** @param list<array<string, mixed>> $players */
    public static function teamRatingModifier(array $players): int
    {
        if ($players === []) {
            return 0;
        }

        $experience = array_map(self::experience(...), $players);
        $leadership = array_map(self::leadership(...), $players);
        $influence = (int) round(
            self::average($experience) * .45
            + self::average($leadership) * .25
            + max($experience) * .20
            + max($leadership) * .10,
        );

        return match (true) {
            $influence >= 205 => 2,
            $influence >= 160 => 1,
            $influence < 70 => -2,
            $influence < 105 => -1,
            default => 0,
        };
    }

    /** @param array<string, mixed> $player */
    public static function confidenceChange(array $player, int $change): int
    {
        if ($change === 0) {
            return 0;
        }

        $experience = self::experience($player);
        $scale = max(45, 105 - intdiv($experience, 4));
        $adjusted = max(1, (int) round(abs($change) * $scale / 100));

        if ($change > 0
            && $experience >= self::TOP_EXPERIENCE
            && (int) ($player['confidence'] ?? 128) >= 205) {
            $adjusted = max(1, intdiv($adjusted, 3));
        }

        return $change > 0 ? $adjusted : -$adjusted;
    }

    /** @param array<string, mixed> $player */
    private static function experienceFor(array $player): int
    {
        $age = max(14, min(31, (int) ($player['age'] ?? 14)));
        $maturity = (int) round(($age - 14) * 211 / 17);
        $variation = self::stableValue($player, 'experience', 21) - 10;
        $earlyMaturity = WunderKid::is($player)
            ? (int) round(max(0, 31 - $age) * 70 / 17)
            : 0;

        return max(12, min(245, 24 + $maturity + $variation + $earlyMaturity));
    }

    /** @param array<string, mixed> $player */
    private static function leadershipFor(array $player): int
    {
        $age = max(14, min(27, (int) ($player['age'] ?? 14)));
        $ceiling = 90 + self::stableValue($player, 'leadership', 151);
        $earlyMaturity = WunderKid::is($player)
            ? (int) round(max(0, 27 - $age) * 55 / 13)
            : 0;

        return min(245, 20 + (int) round(($ceiling - 20) * ($age - 14) / 13) + $earlyMaturity);
    }

    /** @param array<string, mixed> $player */
    private static function stableValue(array $player, string $stream, int $range): int
    {
        $identity = (int) ($player['assessment_seed'] ?? $player['player_key'] ?? 0);
        $hash = hexdec(substr(hash('sha256', $stream.':'.$identity), 0, 8));

        return (int) ($hash % $range);
    }

    /** @param list<int> $values */
    private static function average(array $values): int
    {
        return (int) round(array_sum($values) / count($values));
    }
}
