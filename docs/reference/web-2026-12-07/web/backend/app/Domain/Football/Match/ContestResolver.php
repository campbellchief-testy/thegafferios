<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\SeededRandom;

final class ContestResolver
{
    public function attackerWins(int $attackerStrength, int $defenderStrength, SeededRandom $rng): bool
    {
        $attackerStrength = max(1, $attackerStrength);
        $defenderStrength = max(1, $defenderStrength);

        return $rng->between(0, $attackerStrength + $defenderStrength - 1) < $attackerStrength;
    }
}
