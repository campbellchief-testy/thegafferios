<?php

namespace App\Domain\Football;

final class FormationRoles
{
    public const SUPPORTED = [
        '4-4-2', '4-4-2-standard', '4-4-2-diamond', '4-4-2-wingers',
        '4-4-2-cf', '4-4-2-dm', '4-4-2-am',
        '4-2-3-1', '4-2-3-1-cf', '4-3-2-1', '4-3-2-1-cf',
        '4-3-3', '3-4-3-standard', '3-4-3-diamond',
        '3-5-2', '3-5-2-cf', '4-5-1', '5-3-2', '5-4-1',
    ];

    /** @return list<Position> */
    public static function for(string $formation): array
    {
        $backFour = [Position::LeftBack, Position::CentreBack, Position::CentreBack, Position::RightBack];

        return match ($formation) {
            '4-4-2-wingers' => [Position::Goalkeeper, ...$backFour, Position::LeftWing, Position::CentreMidfield, Position::CentreMidfield, Position::RightWing, Position::Striker, Position::Striker],
            '4-4-2-diamond' => [Position::Goalkeeper, ...$backFour, Position::DefensiveMidfield, Position::LeftMidfield, Position::RightMidfield, Position::AttackingMidfield, Position::CentreForward, Position::Striker],
            '4-4-2-cf' => [Position::Goalkeeper, ...$backFour, Position::LeftMidfield, Position::CentreMidfield, Position::CentreMidfield, Position::RightMidfield, Position::CentreForward, Position::CentreForward],
            '4-4-2-dm' => [Position::Goalkeeper, ...$backFour, Position::LeftMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::RightMidfield, Position::CentreForward, Position::Striker],
            '4-4-2-am' => [Position::Goalkeeper, ...$backFour, Position::LeftMidfield, Position::CentreMidfield, Position::AttackingMidfield, Position::RightMidfield, Position::CentreForward, Position::Striker],
            '4-3-3' => [Position::Goalkeeper, ...$backFour, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::LeftWing, Position::CentreForward, Position::RightWing],
            '3-4-3-standard' => [Position::Goalkeeper, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::LeftMidfield, Position::CentreMidfield, Position::CentreMidfield, Position::RightMidfield, Position::LeftWing, Position::CentreForward, Position::RightWing],
            '3-4-3-diamond' => [Position::Goalkeeper, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::DefensiveMidfield, Position::LeftMidfield, Position::RightMidfield, Position::AttackingMidfield, Position::LeftWing, Position::CentreForward, Position::RightWing],
            '3-5-2' => [Position::Goalkeeper, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::LeftMidfield, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::RightMidfield, Position::CentreForward, Position::Striker],
            '3-5-2-cf' => [Position::Goalkeeper, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::LeftMidfield, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::RightMidfield, Position::CentreForward, Position::CentreForward],
            '4-5-1' => [Position::Goalkeeper, ...$backFour, Position::LeftMidfield, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::RightMidfield, Position::Striker],
            '5-3-2' => [Position::Goalkeeper, Position::LeftBack, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::RightBack, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::CentreForward, Position::Striker],
            '5-4-1' => [Position::Goalkeeper, Position::LeftBack, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::RightBack, Position::LeftMidfield, Position::CentreMidfield, Position::CentreMidfield, Position::RightMidfield, Position::Striker],
            '4-2-3-1' => [Position::Goalkeeper, ...$backFour, Position::DefensiveMidfield, Position::DefensiveMidfield, Position::LeftWing, Position::AttackingMidfield, Position::RightWing, Position::Striker],
            '4-2-3-1-cf' => [Position::Goalkeeper, ...$backFour, Position::DefensiveMidfield, Position::DefensiveMidfield, Position::LeftWing, Position::AttackingMidfield, Position::RightWing, Position::CentreForward],
            '4-3-2-1' => [Position::Goalkeeper, ...$backFour, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::AttackingMidfield, Position::AttackingMidfield, Position::Striker],
            '4-3-2-1-cf' => [Position::Goalkeeper, ...$backFour, Position::CentreMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::AttackingMidfield, Position::AttackingMidfield, Position::CentreForward],
            default => [Position::Goalkeeper, ...$backFour, Position::LeftMidfield, Position::CentreMidfield, Position::CentreMidfield, Position::RightMidfield, Position::CentreForward, Position::Striker],
        };
    }
}
