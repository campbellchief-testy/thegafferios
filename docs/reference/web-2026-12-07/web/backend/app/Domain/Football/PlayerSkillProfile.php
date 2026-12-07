<?php

namespace App\Domain\Football;

final class PlayerSkillProfile
{
    /** @param array<string, mixed> $player
     * @return array<string, string>
     */
    public static function forPlayer(array $player): array
    {
        $seed = (int) ($player['assessment_seed'] ?? crc32((string) ($player['name'] ?? 'player')));
        $form = (int) ($player['form'] ?? 128);
        $confidence = (int) ($player['confidence'] ?? 128);
        $skills = [];
        foreach (PlayerAttributes::forPlayer($player) as $name => $attribute) {
            $rating = PlayerSkill::observedRating((int) round($attribute * 255 / 100), $seed, count($skills), $form, $confidence);
            $skills[$name] = PlayerSkill::fromRating($rating)->value;
        }

        return $skills;
    }
}
