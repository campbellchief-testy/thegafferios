<?php

namespace App\Domain\Football;

class TeamTactics
{
    /** @return array<string, string> */
    public static function defaults(): array
    {
        return [
            'positioning' => 'stay-back',
            'possession' => 'keep-ball',
            'passing' => 'short-passes',
            'aggression' => 'avoid-injury',
            'defence' => 'half-pitch',
            'offside' => 'play-safe',
            'marking' => 'zonal',
        ];
    }

    /**
     * @param  array<string, mixed>  $tactics
     * @return array<string, string>
     */
    public static function normalize(array $tactics): array
    {
        $defaults = self::defaults();
        foreach ($defaults as $key => $default) {
            $defaults[$key] = is_string($tactics[$key] ?? null) ? (string) $tactics[$key] : $default;
        }

        return $defaults;
    }

    /** @param array<string, string> $tactics */
    public static function unitModifier(array $tactics, string $unit): int
    {
        $modifier = 0;
        $modifier += ($tactics['positioning'] ?? null) === 'push-forward'
            ? ($unit === 'attack' ? 7 : ($unit === 'defence' ? -4 : 3))
            : ($unit === 'defence' ? 4 : 0);
        $modifier += ($tactics['possession'] ?? null) === 'keep-ball'
            ? ($unit === 'midfield' ? 5 : 1)
            : ($unit === 'attack' ? 4 : -1);
        $modifier += ($tactics['passing'] ?? null) === 'long-passes'
            ? ($unit === 'attack' ? 3 : ($unit === 'midfield' ? -2 : 0))
            : ($unit === 'midfield' ? 3 : 0);
        $modifier += ($tactics['defence'] ?? null) === 'full-pitch'
            ? ($unit === 'midfield' ? 3 : ($unit === 'defence' ? 2 : 0))
            : ($unit === 'defence' ? 2 : 0);
        $modifier += ($tactics['offside'] ?? null) === 'offside-trap' && $unit === 'defence' ? 3 : 0;
        $modifier += ($tactics['marking'] ?? null) === 'man-to-man' && $unit === 'defence' ? 3 : 0;

        return $modifier;
    }

    /** @param array<string, string> $tactics */
    public static function mentality(array $tactics): string
    {
        $attacking = (($tactics['positioning'] ?? null) === 'push-forward' ? 2 : 0)
            + (($tactics['possession'] ?? null) === 'pass-quickly' ? 1 : 0)
            + (($tactics['defence'] ?? null) === 'full-pitch' ? 1 : 0);

        return match (true) {
            $attacking >= 4 => 'all-out',
            $attacking >= 2 => 'attacking',
            $attacking === 0 => 'cautious',
            default => 'balanced',
        };
    }

    /**
     * @param  array<string, string>  $tactics
     * @return array{defence: int, midfield: int, attack: int, control: int, chance_creation: int, defensive_exposure: int, coherence: int, notes: list<string>}
     */
    public static function formationProfile(string $formation, array $tactics): array
    {
        $tactics = self::normalize($tactics);
        $roles = FormationRoles::for($formation);
        $backLine = count(array_filter($roles, fn (Position $role): bool => in_array($role, [Position::LeftBack, Position::CentreBack, Position::RightBack], true)));
        $holdingMidfielders = count(array_filter($roles, fn (Position $role): bool => $role === Position::DefensiveMidfield));
        $centralForwards = count(array_filter($roles, fn (Position $role): bool => in_array($role, [Position::CentreForward, Position::Striker], true)));
        $wideAttackers = count(array_filter($roles, fn (Position $role): bool => in_array($role, [Position::LeftWing, Position::RightWing], true)));
        $frontThree = $wideAttackers >= 2 && $centralForwards >= 1;
        $profile = [
            'defence' => 0,
            'midfield' => 0,
            'attack' => 0,
            'control' => 0,
            'chance_creation' => 0,
            'defensive_exposure' => 0,
            'coherence' => 100,
            'notes' => [],
        ];
        /** @param array{defence?: int, midfield?: int, attack?: int, control?: int, chance_creation?: int, defensive_exposure?: int} $changes */
        $apply = function (array $changes, string $note, int $coherencePenalty = 0) use (&$profile): void {
            $profile['defence'] += $changes['defence'] ?? 0;
            $profile['midfield'] += $changes['midfield'] ?? 0;
            $profile['attack'] += $changes['attack'] ?? 0;
            $profile['control'] += $changes['control'] ?? 0;
            $profile['chance_creation'] += $changes['chance_creation'] ?? 0;
            $profile['defensive_exposure'] += $changes['defensive_exposure'] ?? 0;
            $profile['coherence'] -= $coherencePenalty;
            $profile['notes'][] = $note;
        };

        $keepsBall = $tactics['possession'] === 'keep-ball';
        $shortPassing = $tactics['passing'] === 'short-passes';
        $staysBack = $tactics['positioning'] === 'stay-back';
        $fullPitchDefence = $tactics['defence'] === 'full-pitch';
        $offsideTrap = $tactics['offside'] === 'offside-trap';

        if ($keepsBall && ! $shortPassing) {
            $apply(
                ['midfield' => -4, 'attack' => -2, 'control' => -3, 'chance_creation' => -2],
                'Keeping the ball conflicts with a long-passing route through the team.',
                18,
            );
        }
        if ($staysBack && $fullPitchDefence) {
            $apply(
                ['defence' => -2, 'midfield' => -2, 'chance_creation' => -1, 'defensive_exposure' => 2],
                'A deep line cannot support an effective full-pitch press.',
                14,
            );
        }
        if ($staysBack && $offsideTrap) {
            $apply(
                ['defence' => -4, 'defensive_exposure' => 3],
                'An offside trap conflicts with a defence instructed to stay back.',
                18,
            );
        }
        if (! $staysBack && ! $fullPitchDefence) {
            $apply(
                ['midfield' => -2, 'attack' => -2, 'chance_creation' => -2, 'defensive_exposure' => 1],
                'A team pushing forward loses pressure and support when it only defends over half the pitch.',
                14,
            );
        }
        if (! $staysBack && ! $offsideTrap) {
            $apply(
                ['defence' => -1, 'midfield' => -1, 'attack' => -2, 'chance_creation' => -2, 'defensive_exposure' => 1],
                'Playing safe leaves an advancing team caught between a high attacking line and a retreating defence.',
                12,
            );
        }
        if ($backLine >= 5 && $staysBack && ! $fullPitchDefence) {
            $apply(
                ['defence' => 3, 'midfield' => 1, 'attack' => -1, 'chance_creation' => -1],
                'A back five is strongest when it stays compact and defends over half the pitch.',
            );
        }
        if ($backLine >= 5 && ! $staysBack) {
            $apply(
                ['midfield' => -1, 'attack' => -3, 'chance_creation' => -2, 'defensive_exposure' => 2],
                'Pushing a back five forward weakens its natural defensive shape and attacking support.',
                12,
            );
        }
        if ($frontThree && $staysBack) {
            $apply(
                ['midfield' => -2, 'attack' => -5, 'chance_creation' => -4],
                'The front three become isolated from a supporting line that stays back.',
                14,
            );
        }
        if ($frontThree && $keepsBall && $shortPassing) {
            if ($staysBack) {
                $apply(
                    ['midfield' => -2, 'attack' => -5, 'chance_creation' => -3],
                    'Slow, short construction gives an isolated front three too little service.',
                    12,
                );
            }
        }
        if ($centralForwards === 1 && $wideAttackers === 0 && ! $shortPassing) {
            $apply(
                ['midfield' => -1, 'attack' => -4, 'chance_creation' => -3],
                'A lone central forward is isolated by repeated long passes.',
                12,
            );
        }
        if ($backLine <= 3 && $tactics['marking'] === 'man-to-man') {
            $apply(
                ['defence' => -3, 'defensive_exposure' => 2],
                'Man marking can pull a three-player back line out of shape.',
                10,
            );
        }
        if ($backLine <= 3 && $holdingMidfielders === 0 && ! $staysBack) {
            $apply(
                ['defence' => -2, 'defensive_exposure' => 2],
                'An advancing back three has no holding midfielder protecting transitions.',
                10,
            );
        }

        foreach (['defence', 'midfield', 'attack'] as $unit) {
            $profile[$unit] = self::clamp($profile[$unit], -15, 10);
        }
        $profile['control'] = self::clamp($profile['control'], -6, 6);
        $profile['chance_creation'] = self::clamp($profile['chance_creation'], -12, 10);
        $profile['defensive_exposure'] = self::clamp($profile['defensive_exposure'], 0, 8);
        $profile['coherence'] = self::clamp($profile['coherence'], 35, 100);

        return $profile;
    }

    private static function clamp(int $value, int $minimum, int $maximum): int
    {
        return max($minimum, min($maximum, $value));
    }
}
