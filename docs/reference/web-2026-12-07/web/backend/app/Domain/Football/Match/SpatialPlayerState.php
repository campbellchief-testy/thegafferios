<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\Position;

final class SpatialPlayerState
{
    public function __construct(
        public readonly int $playerKey,
        public readonly string $side,
        public Position $assignedRole,
        public int $x,
        public int $y,
        public int $targetX,
        public int $targetY,
        public int $energy = 255,
        public int $state = 0,
        public bool $dismissed = false,
        public int $impairment = 0,
        public ?int $markingTargetKey = null,
    ) {}

    public function active(): bool
    {
        return ! $this->dismissed;
    }
}
