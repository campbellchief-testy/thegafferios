<?php

namespace App\Domain\Football;

final class LineupValidator
{
    public function __construct(private readonly InternationalDuty $internationalDuty) {}

    /**
     * @param  array<string, mixed>  $world
     * @param  list<int>  $starting
     * @param  list<int>  $bench
     */
    public function validate(array $world, int $clubKey, array $starting, array $bench, string $formation): void
    {
        if (! in_array($formation, FormationRoles::SUPPORTED, true)) {
            throw new \DomainException('Choose a supported formation.');
        }
        if (count($starting) !== 11) {
            throw new \DomainException('Select exactly eleven starting players.');
        }
        if (count($bench) > 5) {
            throw new \DomainException('Select no more than five substitutes.');
        }
        if (count(array_unique([...$starting, ...$bench])) !== count($starting) + count($bench)) {
            throw new \DomainException('A player cannot appear more than once in the match squad.');
        }

        $players = [];
        foreach ($world['players'] as $player) {
            $players[(int) $player['player_key']] = $player;
        }
        foreach ([...$starting, ...$bench] as $playerKey) {
            $player = $players[$playerKey] ?? null;
            if ($player === null) {
                throw new \DomainException('The saved team selection is out of date. Re-select your team and try again.');
            }
            if ((int) $player['club_key'] !== $clubKey) {
                throw new \DomainException('Every selected player must belong to the club.');
            }
            if (! $player['registered']) {
                throw new \DomainException("{$player['name']} is not registered to play.");
            }
            if (HumanSquad::isReserve($player)) {
                throw new \DomainException("{$player['name']} is in the reserve squad and cannot be selected.");
            }
            if (($player['injury_matches'] ?? 0) > 0 || ($player['suspension_matches'] ?? 0) > 0) {
                throw new \DomainException("{$player['name']} is unavailable for this match.");
            }
            if ($this->internationalDuty->isCalledUp($world, $playerKey)) {
                throw new \DomainException("{$player['name']} is unavailable due to an international call-up.");
            }
        }
        if ($clubKey === (int) $world['human_club_key']) {
            $roles = FormationRoles::for($formation);
            foreach ($starting as $index => $playerKey) {
                if ($players[$playerKey]['position'] === Position::Goalkeeper->value && $roles[$index] !== Position::Goalkeeper) {
                    throw new \DomainException("{$players[$playerKey]['name']} is a goalkeeper and can only play in the goalkeeper position.");
                }
            }
        }
    }
}
