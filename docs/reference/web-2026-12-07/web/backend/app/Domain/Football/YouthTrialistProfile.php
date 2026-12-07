<?php

namespace App\Domain\Football;

final class YouthTrialistProfile
{
    public const LIMITED = 'limited';

    public const PROSPECT = 'prospect';

    public const PREMIER_LEAGUE = 'premier-league';

    /**
     * @return array{ability: int, potential: int, development_profile: string}
     */
    public static function generate(SeededRandom $random): array
    {
        $ability = $random->between(25, 89);
        $profile = self::forRoll($random->between(1, 1000));

        return match ($profile) {
            self::LIMITED => [
                'ability' => $ability,
                'potential' => $ability,
                'development_profile' => 'limited-youth',
            ],
            self::PROSPECT => [
                'ability' => $ability,
                'potential' => $random->between(155, 204),
                'development_profile' => 'youth-prospect',
            ],
            self::PREMIER_LEAGUE => [
                'ability' => $ability,
                'potential' => $random->between(230, 255),
                'development_profile' => 'wunder-kid',
            ],
            default => throw new \LogicException('Unknown youth trialist profile.'),
        };
    }

    public static function forRoll(int $roll): string
    {
        if ($roll < 1 || $roll > 1000) {
            throw new \InvalidArgumentException('Trialist profile rolls must be between 1 and 1000.');
        }

        return match (true) {
            $roll <= 900 => self::LIMITED,
            $roll <= 995 => self::PROSPECT,
            default => self::PREMIER_LEAGUE,
        };
    }
}
