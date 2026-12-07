<?php

namespace App\Domain\Football;

final class Journeyman
{
    private const PROFILE = 'journeyman';

    /** @var list<string> */
    private const FIRST_NAMES = ['Gerd', 'Rashad', 'Franck'];

    /** @param array<string, mixed> $player */
    public static function is(array $player): bool
    {
        return ($player['development_profile'] ?? null) === self::PROFILE;
    }

    /**
     * @param  list<array<string, mixed>>  $players
     */
    public static function shouldEmerge(array $players, int $roll): bool
    {
        return $roll === 0
            && ! array_any($players, self::is(...));
    }

    /**
     * Turn a regenerated outfield player into the single, rare veteran archetype.
     * The headline assessment remains ordinary; one elite visible attribute is
     * the only clue to the influence that is deliberately kept out of the UI.
     *
     * @param  array<string, mixed>  $player
     * @return array<string, mixed>
     */
    public static function apply(array $player, int $variant): array
    {
        $ability = 105 + ($variant % 25);
        $firstName = self::FIRST_NAMES[$variant % count(self::FIRST_NAMES)];
        $name = preg_replace('/^\S+/u', $firstName, (string) ($player['name'] ?? ''));

        $player['name'] = is_string($name) && trim($name) !== '' ? $name : $firstName.' Nomad';
        $player['source_name'] = preg_replace('/^\S+\s+/u', '', (string) $player['name']);
        $player['age'] = 29 + ($variant % 5);
        $player['ability'] = $ability;
        $player['skill'] = PlayerSkill::fromRating($ability)->value;
        $player['potential'] = $ability;
        $player['development_profile'] = self::PROFILE;
        unset($player['talent_tag']);

        return $player;
    }

    /** @param array<string, mixed> $player */
    public static function signatureAttribute(array $player): string
    {
        $identity = (int) ($player['assessment_seed'] ?? $player['player_key'] ?? 0);

        return $identity % 2 === 0 ? 'Finding space' : 'Short passing';
    }
}
