<?php

namespace App\Domain\Football;

final readonly class CommandResult
{
    /** @param array<string, mixed> $state
     * @param  list<DomainEvent>  $events
     */
    public function __construct(public array $state, public array $events) {}
}
