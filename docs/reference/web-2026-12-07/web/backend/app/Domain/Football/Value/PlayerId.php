<?php

namespace App\Domain\Football\Value;

final readonly class PlayerId
{
    public function __construct(public int $value)
    {
        if ($value < 0) {
            throw new \InvalidArgumentException('Player ID cannot be negative.');
        }
    }
}
