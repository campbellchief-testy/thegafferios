<?php

namespace App\Domain\Football;

final class PlayerAttributes
{
    /** @return list<string> */
    public static function names(): array
    {
        return [
            'Shot stopping',
            'Goalkeeper one-on-one tackling',
            'Handling crosses',
            'Goal kicking',
            'Penalty stopping',
            'Tackling',
            'Blocking',
            'Marking',
            'Clearing',
            'Jumping',
            'Short passing',
            'Long passing',
            'Crossing',
            'Dribbling',
            'First touch',
            'Finding space',
            'Shooting power',
            'Shooting accuracy',
            'Heading power',
            'Heading accuracy',
            'Penalty taking',
            'Free-kick taking',
        ];
    }

    /**
     * Materialize the permanent 1..100 match attributes from imported ability,
     * position and the legacy 16-way profile selector.
     *
     * @param  array<string, mixed>  $player
     * @return array<string, int>
     */
    public static function generate(array $player): array
    {
        $ability = max(0, min(255, (int) ($player['ability'] ?? 0)));
        $base = max(1, (int) round($ability * 100 / 255));
        $position = (string) ($player['position'] ?? '');
        $positionSearch = mb_strtolower($position);
        $goalkeeper = $position === Position::Goalkeeper->value;
        $defender = str_contains($positionSearch, 'back');
        $midfielder = str_contains($positionSearch, 'midfield');
        $wide = in_array($position, [Position::LeftBack->value, Position::RightBack->value, Position::LeftMidfield->value, Position::RightMidfield->value, Position::LeftWing->value, Position::RightWing->value], true);
        $attacker = in_array($position, [Position::LeftWing->value, Position::RightWing->value, Position::CentreForward->value, Position::Striker->value], true);
        $target = in_array($position, [Position::CentreForward->value, Position::Striker->value], true);
        $modifiers = [
            $goalkeeper ? 20 : -100,
            $goalkeeper ? 14 : -100,
            $goalkeeper ? 18 : -100,
            $goalkeeper ? 12 : -90,
            $goalkeeper ? 10 : -100,
            $goalkeeper ? -55 : ($defender ? 16 : ($midfielder ? -10 : -38)),
            $goalkeeper ? -60 : ($defender ? 18 : ($midfielder ? -15 : -42)),
            $goalkeeper ? -65 : ($defender ? 17 : ($midfielder ? -10 : -40)),
            $goalkeeper ? 5 : ($defender ? 16 : ($midfielder ? -18 : -35)),
            $goalkeeper ? 5 : ($defender || $target ? 12 : -15),
            $goalkeeper ? -35 : ($midfielder ? 16 : ($defender ? 2 : 6)),
            $goalkeeper ? -25 : ($midfielder ? 12 : ($defender ? 3 : 4)),
            $goalkeeper ? -70 : ($wide ? 18 : -25),
            $goalkeeper ? -70 : ($midfielder || $attacker ? 12 : -25),
            $goalkeeper ? -55 : ($midfielder || $attacker ? 11 : -15),
            $goalkeeper ? -70 : ($attacker ? 16 : ($midfielder ? 7 : -35)),
            $goalkeeper ? -75 : ($attacker ? 17 : ($midfielder ? -10 : -50)),
            $goalkeeper ? -80 : ($attacker ? 20 : ($midfielder ? -12 : -55)),
            $goalkeeper ? -60 : ($defender || $target ? 13 : -25),
            $goalkeeper ? -60 : ($defender || $target ? 11 : -25),
            $goalkeeper ? -55 : ($attacker ? 12 : ($midfielder ? 3 : -15)),
            $goalkeeper ? -65 : ($midfielder || $attacker ? 10 : -20),
        ];
        $variant = max(0, min(15, (int) ($player['skill_variant'] ?? ((int) ($player['assessment_seed'] ?? 0) & 15))));
        $attributes = [];
        foreach (self::names() as $index => $name) {
            $profileVariation = (($variant * 11 + $index * 7) % 13) - 6;
            $attributes[$name] = max(1, min(100, $base + $modifiers[$index] + $profileVariation));
        }
        if (Journeyman::is($player)) {
            $attributes[Journeyman::signatureAttribute($player)] = 100;
        }

        return $attributes;
    }

    /**
     * @param  array<string, mixed>  $player
     *                                        Store the 22 values as versioned base64 bytes. This keeps long-running
     *                                        career snapshots bounded while retaining the complete permanent profile.
     */
    public static function compact(array $player): string
    {
        return '1:'.base64_encode(pack('C*', ...array_values(self::generate($player))));
    }

    /** @param array<string, int> $attributes */
    public static function compactProfile(array $attributes): string
    {
        $values = array_map(
            fn (string $name): int => max(1, min(100, (int) ($attributes[$name] ?? 1))),
            self::names(),
        );

        return '1:'.base64_encode(pack('C*', ...$values));
    }

    /**
     * @param  array<string, mixed>  $player
     * @return array<string, int>
     */
    public static function forPlayer(array $player): array
    {
        $generated = self::generate($player);
        $storedAttributes = $player['attributes'] ?? null;
        if (is_string($storedAttributes) && str_starts_with($storedAttributes, '1:')) {
            $decoded = base64_decode(substr($storedAttributes, 2), true);
            $unpacked = $decoded === false ? false : unpack('C*', $decoded);
            $storedAttributes = is_array($unpacked) ? array_values($unpacked) : null;
        }
        if (! is_array($storedAttributes)) {
            return $generated;
        }
        foreach (self::names() as $index => $name) {
            $stored = array_is_list($storedAttributes)
                ? ($storedAttributes[$index] ?? null)
                : ($storedAttributes[$name] ?? null);
            if (is_numeric($stored)) {
                $generated[$name] = max(1, min(100, (int) $stored));
            }
        }

        return $generated;
    }
}
