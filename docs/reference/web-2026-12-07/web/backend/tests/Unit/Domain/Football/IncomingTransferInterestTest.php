<?php

namespace Tests\Unit\Domain\Football;

use App\Domain\Football\IncomingTransferInterest;
use App\Domain\Football\PlayerValuation;
use App\Domain\Football\WorldFactory;
use Tests\TestCase;

class IncomingTransferInterestTest extends TestCase
{
    public function test_a_similar_bid_from_any_buyer_is_suppressed_until_five_managed_matches_have_elapsed(): void
    {
        $world = $this->worldWithTransferTarget(26, 160, 'Good', true);
        $offer = $this->firstOffer($world, 'transfer-listed');
        $key = $world['human_club_key'].'-'.$offer['player_key'];
        $world['economy']['rejected_offers'][$key] = [
            'managed_matches_played' => 3,
            'amount_minor_units' => $offer['amount_minor_units'],
        ];
        $world['managed_matches_played'] = 7;
        self::assertNull(app(IncomingTransferInterest::class)->generate($world));
        $world['managed_matches_played'] = 8;
        self::assertSame($offer, app(IncomingTransferInterest::class)->generate($world));
    }

    public function test_bid_must_be_at_least_ten_percent_higher_to_break_the_cooldown(): void
    {
        $world = $this->worldWithTransferTarget(26, 160, 'Good', true);
        $offer = $this->firstOffer($world, 'transfer-listed');
        $key = $world['human_club_key'].'-'.$offer['player_key'];
        $threshold = intdiv($offer['amount_minor_units'] * 10, 11);
        $world['economy']['rejected_offers'][$key] = [
            'managed_matches_played' => 0,
            'amount_minor_units' => $threshold + 1,
        ];

        self::assertNull(app(IncomingTransferInterest::class)->generate($world));
        $world['economy']['rejected_offers'][$key]['amount_minor_units'] = $threshold;
        self::assertSame($offer, app(IncomingTransferInterest::class)->generate($world));
    }

    public function test_rejections_from_older_saves_keep_their_original_cooldown(): void
    {
        $world = $this->worldWithTransferTarget(26, 160, 'Good', true);
        $offer = $this->firstOffer($world, 'transfer-listed');
        $key = $world['human_club_key'].'-'.$offer['player_key'].'-'.$offer['club_key'];
        $world['economy']['rejected_offers'][$key] = [
            'tick' => $world['economy']['market_tick'] - 3,
            'amount_minor_units' => $offer['amount_minor_units'],
        ];

        self::assertNull(app(IncomingTransferInterest::class)->generate($world));
        $world['economy']['rejected_offers'][$key]['tick']--;
        self::assertSame($offer, app(IncomingTransferInterest::class)->generate($world));
    }

    public function test_existing_pending_bid_is_not_duplicated(): void
    {
        $world = $this->worldWithTransferTarget(26, 160, 'Good', true);
        $offer = $this->firstOffer($world, 'transfer-listed');
        $world['economy']['incoming_offers'] = [$offer];

        self::assertNull(app(IncomingTransferInterest::class)->generate($world));
    }

    public function test_opponent_targets_unlisted_player_who_excelled_against_them(): void
    {
        $world = app(WorldFactory::class)->create(0x4741, 'Chelsea');
        $world['economy']['incoming_offers'] = [];
        $world['players'][0]['listed'] = false;
        $world['match_reports'][0] = [
            'fixture_index' => 0,
            'fixture_date' => '2026-08-08',
            'home_club' => 'Chelsea',
            'away_club' => 'Manchester Utd',
            'ratings' => [
                ['player_key' => 0, 'rating_tenths' => 91],
                ['player_key' => 1, 'rating_tenths' => 79],
            ],
        ];
        $opponentKey = array_search('Manchester Utd', array_column($world['clubs'], 'name'), true);

        $offer = $this->firstOffer($world, 'opponent-performance');

        self::assertIsInt($opponentKey);
        self::assertIsArray($offer);
        self::assertSame(0, $offer['player_key']);
        self::assertSame($opponentKey, $offer['club_key']);
        self::assertSame('opponent-performance', $offer['interest_reason']);
        self::assertGreaterThan(0, $offer['amount_minor_units']);
        self::assertSame('2026-08-08:0', $world['economy']['last_interest_report']);
    }

    public function test_under_18_player_cannot_attract_any_transfer_offer(): void
    {
        $world = app(WorldFactory::class)->create(0x4741, 'Chelsea');
        $world['economy']['market_tick'] = 2;
        $world['economy']['incoming_offers'] = [];
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] !== (int) $world['human_club_key']) {
                continue;
            }
            if ((int) $player['player_key'] === 0) {
                $player['age'] = 17;
                $player['listed'] = true;

                continue;
            }
            $player['club_key'] = 1;
        }
        unset($player);
        $world['match_reports'][0] = [
            'fixture_index' => 0,
            'fixture_date' => '2026-08-08',
            'home_club' => 'Chelsea',
            'away_club' => 'Manchester Utd',
            'ratings' => [['player_key' => 0, 'rating_tenths' => 95]],
        ];

        $offer = app(IncomingTransferInterest::class)->generate($world);

        self::assertNull($offer);
    }

    public function test_incoming_offer_only_comes_from_a_club_the_player_would_join(): void
    {
        $world = app(WorldFactory::class)->create(0x4741, 'Chelsea');
        $world['economy']['market_tick'] = 2;
        foreach ($world['clubs'] as &$club) {
            if ((int) $club['club_key'] === (int) $world['human_club_key']) {
                $club['reputation'] = 'World';

                continue;
            }
            $club['reputation'] = 'Minnow';
            $club['chairman_profile']['ambition'] = 0;
        }
        unset($club);
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] !== (int) $world['human_club_key']) {
                continue;
            }
            if ((int) $player['player_key'] === 0) {
                $player['age'] = 24;
                $player['ability'] = 190;
                $player['skill'] = 'Superb';
                $player['listed'] = true;
            } else {
                $player['club_key'] = 1;
            }
        }
        unset($player);

        $offer = app(IncomingTransferInterest::class)->generate($world);

        self::assertNull($offer);
    }

    public function test_proactive_scouting_strongly_favours_young_regular_starters(): void
    {
        $world = app(WorldFactory::class)->create(0x4741, 'Chelsea');
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] === (int) $world['human_club_key'] && ! in_array((int) $player['player_key'], [0, 1, 2, 3], true)) {
                $player['club_key'] = 1;
            }
        }
        unset($player);
        $world['players'][0]['age'] = 21;
        $world['players'][1]['age'] = 21;
        $world['players'][2]['age'] = 34;
        $world['players'][3]['age'] = 34;
        foreach ([0, 1, 2, 3] as $playerKey) {
            $world['players'][$playerKey]['listed'] = false;
        }
        $world['season_statistics'] = [
            'clubs' => [0 => ['played' => 20]],
            'players' => [
                0 => ['appearances' => 20, 'substitute_appearances' => 0],
                1 => ['appearances' => 0, 'substitute_appearances' => 0],
                2 => ['appearances' => 20, 'substitute_appearances' => 0],
                3 => ['appearances' => 0, 'substitute_appearances' => 0],
            ],
        ];
        $counts = array_fill_keys([0, 1, 2, 3], 0);
        $interest = app(IncomingTransferInterest::class);

        for ($tick = 1; $tick <= 1000; $tick++) {
            $world['economy']['market_tick'] = $tick;
            $offer = $interest->generate($world);
            if ($offer === null) {
                continue;
            }
            $counts[$offer['player_key']]++;
        }

        self::assertGreaterThan($counts[1], $counts[0]);
        self::assertGreaterThan($counts[2], $counts[0]);
        self::assertGreaterThan($counts[3], $counts[2]);
        self::assertGreaterThanOrEqual(210, array_sum($counts));
        self::assertLessThanOrEqual(290, array_sum($counts));
    }

    public function test_listed_players_raise_offer_frequency_and_receive_eighty_percent_of_interest(): void
    {
        $world = app(WorldFactory::class)->create(0x4741, 'Chelsea');
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] === (int) $world['human_club_key']) {
                $player['listed'] = (int) $player['player_key'] === 0;
            }
        }
        unset($player);
        $interest = app(IncomingTransferInterest::class);
        $listedOffers = 0;
        $ordinaryOffers = 0;

        for ($tick = 1; $tick <= 1000; $tick++) {
            $world['economy']['market_tick'] = $tick;
            $offer = $interest->generate($world);
            if ($offer === null) {
                continue;
            }
            if ($offer['interest_reason'] === 'transfer-listed') {
                $listedOffers++;
            } else {
                $ordinaryOffers++;
            }
        }

        $offerCount = $listedOffers + $ordinaryOffers;
        self::assertGreaterThanOrEqual(600, $offerCount);
        self::assertLessThanOrEqual(720, $offerCount);
        self::assertGreaterThanOrEqual(75, intdiv($listedOffers * 100, $offerCount));
        self::assertLessThanOrEqual(85, intdiv($listedOffers * 100, $offerCount));
    }

    public function test_young_player_offer_is_between_ten_and_one_hundred_fifty_percent_above_value(): void
    {
        $world = $this->worldWithTransferTarget(age: 21, ability: 240, skill: 'Ace');
        $valuation = PlayerValuation::forPlayer($world['players'][0]);

        $offer = $this->firstOffer($world, 'scouted-target');

        self::assertIsArray($offer);
        self::assertSame(0, $offer['player_key']);
        self::assertGreaterThanOrEqual(intdiv($valuation * 110, 100), $offer['amount_minor_units']);
        self::assertLessThanOrEqual(intdiv($valuation * 250, 100), $offer['amount_minor_units']);
    }

    public function test_young_player_offer_premium_increases_with_ability(): void
    {
        $developingWorld = $this->worldWithTransferTarget(age: 21, ability: 80, skill: 'Not bad');
        $eliteWorld = $this->worldWithTransferTarget(age: 21, ability: 240, skill: 'Ace');
        $developingValuation = PlayerValuation::forPlayer($developingWorld['players'][0]);
        $eliteValuation = PlayerValuation::forPlayer($eliteWorld['players'][0]);

        $developingOffer = $this->firstOffer($developingWorld, 'scouted-target');
        $eliteOffer = $this->firstOffer($eliteWorld, 'scouted-target');

        self::assertIsArray($developingOffer);
        self::assertIsArray($eliteOffer);
        $developingPremium = intdiv($developingOffer['amount_minor_units'] * 10000, $developingValuation) - 10000;
        $elitePremium = intdiv($eliteOffer['amount_minor_units'] * 10000, $eliteValuation) - 10000;
        self::assertGreaterThan($developingPremium, $elitePremium);
    }

    public function test_elite_player_over_24_offer_remains_between_ten_and_forty_percent_above_value(): void
    {
        $world = $this->worldWithTransferTarget(age: 25, ability: 240, skill: 'Ace');
        $valuation = PlayerValuation::forPlayer($world['players'][0]);

        $offer = $this->firstOffer($world, 'scouted-target');

        self::assertIsArray($offer);
        self::assertGreaterThanOrEqual(intdiv($valuation * 110, 100), $offer['amount_minor_units']);
        self::assertLessThanOrEqual(intdiv($valuation * 140, 100), $offer['amount_minor_units']);
    }

    public function test_listed_player_offer_is_between_ninety_and_one_hundred_percent_of_value(): void
    {
        $world = $this->worldWithTransferTarget(age: 25, ability: 195, skill: 'Superb', listed: true);
        $valuation = PlayerValuation::forPlayer($world['players'][0]);

        $offer = $this->firstOffer($world, 'transfer-listed');

        self::assertIsArray($offer);
        self::assertGreaterThanOrEqual(intdiv($valuation * 90, 100), $offer['amount_minor_units']);
        self::assertLessThanOrEqual($valuation, $offer['amount_minor_units']);
    }

    /** @return array<string, mixed> */
    private function worldWithTransferTarget(int $age, int $ability, string $skill, bool $listed = false): array
    {
        $world = app(WorldFactory::class)->create(0x4741, 'Chelsea');
        $world['economy']['market_tick'] = 2;
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] !== (int) $world['human_club_key']) {
                continue;
            }
            if ((int) $player['player_key'] === 0) {
                $player['age'] = $age;
                $player['ability'] = $ability;
                $player['skill'] = $skill;
                $player['listed'] = $listed;

                continue;
            }
            $player['club_key'] = 1;
        }
        unset($player);

        return $world;
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    private function firstOffer(array &$world, string $reason): array
    {
        $interest = app(IncomingTransferInterest::class);
        for ($tick = 1; $tick <= 200; $tick++) {
            $world['economy']['market_tick'] = $tick;
            $offer = $interest->generate($world);
            if ($offer !== null && $offer['interest_reason'] === $reason) {
                return $offer;
            }
        }

        self::fail("No {$reason} offer was generated within 200 market weeks.");
    }
}
