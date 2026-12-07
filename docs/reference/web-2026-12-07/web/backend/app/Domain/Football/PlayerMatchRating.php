<?php

namespace App\Domain\Football;

final class PlayerMatchRating
{
    public static function calculate(
        int $involvements,
        int $goals,
        int $assists,
        int $result,
        int $teamGoalsAgainst,
        bool $defensivePlayer,
        bool $cleanSheet,
        int $yellowCards,
        int $redCards,
    ): int {
        $rating = 65
            + min(15, $involvements * 2)
            + ($goals * 10)
            + ($assists * 6)
            + match ($result) {
                1 => 2,
                0 => 0,
                default => -2,
            }
        - ($defensivePlayer ? min(8, $teamGoalsAgainst * 2) : 0)
        + ($defensivePlayer && $cleanSheet ? 5 : 0)
        - ($yellowCards * 2)
        - ($redCards * 10);

        return max(10, min(100, $rating));
    }
}
