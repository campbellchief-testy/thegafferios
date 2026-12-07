<?php

namespace App\Domain\Football;

final class PlayerValuation
{
    public const MARKET_MULTIPLIER = 2;

    /** @param array<string, mixed> $player */
    public static function forPlayer(array $player): int
    {
        $skill = (string) ($player['skill'] ?? PlayerSkill::fromRating((int) $player['ability'])->value);
        [$minimumAbility, $maximumAbility, $floor, $ceiling] = match ($skill) {
            PlayerSkill::Ace->value => [230, 255, 1000000000, 1250000000],
            PlayerSkill::Supremo->value => [205, 229, 800000000, 950000000],
            PlayerSkill::Superb->value => [180, 204, 500000000, 650000000],
            PlayerSkill::Excellent->value => [155, 179, 320000000, 450000000],
            PlayerSkill::VeryGood->value => [130, 154, 140000000, 240000000],
            PlayerSkill::Good->value => [105, 129, 70000000, 130000000],
            PlayerSkill::NotBad->value => [80, 104, 30000000, 65000000],
            PlayerSkill::Bad->value => [55, 79, 10000000, 28000000],
            PlayerSkill::Terrible->value => [25, 54, 1000000, 9000000],
            default => [0, 24, 100000, 900000],
        };
        $ability = max($minimumAbility, min($maximumAbility, (int) $player['ability']));
        $value = $floor + intdiv(
            ($ceiling - $floor) * ($ability - $minimumAbility),
            max(1, $maximumAbility - $minimumAbility),
        );
        $ageBasisPoints = match (true) {
            (int) $player['age'] <= 20 => 9000,
            (int) $player['age'] <= 29 => 10000,
            (int) $player['age'] === 30 => 9200,
            (int) $player['age'] === 31 => 8400,
            (int) $player['age'] === 32 => 7600,
            (int) $player['age'] === 33 => 6800,
            (int) $player['age'] === 34 => 6000,
            default => 5000,
        };

        return max(
            100000 * self::MARKET_MULTIPLIER,
            intdiv($value * $ageBasisPoints, 10000) * self::MARKET_MULTIPLIER,
        );
    }
}
