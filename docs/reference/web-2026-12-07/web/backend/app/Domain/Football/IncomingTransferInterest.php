<?php

namespace App\Domain\Football;

final class IncomingTransferInterest
{
    private const YOUNG_PLAYER_MAX_AGE = 24;

    private const MINIMUM_YOUNG_PLAYER_PREMIUM = 10;

    private const MAXIMUM_YOUNG_PLAYER_PREMIUM = 150;

    private const YOUNG_PLAYER_PREMIUM_VARIATION = 15;

    private const LISTED_PLAYER_OFFER_CHANCE = 66;

    private const UNLISTED_PLAYER_OFFER_CHANCE = 25;

    private const LISTED_PLAYER_TARGET_CHANCE = 80;

    private const REJECTED_OFFER_COOLDOWN_MATCHES = 5;

    public function __construct(private readonly TransferDestination $destinations) {}

    /**
     * @param  array<string, mixed>  $world
     * @return array<string, mixed>|null
     */
    public function generate(array &$world): ?array
    {
        $economy = &$world['economy'];
        $marketTick = (int) $economy['market_tick'];
        $rng = SeededRandom::named((int) $world['base_seed'], 'incoming-transfer-'.$marketTick);
        $listed = array_values(array_filter(
            $this->ownedPlayers($world),
            fn (array $player): bool => ($player['listed'] ?? false) === true,
        ));
        $offerChance = $listed === []
            ? self::UNLISTED_PLAYER_OFFER_CHANCE
            : self::LISTED_PLAYER_OFFER_CHANCE;
        if ($rng->between(1, 100) > $offerChance) {
            return null;
        }

        $targetListedPlayer = $listed !== []
            && $rng->between(1, 100) <= self::LISTED_PLAYER_TARGET_CHANCE;
        $interest = null;
        if ($targetListedPlayer) {
            $player = $listed[$rng->between(0, count($listed) - 1)];
            $clubKey = $this->buyingClubKey($world, $player, $rng);
            if ($clubKey !== null) {
                $interest = [
                    'player' => $player,
                    'club_key' => $clubKey,
                    'interest_reason' => 'transfer-listed',
                ];
            }
        } else {
            $interest = $this->standoutInterest($world);
            if ($interest === null) {
                $player = $this->proactiveCandidate($world, $rng);
                if ($player !== null) {
                    $clubKey = $this->buyingClubKey($world, $player, $rng);
                    if ($clubKey !== null) {
                        $interest = [
                            'player' => $player,
                            'club_key' => $clubKey,
                            'interest_reason' => 'scouted-target',
                        ];
                    }
                }
            }
        }

        if ($interest === null) {
            return null;
        }

        $player = $interest['player'];
        $reason = (string) $interest['interest_reason'];
        $valuation = PlayerValuation::forPlayer($player);
        $elitePlayer = in_array((string) $player['skill'], [PlayerSkill::Ace->value, PlayerSkill::Supremo->value], true);
        $amount = match (true) {
            $reason === 'transfer-listed' => intdiv($valuation * $rng->between(90, 100), 100),
            (int) $player['age'] <= self::YOUNG_PLAYER_MAX_AGE => intdiv(
                $valuation * (100 + $this->youngPlayerPremium($player, $rng)),
                100,
            ),
            $elitePlayer => intdiv($valuation * $rng->between(110, 140), 100),
            default => intdiv(TransferAskingPrice::forPlayer(
                $player,
                $world['clubs'][$world['human_club_key']],
                ContractClock::current($world),
            ) * $rng->between(100, 110), 100),
        };
        $amount = min($amount, TransferAskingPrice::maximumOffer($player));

        $buyer = (int) $interest['club_key'];
        $playerKey = (int) $player['player_key'];
        if ($this->repeatsRejectedOffer($world, $playerKey, $amount)) {
            return null;
        }
        if (array_any($economy['incoming_offers'] ?? [], fn (array $offer): bool => ($offer['status'] ?? 'pending') === 'pending'
            && (int) $offer['player_key'] === $playerKey
            && (int) $offer['club_key'] === $buyer)) {
            return null;
        }

        return [
            'offer_key' => 'market-'.$marketTick.'-'.$player['player_key'],
            'player_key' => (int) $player['player_key'],
            'club_key' => (int) $interest['club_key'],
            'amount_minor_units' => $amount,
            'status' => 'pending',
            'interest_reason' => $reason,
        ];
    }

    /** @param array<string, mixed> $world */
    private function repeatsRejectedOffer(array $world, int $playerKey, int $amount): bool
    {
        $economy = $world['economy'];
        $key = $world['human_club_key'].'-'.$playerKey;
        $rejections = $economy['rejected_offers'] ?? [];
        $rejected = $rejections[$key] ?? null;
        if ($rejected !== null) {
            return (int) ($world['managed_matches_played'] ?? 0) - (int) $rejected['managed_matches_played'] < self::REJECTED_OFFER_COOLDOWN_MATCHES
                && $amount * 10 < (int) $rejected['amount_minor_units'] * 11;
        }

        // Saves created before the match counter stored a market tick and buyer in each rejection.
        foreach ($rejections as $rejectionKey => $legacy) {
            if (str_starts_with($rejectionKey, $key.'-')
                && (int) $economy['market_tick'] - (int) $legacy['tick'] < 4
                && $amount * 10 < (int) $legacy['amount_minor_units'] * 11) {
                return true;
            }
        }

        return false;
    }

    /** @param array<string, mixed> $player */
    private function youngPlayerPremium(array $player, SeededRandom $rng): int
    {
        $ability = max(0, min(255, (int) $player['ability']));
        $abilityPremium = self::MINIMUM_YOUNG_PLAYER_PREMIUM + intdiv(
            $ability * (self::MAXIMUM_YOUNG_PLAYER_PREMIUM - self::MINIMUM_YOUNG_PLAYER_PREMIUM),
            255,
        );

        return max(
            self::MINIMUM_YOUNG_PLAYER_PREMIUM,
            min(
                self::MAXIMUM_YOUNG_PLAYER_PREMIUM,
                $abilityPremium + $rng->between(
                    -self::YOUNG_PLAYER_PREMIUM_VARIATION,
                    self::YOUNG_PLAYER_PREMIUM_VARIATION,
                ),
            ),
        );
    }

    /**
     * @param  array<string, mixed>  $world
     * @return array{player: array<string, mixed>, club_key: int, interest_reason: string}|null
     */
    private function standoutInterest(array &$world): ?array
    {
        $human = (int) $world['human_club_key'];
        $humanName = (string) $world['clubs'][$human]['name'];
        $reports = [];
        foreach (array_merge($world['match_reports'] ?? [], $world['calendar']['friendly_match_reports'] ?? []) as $report) {
            if (! is_array($report)
                || ! isset($report['ratings'], $report['fixture_date'])
                || ! in_array($humanName, [$report['home_club'] ?? null, $report['away_club'] ?? null], true)) {
                continue;
            }

            $reports[] = $report;
        }
        usort($reports, fn (array $left, array $right): int => [$right['fixture_date'], $right['fixture_index']] <=> [$left['fixture_date'], $left['fixture_index']]);
        $report = $reports[0] ?? null;
        if (! is_array($report)) {
            return null;
        }

        $reportKey = $report['fixture_date'].':'.$report['fixture_index'];
        if (($world['economy']['last_interest_report'] ?? null) === $reportKey) {
            return null;
        }
        $world['economy']['last_interest_report'] = $reportKey;
        $players = array_column($world['players'], null, 'player_key');
        $ratings = array_values(array_filter(
            $report['ratings'],
            fn (array $rating): bool => (int) $rating['rating_tenths'] >= 80
                && isset($players[(int) $rating['player_key']])
                && (int) $players[(int) $rating['player_key']]['club_key'] === $human
                && (int) $players[(int) $rating['player_key']]['age'] >= 18
                && ($players[(int) $rating['player_key']]['listed'] ?? false) === false,
        ));
        usort($ratings, fn (array $left, array $right): int => [$right['rating_tenths'], -$right['player_key']] <=> [$left['rating_tenths'], -$left['player_key']]);
        if ($ratings === []) {
            return null;
        }

        $opponentName = $report['home_club'] === $humanName ? $report['away_club'] : $report['home_club'];
        $opponentKey = array_search($opponentName, array_column($world['clubs'], 'name'), true);
        if (! is_int($opponentKey)) {
            return null;
        }

        $player = $players[(int) $ratings[0]['player_key']];
        if (! $this->destinations->playerWillConsider($world, $player, $opponentKey)) {
            return null;
        }

        return [
            'player' => $player,
            'club_key' => $opponentKey,
            'interest_reason' => 'opponent-performance',
        ];
    }

    /**
     * @param  array<string, mixed>  $world
     * @return array<string, mixed>|null
     */
    private function proactiveCandidate(array $world, SeededRandom $rng): ?array
    {
        $weighted = [];
        foreach ($this->ownedPlayers($world) as $player) {
            if (($player['listed'] ?? false) === true) {
                continue;
            }
            for ($weight = $this->candidateWeight($world, $player); $weight > 0; $weight--) {
                $weighted[] = $player;
            }
        }

        return $weighted === [] ? null : $weighted[$rng->between(0, count($weighted) - 1)];
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function candidateWeight(array $world, array $player): int
    {
        $ageWeight = match (true) {
            (int) $player['age'] <= 21 => 8,
            (int) $player['age'] <= 24 => 7,
            (int) $player['age'] <= 27 => 6,
            (int) $player['age'] <= 30 => 3,
            default => 1,
        };
        $statistics = $world['season_statistics']['players'][(int) $player['player_key']] ?? [];
        $appearances = (int) ($statistics['appearances'] ?? 0);
        $starts = max(0, $appearances - (int) ($statistics['substitute_appearances'] ?? 0));
        $clubMatches = max(1, (int) ($world['season_statistics']['clubs'][$world['human_club_key']]['played'] ?? 0));
        $playingWeight = match (true) {
            $starts * 4 >= $clubMatches * 3 => 6,
            $starts * 2 >= $clubMatches => 4,
            $appearances > 0 => 2,
            default => 1,
        };

        return $ageWeight * $playingWeight;
    }

    /**
     * @param  array<string, mixed>  $world
     * @return list<array<string, mixed>>
     */
    private function ownedPlayers(array $world): array
    {
        return array_values(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key']
                && (int) $player['age'] >= 18
                && (int) ($player['last_transfer_tick'] ?? -1) !== (int) $world['economy']['market_tick'],
        ));
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function buyingClubKey(array $world, array $player, SeededRandom $rng): ?int
    {
        $buyers = array_values(array_filter(
            array_keys($world['clubs']),
            fn (int|string $clubKey): bool => is_int($clubKey)
                && $clubKey !== (int) $world['human_club_key']
                && $this->destinations->playerWillConsider($world, $player, $clubKey),
        ));

        return $buyers === [] ? null : (int) $buyers[$rng->between(0, count($buyers) - 1)];
    }
}
