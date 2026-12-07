<?php

namespace App\Domain\Football\Match;

final readonly class MatchResult
{
    /** @param array<string, mixed> $payload */
    private function __construct(private array $payload) {}

    /** @param array<string, mixed> $payload */
    public static function fromArray(array $payload): self
    {
        foreach (self::requiredKeys() as $key) {
            if (! array_key_exists($key, $payload)) {
                throw new \InvalidArgumentException("Match result is missing required key [{$key}].");
            }
        }

        if (! is_int($payload['home_goals']) || ! is_int($payload['away_goals'])) {
            throw new \InvalidArgumentException('Match result scores must be integers.');
        }

        foreach (['timeline', 'statistics', 'goals', 'assists', 'cards', 'injuries', 'substitutions', 'ratings'] as $key) {
            if (! is_array($payload[$key])) {
                throw new \InvalidArgumentException("Match result key [{$key}] must be an array.");
            }
        }

        return new self($payload);
    }

    /** @return array<string, mixed> */
    public function toArray(): array
    {
        return $this->payload;
    }

    /** @return list<string> */
    private static function requiredKeys(): array
    {
        return [
            'home_club', 'away_club', 'home_goals', 'away_goals', 'extra_time', 'resolution',
            'penalties', 'timeline', 'statistics', 'goals', 'assists', 'cards',
            'injuries', 'substitutions', 'ratings', 'man_of_the_match', 'final_seed',
        ];
    }
}
