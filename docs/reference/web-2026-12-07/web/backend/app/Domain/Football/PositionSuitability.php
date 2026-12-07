<?php

namespace App\Domain\Football;

final class PositionSuitability
{
    /** @return array{label: string, percent: int} */
    public static function assess(Position $natural, Position $assigned, ?string $formation = null, ?int $playerKey = null, ?string $skill = null): array
    {
        if ($natural === $assigned) {
            return ['label' => 'Natural', 'percent' => 100];
        }
        if ((str_starts_with($formation ?? '', '4-4-2') || str_starts_with($formation ?? '', '3-5-2'))
            && in_array($natural, [Position::CentreForward, Position::Striker], true)
            && in_array($assigned, [Position::CentreForward, Position::Striker], true)) {
            return ['label' => 'Natural', 'percent' => 100];
        }
        if ($natural === Position::Goalkeeper || $assigned === Position::Goalkeeper) {
            return ['label' => 'Unsuitable', 'percent' => 45];
        }
        if (self::isCentralCover($natural, $assigned)) {
            return self::centralCoverSuitability($playerKey, $skill);
        }
        $related = [
            [Position::LeftBack, Position::LeftMidfield, Position::LeftWing],
            [Position::RightBack, Position::RightMidfield, Position::RightWing],
            [Position::CentreBack, Position::CentreMidfield],
            [Position::CentreBack, Position::DefensiveMidfield, Position::CentreMidfield],
            [Position::CentreMidfield, Position::DefensiveMidfield, Position::AttackingMidfield],
            [Position::AttackingMidfield, Position::CentreForward],
            [Position::CentreForward, Position::Striker],
        ];
        foreach ($related as $family) {
            if (in_array($natural, $family, true) && in_array($assigned, $family, true)) {
                return ['label' => 'Accomplished', 'percent' => 90];
            }
        }
        if (self::unit($natural) === self::unit($assigned)) {
            return ['label' => 'Competent', 'percent' => 80];
        }
        $units = ['defence', 'midfield', 'attack'];
        if (abs(array_search(self::unit($natural), $units, true) - array_search(self::unit($assigned), $units, true)) === 1) {
            return ['label' => 'Makeshift', 'percent' => 65];
        }

        return ['label' => 'Unsuitable', 'percent' => 45];
    }

    private static function isCentralCover(Position $natural, Position $assigned): bool
    {
        $specialists = [Position::AttackingMidfield, Position::DefensiveMidfield];

        return ($natural === Position::CentreMidfield && in_array($assigned, $specialists, true))
            || ($assigned === Position::CentreMidfield && in_array($natural, $specialists, true));
    }

    /** @return array{label: string, percent: int} */
    private static function centralCoverSuitability(?int $playerKey, ?string $skill): array
    {
        $skillRank = match ($skill) {
            PlayerSkill::Ace->value => 10,
            PlayerSkill::Supremo->value => 8,
            PlayerSkill::Superb->value => 7,
            PlayerSkill::Excellent->value => 6,
            PlayerSkill::VeryGood->value => 5,
            PlayerSkill::Good->value => 4,
            PlayerSkill::NotBad->value => 3,
            PlayerSkill::Bad->value => 2,
            PlayerSkill::Terrible->value => 1,
            PlayerSkill::None->value => 0,
            default => 4,
        };
        $adaptability = $skillRank + ((($playerKey ?? 0) * 37 + 11) % 3) - 1;

        return match (true) {
            $adaptability >= 7 => ['label' => 'Accomplished', 'percent' => 90],
            $adaptability >= 4 => ['label' => 'Competent', 'percent' => 80],
            default => ['label' => 'Makeshift', 'percent' => 65],
        };
    }

    public static function unit(Position $position): string
    {
        return match ($position) {
            Position::Goalkeeper, Position::LeftBack, Position::RightBack, Position::CentreBack => 'defence',
            Position::LeftMidfield, Position::CentreMidfield, Position::RightMidfield, Position::DefensiveMidfield, Position::AttackingMidfield => 'midfield',
            default => 'attack',
        };
    }
}
