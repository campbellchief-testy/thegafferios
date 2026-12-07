<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\Position;

final class FormationShape
{
    /**
     * @param  array<string, string>  $tactics
     * @return array{x: int, y: int}
     */
    public function anchor(Position $role, int $occurrence, string $side, bool $attacking, array $tactics, bool $endsSwapped = false): array
    {
        [$ownX, $y] = match ($role) {
            Position::Goalkeeper => [600, 3400],
            Position::LeftBack => [2350, 1250],
            Position::RightBack => [2350, 5550],
            Position::CentreBack => [2350, [2450, 4350, 3400][$occurrence] ?? 3400],
            Position::DefensiveMidfield => [3850, $occurrence === 0 ? 2850 : 3950],
            Position::LeftMidfield => [5000, 1250],
            Position::RightMidfield => [5000, 5550],
            Position::CentreMidfield => [5100, [2200, 4600, 3400][$occurrence] ?? 3400],
            Position::AttackingMidfield => [6400, $occurrence === 0 ? 2800 : 4000],
            Position::LeftWing => [7350, 750],
            Position::RightWing => [7350, 6050],
            Position::CentreForward => [7900, $occurrence === 0 ? 2800 : 4000],
            Position::Striker => [8400, $occurrence === 0 ? 2600 : 4200],
        };
        if ($attacking) {
            $rolePush = match ($role) {
                Position::Goalkeeper => 0,
                Position::LeftBack, Position::RightBack, Position::CentreBack => 450,
                Position::DefensiveMidfield => 650,
                default => 900,
            };
            $ownX += $rolePush;
        }
        $ownX += $this->positioningOffset($role, ($tactics['positioning'] ?? 'stay-back') === 'push-forward');

        $startsOnLeft = ($side === 'home') !== $endsSwapped;

        return [
            'x' => Pitch::clampX($startsOnLeft ? $ownX : Pitch::LENGTH_CM - $ownX),
            'y' => Pitch::clampY($startsOnLeft ? $y : Pitch::WIDTH_CM - $y),
        ];
    }

    private function positioningOffset(Position $role, bool $pushForward): int
    {
        if ($pushForward) {
            return match ($role) {
                Position::Goalkeeper => 220,
                Position::LeftBack, Position::RightBack, Position::CentreBack => 400,
                Position::DefensiveMidfield => 450,
                Position::LeftMidfield, Position::RightMidfield, Position::CentreMidfield => 500,
                default => 350,
            };
        }

        return match ($role) {
            Position::Goalkeeper => -280,
            Position::LeftBack, Position::RightBack, Position::CentreBack => -350,
            Position::DefensiveMidfield => -300,
            Position::LeftMidfield, Position::RightMidfield, Position::CentreMidfield => -200,
            default => -100,
        };
    }
}
