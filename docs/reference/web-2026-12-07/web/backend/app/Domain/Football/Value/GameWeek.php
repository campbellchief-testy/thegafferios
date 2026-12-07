<?php

namespace App\Domain\Football\Value;

final readonly class GameWeek
{
    public function __construct(public int $value)
    {
        if ($value < 1 || $value > 52) {
            throw new \InvalidArgumentException('Game week must be between 1 and 52.');
        }
    }
}
