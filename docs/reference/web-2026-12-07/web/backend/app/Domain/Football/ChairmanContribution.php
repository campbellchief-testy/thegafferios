<?php

namespace App\Domain\Football;

final class ChairmanContribution
{
    /** @param array<string, mixed> $world */
    public static function ensure(array &$world): void
    {
        $economy = &$world['economy'];
        $clubKey = (int) $world['human_club_key'];
        $support = &$economy['chairman_support'];
        if (! is_array($support ?? null) || (int) ($support['club_key'] ?? -1) !== $clubKey) {
            $support = [
                'club_key' => $clubKey,
                'next_review_tick' => (int) $economy['market_tick'] + self::interval($world, (int) $economy['market_tick']),
                'last_review_tick' => null,
                'last_contribution_minor_units' => 0,
            ];
        }
    }

    /** @param array<string, mixed> $world */
    public static function review(array &$world): int
    {
        self::ensure($world);
        $economy = &$world['economy'];
        $support = &$economy['chairman_support'];
        $tick = (int) $economy['market_tick'];
        if ($tick < (int) $support['next_review_tick']) {
            return 0;
        }

        $support['last_review_tick'] = $tick;
        $support['next_review_tick'] = $tick + self::interval($world, $tick);
        $support['last_contribution_minor_units'] = 0;
        $cash = (int) $economy['cash_minor_units'];
        if ($cash >= 0) {
            return 0;
        }

        $profile = $world['living']['board']['chairman_profile']
            ?? $world['clubs'][$world['human_club_key']]['chairman_profile']
            ?? [];
        $wealth = (string) ($profile['wealth'] ?? 'Modest');
        $chance = match ($wealth) {
            'Mega rich' => 78,
            'Rich' => 60,
            'Comfortable' => 42,
            'Modest' => 24,
            default => 7,
        };
        $chance += intdiv((int) ($profile['ambition'] ?? 50) - 50, 2);
        $chance += intdiv(50 - (int) ($profile['prudence'] ?? 50), 4);
        $rng = SeededRandom::named(
            (int) $world['base_seed'],
            'chairman-support-'.(int) $world['human_club_key'].'-'.$tick,
        );
        if ($rng->between(1, 100) > max(2, min(95, $chance))) {
            return 0;
        }

        $maximum = match ($wealth) {
            'Mega rich' => 4000000000,
            'Rich' => 2000000000,
            'Comfortable' => 1000000000,
            'Modest' => 300000000,
            default => 50000000,
        };
        $ambitionFactor = max(50, min(150, 50 + (int) ($profile['ambition'] ?? 50)));
        $maximum = intdiv($maximum * $ambitionFactor, 100);
        $amount = min(-$cash, $maximum);
        $amount = intdiv($amount, 1000000) * 1000000;
        if ($amount <= 0) {
            return 0;
        }

        $support['last_contribution_minor_units'] = $amount;

        return $amount;
    }

    /** @param array<string, mixed> $world */
    private static function interval(array $world, int $tick): int
    {
        return SeededRandom::named(
            (int) $world['base_seed'],
            'chairman-review-'.(int) $world['human_club_key'].'-'.$tick,
        )->between(4, 8);
    }
}
