<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\SeededRandom;

final class ActionSelector
{
    /**
     * @param  array<string, int>  $tacticWeights
     * @param  array<string, int>  $effectiveStrengths
     * @param  list<OpenPlayAction>  $legalActions
     */
    public function select(array $tacticWeights, array $effectiveStrengths, array $legalActions, SeededRandom $rng): OpenPlayAction
    {
        if ($legalActions === []) {
            throw new \InvalidArgumentException('At least one legal action is required.');
        }

        $weighted = [];
        $total = 0;
        foreach ($legalActions as $action) {
            $weight = max(0, ($tacticWeights[$action->value] ?? 1) * ($effectiveStrengths[$action->value] ?? 1));
            if ($weight === 0) {
                continue;
            }
            $total += $weight;
            $weighted[] = [$action, $total];
        }

        if ($total === 0) {
            return $legalActions[0];
        }

        $roll = $rng->between(1, $total);
        foreach ($weighted as [$action, $ceiling]) {
            if ($roll <= $ceiling) {
                return $action;
            }
        }

        return $legalActions[array_key_last($legalActions)];
    }
}
