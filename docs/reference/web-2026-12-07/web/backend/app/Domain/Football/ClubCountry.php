<?php

namespace App\Domain\Football;

final class ClubCountry
{
    /**
     * @param  list<array<string, mixed>>  $squad
     */
    public static function resolve(string $storedCountry, array $squad): string
    {
        if ($storedCountry !== 'Europe') {
            return $storedCountry;
        }

        $counts = [];
        foreach ($squad as $player) {
            $country = (string) ($player['country'] ?? 'Unknown');
            if ($country === '' || $country === 'Unknown') {
                continue;
            }
            $counts[$country] = ($counts[$country] ?? 0) + 1;
        }
        if ($counts === []) {
            return $storedCountry;
        }
        uksort($counts, fn (string $left, string $right): int => [$counts[$right], $left] <=> [$counts[$left], $right]);

        return (string) array_key_first($counts);
    }
}
