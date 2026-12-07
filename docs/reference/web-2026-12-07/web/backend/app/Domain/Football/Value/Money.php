<?php

namespace App\Domain\Football\Value;

final readonly class Money
{
    public function __construct(public int $minorUnits) {}

    public function add(self $other): self
    {
        return new self($this->minorUnits + $other->minorUnits);
    }
}
