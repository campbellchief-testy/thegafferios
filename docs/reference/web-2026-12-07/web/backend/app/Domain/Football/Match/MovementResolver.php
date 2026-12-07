<?php

namespace App\Domain\Football\Match;

final class MovementResolver
{
    public function move(SpatialPlayerState $player, int $fitness, bool $sprinting = false, bool $manMarking = false): int
    {
        if (! $player->active()) {
            return 0;
        }
        $distance = Pitch::distance($player->x, $player->y, $player->targetX, $player->targetY);
        if ($distance === 0) {
            return 0;
        }
        $energyFactor = 128 + intdiv($player->energy, 2);
        $fitnessFactor = 128 + intdiv(max(0, min(255, $fitness)), 2);
        $impairmentFactor = max(96, 256 - $player->impairment);
        $baseStep = $sprinting ? 48 : 32;
        $maximumStep = max(12, intdiv($baseStep * $energyFactor * $fitnessFactor * $impairmentFactor, 256 ** 3));
        $step = min($distance, $maximumStep);
        $player->x = Pitch::clampX($player->x + intdiv(($player->targetX - $player->x) * $step, $distance));
        $player->y = Pitch::clampY($player->y + intdiv(($player->targetY - $player->y) * $step, $distance));
        $cost = max(1, intdiv($step, 20)) + (int) $sprinting + (int) $manMarking;
        $player->energy = max(0, $player->energy - $cost);

        return $step;
    }
}
