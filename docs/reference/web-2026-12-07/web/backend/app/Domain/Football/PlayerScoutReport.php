<?php

namespace App\Domain\Football;

final class PlayerScoutReport
{
    /** @param array<string, mixed> $player
     * @return array{current_ability: string, potential_ability: string|null, trend: 'Up'|'Stable'|'Down'|null, summary: string}
     */
    public static function forPlayer(array $player, bool $uncertainPotential = false): array
    {
        $ability = (int) ($player['ability'] ?? 0);
        $potential = max($ability, (int) ($player['potential'] ?? $ability));
        $age = (int) ($player['age'] ?? 25);
        $skill = (string) ($player['skill'] ?? PlayerSkill::fromRating($ability)->value);
        if ($age < 18) {
            return [
                'current_ability' => $skill,
                'potential_ability' => null,
                'trend' => null,
                'summary' => 'This player is still developing and it is too early to make a reliable long-term assessment.',
            ];
        }
        $projectedAbility = match (true) {
            $age <= 23 => $potential,
            $age <= 26 => min($potential, $ability + 25),
            $age <= 29 => $ability,
            $age <= 32 => max(0, $ability - 15),
            default => max(0, $ability - 25),
        };
        $reportedPotential = PlayerSkill::fromRating($projectedAbility);
        if ($uncertainPotential && self::underestimatesPotential($player)) {
            $reportedPotential = self::oneTierLower($reportedPotential);
            $projectedAbility = self::minimumRating($reportedPotential);
        }
        $trend = match (true) {
            $projectedAbility >= $ability + 10 => 'Up',
            $projectedAbility <= $ability - 10 => 'Down',
            default => 'Stable',
        };

        return [
            'current_ability' => $skill,
            'potential_ability' => $reportedPotential->value,
            'trend' => $trend,
            'summary' => self::summary($ability, $projectedAbility, $age, $trend),
        ];
    }

    /** @param array<string, mixed> $player */
    private static function underestimatesPotential(array $player): bool
    {
        $seed = (int) ($player['assessment_seed'] ?? crc32((string) ($player['name'] ?? 'player')));

        return ($seed & 1) === 1;
    }

    private static function oneTierLower(PlayerSkill $skill): PlayerSkill
    {
        return match ($skill) {
            PlayerSkill::Ace => PlayerSkill::Supremo,
            PlayerSkill::Supremo => PlayerSkill::Superb,
            PlayerSkill::Superb => PlayerSkill::Excellent,
            PlayerSkill::Excellent => PlayerSkill::VeryGood,
            PlayerSkill::VeryGood => PlayerSkill::Good,
            PlayerSkill::Good => PlayerSkill::NotBad,
            PlayerSkill::NotBad => PlayerSkill::Bad,
            PlayerSkill::Bad => PlayerSkill::Terrible,
            PlayerSkill::Terrible, PlayerSkill::None => PlayerSkill::None,
        };
    }

    private static function minimumRating(PlayerSkill $skill): int
    {
        return match ($skill) {
            PlayerSkill::Ace => 230,
            PlayerSkill::Supremo => 205,
            PlayerSkill::Superb => 180,
            PlayerSkill::Excellent => 155,
            PlayerSkill::VeryGood => 130,
            PlayerSkill::Good => 105,
            PlayerSkill::NotBad => 80,
            PlayerSkill::Bad => 55,
            PlayerSkill::Terrible => 25,
            PlayerSkill::None => 0,
        };
    }

    private static function summary(int $ability, int $projectedAbility, int $age, string $trend): string
    {
        $current = self::assessment($ability);
        $potential = self::assessment($projectedAbility);

        if ($trend === 'Down') {
            return $age >= 33
                ? "This is an experienced veteran currently assessed as {$current}, although his best days may be behind him."
                : "This player is currently assessed as {$current}, but the scout expects his influence to decline.";
        }
        if ($trend === 'Up') {
            return "This player is currently assessed as {$current} and has {$potential} potential.";
        }

        return $age >= 30
            ? "This experienced player is currently assessed as {$current} and should remain dependable in the short term."
            : "This player is assessed as {$current} and expected to remain around his present level.";
    }

    private static function assessment(int $rating): string
    {
        return match (true) {
            $rating >= 230 => 'exceptional',
            $rating >= 205 => 'outstanding',
            $rating >= 180 => 'excellent',
            $rating >= 155 => 'very strong',
            $rating >= 130 => 'good',
            $rating >= 105 => 'useful',
            $rating >= 80 => 'limited',
            default => 'modest',
        };
    }
}
