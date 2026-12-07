<?php

namespace App\Domain\Football\Match;

final class MatchClock
{
    public function __construct(
        public int $primary = 91,
        public int $halfBoundary = 45,
        public int $delay = 0,
        public int $progress = 0,
        public int $overflow = 0,
        public bool $atBoundary = false,
    ) {}

    public function installAlternatePhase(): void
    {
        $this->primary = 31;
        $this->progress = 89;
        $this->atBoundary = false;
        $this->halfBoundary = 15;
        $this->delay = 0;
    }

    public function advance(): bool
    {
        if ($this->delay > 0) {
            $this->delay--;

            return false;
        }

        if ($this->primary > 0) {
            $this->primary--;
        } elseif ($this->overflow > 0) {
            $this->overflow--;
        }

        $this->progress = min(255, $this->progress + 1);
        $this->atBoundary = $this->primary <= $this->halfBoundary && $this->overflow === 0;

        return true;
    }
}
