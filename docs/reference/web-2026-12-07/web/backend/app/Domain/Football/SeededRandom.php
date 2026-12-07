<?php

namespace App\Domain\Football;

final class SeededRandom
{
    public function __construct(private int $state)
    {
        $this->state &= 0xFFFF;
    }

    public static function named(int $baseSeed, string $stream): self
    {
        $hash = hash('sha256', $baseSeed.':'.$stream, true);
        $seed = ord($hash[0]) | ord($hash[1]) << 8;

        return new self($seed);
    }

    public function next(): int
    {
        $this->state = (25173 * $this->state + 13849) & 0xFFFF;

        return $this->state;
    }

    /** @phpstan-impure */
    public function between(int $minimum, int $maximum): int
    {
        if ($maximum < $minimum) {
            throw new \InvalidArgumentException('Maximum must not be below minimum.');
        }

        return $minimum + $this->next() % ($maximum - $minimum + 1);
    }

    public function state(): int
    {
        return $this->state;
    }
}
