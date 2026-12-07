<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\SeededRandom;

final class AttemptResolver
{
    public function __construct(private readonly ContestResolver $contests) {}

    public function resolve(
        int $attemptStrength,
        int $blockStrength,
        int $accuracyStrength,
        int $goalkeeperStrength,
        SeededRandom $rng,
        bool $valid = true,
        bool $deflectionCanBecomeOwnGoal = false,
    ): AttemptOutcome {
        if (! $this->contests->attackerWins($attemptStrength, $blockStrength, $rng)) {
            if ($rng->between(0, 4) === 0) {
                if ($deflectionCanBecomeOwnGoal && $rng->between(0, 15) === 0) {
                    return $valid ? AttemptOutcome::OwnGoal : AttemptOutcome::Deflected;
                }

                return AttemptOutcome::Deflected;
            }

            return AttemptOutcome::Blocked;
        }

        $accuracyRoll = $rng->between(0, max(1, $accuracyStrength + 63) - 1);
        if ($accuracyRoll >= $accuracyStrength) {
            return match ($rng->between(0, 11)) {
                0 => AttemptOutcome::Post,
                1 => AttemptOutcome::Crossbar,
                2, 3, 4, 5 => AttemptOutcome::Over,
                default => AttemptOutcome::Wide,
            };
        }

        if (! $this->contests->attackerWins($attemptStrength, $goalkeeperStrength, $rng)) {
            return AttemptOutcome::Saved;
        }

        return $valid ? AttemptOutcome::Goal : AttemptOutcome::Saved;
    }
}
