<?php

namespace App\Domain\Football;

final class PlayerWage
{
    public const YOUTH_WEEKLY_WAGE_MINOR_UNITS = 25000;

    /** @param array<string, mixed> $player */
    public static function forPlayer(array $player): int
    {
        if ((int) ($player['age'] ?? 18) < 18) {
            return self::YOUTH_WEEKLY_WAGE_MINOR_UNITS;
        }

        $skill = (string) ($player['skill'] ?? PlayerSkill::fromRating((int) $player['ability'])->value);
        [$minimumAbility, $maximumAbility, $floor, $ceiling] = match ($skill) {
            PlayerSkill::Ace->value => [230, 255, 7500000, 10000000],
            PlayerSkill::Supremo->value => [205, 229, 5000000, 7500000],
            PlayerSkill::Superb->value => [180, 204, 3000000, 5000000],
            PlayerSkill::Excellent->value => [155, 179, 1800000, 3000000],
            PlayerSkill::VeryGood->value => [130, 154, 800000, 1400000],
            PlayerSkill::Good->value => [105, 129, 400000, 800000],
            PlayerSkill::NotBad->value => [80, 104, 200000, 400000],
            PlayerSkill::Bad->value => [55, 79, 100000, 200000],
            PlayerSkill::Terrible->value => [25, 54, 50000, 100000],
            default => [0, 24, 25000, 50000],
        };
        $ability = max($minimumAbility, min($maximumAbility, (int) $player['ability']));

        return $floor + intdiv(
            ($ceiling - $floor) * ($ability - $minimumAbility),
            max(1, $maximumAbility - $minimumAbility),
        );
    }
}
