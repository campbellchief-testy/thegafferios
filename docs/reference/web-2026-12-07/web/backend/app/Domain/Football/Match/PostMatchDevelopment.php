<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\PlayerAttributes;
use App\Domain\Football\PlayerSkill;
use App\Domain\Football\Position;

final class PostMatchDevelopment
{
    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $result
     */
    public function apply(array &$world, array $result, bool $friendly): void
    {
        $participants = array_fill_keys(array_map(
            fn (array $rating): int => (int) $rating['player_key'],
            $result['ratings'],
        ), true);

        foreach ($world['players'] as &$player) {
            $playerKey = (int) $player['player_key'];
            if (! isset($participants[$playerKey])) {
                continue;
            }
            $maximumAbility = (int) ($player['maximum_ability'] ?? $player['ability']);
            $age = (int) $player['age'];
            if ($age < 18) {
                $developmentCeiling = min(154, (int) ($player['potential'] ?? 154));
                $maximumAbility = min($developmentCeiling, $maximumAbility + 8);
                $player['maximum_ability'] = $maximumAbility;
                $player['ability'] = min($developmentCeiling, max((int) $player['ability'], $maximumAbility));
                $this->refreshPlayerProfile($player);

                continue;
            }
            if ($friendly) {
                continue;
            }

            $goalkeeper = $player['position'] === Position::Goalkeeper->value;
            $developmentCeiling = min(255, (int) ($player['potential'] ?? 255));
            if ($maximumAbility < $developmentCeiling && $goalkeeper && $age < 20) {
                $maximumAbility++;
            }
            $player['maximum_ability'] = $maximumAbility;
            $peakAge = (int) ($player['peak_age'] ?? ($goalkeeper ? 28 : 26));
            $player['ability'] = $this->ageAdjustedAbility($maximumAbility, $age, $peakAge);
            $this->refreshPlayerProfile($player);
        }
        unset($player);
    }

    /** @param array<string, mixed> $player */
    private function refreshPlayerProfile(array &$player): void
    {
        $player['attributes'] = PlayerAttributes::compact($player);
        $player['skill'] = PlayerSkill::fromRating(PlayerSkill::observedRating(
            (int) $player['ability'],
            (int) ($player['assessment_seed'] ?? 0),
            0,
            (int) ($player['form'] ?? 128),
            (int) ($player['confidence'] ?? 128),
        ))->value;
    }

    public function ageAdjustedAbility(int $maximumAbility, int $age, int $peakAge): int
    {
        $factor = match (true) {
            $age >= $peakAge && $age <= $peakAge + 3 => 16,
            $age < $peakAge => 16 - min(15, max(0, intdiv($peakAge - $age, 2))),
            default => 16 - min(15, max(0, $age - ($peakAge + 3))),
        };

        return intdiv($maximumAbility * $factor, 16);
    }
}
