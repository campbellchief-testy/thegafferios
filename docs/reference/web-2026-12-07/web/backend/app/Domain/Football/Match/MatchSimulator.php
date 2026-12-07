<?php

namespace App\Domain\Football\Match;

interface MatchSimulator
{
    /**
     * @param  array<string, mixed>  $world
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality?: string, compact_frames?: bool, planned_substitutions?: list<array<string, int>>, user_controlled?: bool}  $homeSelection
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality?: string, compact_frames?: bool, planned_substitutions?: list<array<string, int>>, user_controlled?: bool}  $awaySelection
     * @return array<string, mixed>
     */
    public function play(
        array $world,
        int $homeClubKey,
        int $awayClubKey,
        array $homeSelection,
        array $awaySelection,
        int $seed,
        bool $knockout = false,
    ): array;
}
