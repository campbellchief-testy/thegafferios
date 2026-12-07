<?php

namespace App\Domain\Football;

final readonly class DomainEvent
{
    /** @param array<string, mixed> $payload */
    public function __construct(public string $name, public array $payload) {}
}
