<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\SeededRandom;

final class DisciplineResolver
{
    /** @return array{outcome: string, stop_play: bool} */
    public function resolveContact(SeededRandom $rng, bool $inPenaltyArea, int $existingYellowCards = 0): array
    {
        $roll = $rng->between(0, 255);
        if ($roll >= 32) {
            return ['outcome' => 'legal', 'stop_play' => false];
        }
        if ($roll < 5) {
            return ['outcome' => $existingYellowCards > 0 ? 'second-yellow' : 'yellow-card', 'stop_play' => true];
        }
        if ($roll === 5) {
            return ['outcome' => 'red-card', 'stop_play' => true];
        }
        if ($roll < 11) {
            return ['outcome' => 'advantage', 'stop_play' => false];
        }

        return ['outcome' => $inPenaltyArea ? 'penalty' : 'foul', 'stop_play' => true];
    }
}
