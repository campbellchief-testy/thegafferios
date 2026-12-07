<?php

namespace App\Domain\Football\Match;

final readonly class MatchEvent
{
    /** @param array<string, scalar|null> $metadata */
    public function __construct(
        public string $id,
        public int $commentaryId,
        public int $simulationTick,
        public int $side,
        public int $primaryPlayerId,
        public ?int $secondaryPlayerId = null,
        public bool $accepted = true,
        public array $metadata = [],
    ) {}

    /** @return array<string, mixed> */
    public function toArray(): array
    {
        return get_object_vars($this);
    }
}
