<?php

namespace App\Domain\Football\Match;

final class StadiumPresentation
{
    /**
     * @param  array<string, mixed>  $club
     * @param  array<string, mixed>  $fixture
     * @return array{size: 'small'|'medium'|'large', capacity: int, variant: int, night: bool}
     */
    public function forMatch(array $club, array $fixture): array
    {
        $capacity = max(0, (int) ($club['stadium_capacity'] ?? 0));
        $reputation = (string) ($club['reputation'] ?? 'Local');
        $size = match (true) {
            $capacity >= 45000 || $reputation === 'World' => 'large',
            $capacity >= 18000 || in_array($reputation, ['Continental', 'National'], true) => 'medium',
            default => 'small',
        };
        $identity = implode('|', [
            (string) ($club['club_key'] ?? ''),
            (string) ($club['source_name'] ?? $club['name'] ?? ''),
            (string) $capacity,
        ]);
        $month = (int) substr((string) ($fixture['date'] ?? ''), 5, 2);

        return [
            'size' => $size,
            'capacity' => $capacity,
            'variant' => ((int) sprintf('%u', crc32($identity)) % 3) + 1,
            'night' => $month >= 10 || ($month > 0 && $month <= 2),
        ];
    }
}
