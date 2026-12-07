<?php

namespace App\Domain\Football\Value;

final readonly class ClubId
{
    public function __construct(public int $value)
    {
        if ($value < 0) {
            throw new \InvalidArgumentException('Club ID cannot be negative.');
        }
    }
}
