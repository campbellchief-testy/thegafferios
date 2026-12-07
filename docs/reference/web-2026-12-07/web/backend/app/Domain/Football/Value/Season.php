<?php

namespace App\Domain\Football\Value;

final readonly class Season
{
    public function __construct(public int $value)
    {
        if ($value < 1) {
            throw new \InvalidArgumentException('Season must be positive.');
        }
    }
}
