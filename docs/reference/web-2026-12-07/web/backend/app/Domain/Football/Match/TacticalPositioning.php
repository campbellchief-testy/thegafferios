<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\Position;

final class TacticalPositioning
{
    private const ONSIDE_BUFFER_CM = 120;

    public function pressingLineAdvance(Position $role, bool $fullPitchPressure, bool $pushesForward): int
    {
        if (! $fullPitchPressure) {
            return 0;
        }

        $advance = match ($role) {
            Position::Goalkeeper => 0,
            Position::LeftBack, Position::RightBack, Position::CentreBack => 280,
            Position::DefensiveMidfield => 420,
            Position::LeftMidfield, Position::RightMidfield, Position::CentreMidfield => 560,
            default => 720,
        };

        return $pushesForward ? $advance : intdiv($advance, 2);
    }

    public function ballAttraction(
        Position $role,
        int $distanceRank,
        bool $ownsBall,
        bool $attacking,
        bool $fullPitchPressure,
        bool $defendingOwnHalf,
        bool $pushesForward,
    ): int {
        if ($role === Position::Goalkeeper) {
            return 5;
        }
        if ($ownsBall) {
            return 78;
        }
        if ($attacking) {
            return match (true) {
                $distanceRank === 0 => 42,
                $distanceRank <= 2 => 30,
                $distanceRank <= 4 => 21,
                default => 14,
            };
        }
        if ($fullPitchPressure) {
            $attraction = $pushesForward ? [74, 52, 36] : [54, 37, 25];

            return match (true) {
                $distanceRank === 0 => $attraction[0],
                $distanceRank === 1 => $attraction[1],
                $distanceRank <= 3 => $attraction[2],
                default => 13,
            };
        }
        if ($defendingOwnHalf) {
            return match (true) {
                $distanceRank === 0 => 55,
                $distanceRank === 1 => 34,
                $distanceRank <= 3 => 23,
                default => 13,
            };
        }

        $attraction = $pushesForward ? [30, 22, 16] : [14, 10, 8];

        return match (true) {
            $distanceRank === 0 => $attraction[0],
            $distanceRank === 1 => $attraction[1],
            $distanceRank <= 3 => $attraction[2],
            default => 8,
        };
    }

    /** @param list<int> $defenderTargets */
    public function defensiveLine(array $defenderTargets): int
    {
        sort($defenderTargets);
        $middle = intdiv(count($defenderTargets), 2);

        return count($defenderTargets) % 2 === 0
            ? intdiv($defenderTargets[$middle - 1] + $defenderTargets[$middle], 2)
            : $defenderTargets[$middle];
    }

    public function alignWithDefensiveLine(int $targetX, int $lineX, bool $offsideTrap): int
    {
        $tolerance = $offsideTrap ? 100 : 280;

        return max($lineX - $tolerance, min($lineX + $tolerance, $targetX));
    }

    /** @return array{x: int, y: int} */
    public function manMarkingPosition(
        int $baseX,
        int $baseY,
        int $opponentX,
        int $opponentY,
        Position $role,
        int $attackDirection,
    ): array {
        [$standOff, $maximumX, $maximumY] = match ($role) {
            Position::Goalkeeper => [0, 0, 0],
            Position::LeftBack, Position::CentreBack, Position::RightBack => [325, 800, 700],
            Position::DefensiveMidfield => [350, 1000, 850],
            Position::LeftMidfield, Position::CentreMidfield, Position::RightMidfield => [375, 1200, 1000],
            default => [400, 900, 900],
        };
        if ($role === Position::Goalkeeper) {
            return ['x' => $baseX, 'y' => $baseY];
        }
        $desiredX = $opponentX - $attackDirection * $standOff;

        return [
            'x' => Pitch::clampX(max($baseX - $maximumX, min($baseX + $maximumX, $desiredX))),
            'y' => Pitch::clampY(max($baseY - $maximumY, min($baseY + $maximumY, $opponentY))),
        ];
    }

    /** @param list<int> $opponentTargets */
    public function keepOnside(int $targetX, int $ballX, array $opponentTargets, int $attackDirection): int
    {
        if (count($opponentTargets) < 2) {
            return $targetX;
        }
        $halfway = intdiv(Pitch::LENGTH_CM, 2);
        if (($attackDirection === 1 && $targetX <= $halfway)
            || ($attackDirection === -1 && $targetX >= $halfway)) {
            return $targetX;
        }

        sort($opponentTargets);
        if ($attackDirection === 1) {
            $secondLastOpponent = $opponentTargets[count($opponentTargets) - 2];
            $onsideLine = max($ballX, $secondLastOpponent) - self::ONSIDE_BUFFER_CM;

            return min($targetX, $onsideLine);
        }

        $secondLastOpponent = $opponentTargets[1];
        $onsideLine = min($ballX, $secondLastOpponent) + self::ONSIDE_BUFFER_CM;

        return max($targetX, $onsideLine);
    }
}
