<?php

namespace Tests\Feature\Api\V1;

use App\Application\Careers\SnapshotService;
use App\Domain\Football\LivingCareerEngine;
use App\Domain\Football\PlayerValuation;
use App\Models\Career;
use App\Models\User;
use Illuminate\Foundation\Testing\LazilyRefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class EconomyControllerTest extends TestCase
{
    use LazilyRefreshDatabase;

    public function test_transfer_shortlist_persists_comparison_quotes_and_can_be_removed(): void
    {
        [$user, $career] = $this->career();
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'shortlist-player', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'shortlist_key' => 'free-fa-1',
        ])->assertOk()->assertJsonPath('data.shortlist.0.key', 'free-fa-1')
            ->assertJsonPath('data.shortlist.0.available', true)
            ->assertJsonPath('data.shortlist.0.transfer_budget_charge', 0)
            ->assertJsonPath('data.shortlist.0.weekly_wage', 1250000)
            ->assertJsonPath('data.shortlist.0.signing_fee', 8125000)
            ->assertJsonPath('data.shortlist.0.agent_fee', 6500000);
        $stored = app(SnapshotService::class)->load($career->fresh());
        self::assertSame(['free-fa-1'], $stored['football']['economy']['shortlist_keys']);
        $this->getJson("/api/v1/careers/{$career->id}/economy")->assertOk()->assertJsonCount(1, 'data.shortlist');
        $this->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'remove-shortlist-player', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'shortlist_key' => 'free-fa-1',
        ])->assertOk()->assertJsonCount(0, 'data.shortlist');
        self::assertSame([], app(SnapshotService::class)->load($career->fresh())['football']['economy']['shortlist_keys']);
    }

    public function test_shortlist_cannot_add_an_owned_player(): void
    {
        [$user, $career] = $this->career();
        $world = app(SnapshotService::class)->load($career)['football'];
        $player = array_find($world['players'], fn (array $candidate): bool => (int) $candidate['club_key'] === (int) $world['human_club_key']);
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'shortlist-player', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'shortlist_key' => 'player-'.$player['player_key'],
        ])->assertConflict()->assertJsonPath('error.code', 'economy_command_rejected');
    }

    public function test_shortlist_is_bounded_and_unavailable_targets_can_be_removed(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['economy']['shortlist_keys'] = ['free-old1', 'free-old2', 'free-old3', 'free-old4', 'free-old5', 'free-old6'];
        $snapshots->commit($career, $state, 'full-shortlist', 1, 'full-shortlist');
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")->assertOk()
            ->assertJsonPath('data.shortlist.0.available', false);
        $this->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'shortlist-player', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'shortlist_key' => 'free-fa-1',
        ])->assertConflict();
        $this->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'remove-shortlist-player', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'shortlist_key' => 'free-old1',
        ])->assertOk()->assertJsonCount(5, 'data.shortlist');
    }

    public function test_reviewing_the_offer_batch_preserves_offers_players_and_cash(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $before = $snapshots->load($career);
        $keys = array_column($before['football']['economy']['incoming_offers'], 'offer_key');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'review-offers', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 1, 'offer_keys' => $keys,
        ])->assertOk()->assertJsonPath('data.incoming_offers.0.reviewed', true);

        $after = $snapshots->load($career->fresh());
        self::assertTrue($after['football']['economy']['incoming_offers'][0]['reviewed']);
        self::assertSame(array_column($before['football']['players'], 'club_key', 'player_key'), array_column($after['football']['players'], 'club_key', 'player_key'));
        self::assertSame($before['football']['economy']['cash_minor_units'], $after['football']['economy']['cash_minor_units']);
    }

    public function test_reviewing_an_unseen_offer_is_rejected_without_saving(): void
    {
        [$user, $career] = $this->career();
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'review-offers', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 1, 'offer_keys' => ['missing-offer'],
        ])->assertConflict()->assertJsonPath('error.code', 'economy_command_rejected');
        $this->assertDatabaseHas('career_heads', ['career_id' => $career->id, 'optimistic_version' => 1]);
    }

    public function test_rejection_remembers_the_price_and_match_count_for_the_player(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $before = $snapshots->load($career)['football'];
        $offer = $before['economy']['incoming_offers'][0];
        $key = $before['human_club_key'].'-'.$offer['player_key'];
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reject-offer', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 1, 'offer_key' => $offer['offer_key'],
        ])->assertOk()->assertJsonCount(0, 'data.incoming_offers');
        $after = $snapshots->load($career->fresh())['football'];
        self::assertSame(0, $after['economy']['rejected_offers'][$key]['managed_matches_played']);
        self::assertSame($offer['amount_minor_units'], $after['economy']['rejected_offers'][$key]['amount_minor_units']);
    }

    public function test_legacy_under_eighteen_contract_is_reduced_to_the_flat_youth_wage(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['players'][0]['age'] = 17;
        $state['football']['players'][0]['contract']['weekly_wage_minor_units'] = 1000000;
        unset($state['football']['players'][0]['contract']['youth_contract']);
        $snapshots->commit($career, $state, 'legacy-youth-wage', 1, 'legacy-youth-wage');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.squad_contracts.0.contract.weekly_wage_minor_units', 25000)
            ->assertJsonPath('data.squad_contracts.0.contract.youth_contract', true);
    }

    public function test_owner_sees_named_market_contract_and_finance_read_models(): void
    {
        [$user, $career] = $this->career();

        $response = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.finance.cash_minor_units', 6520500000)
            ->assertJsonPath('data.finance.available_transfer_funds_minor_units', 4347000000)
            ->assertJsonPath('data.finance.reserved_transfer_funds_minor_units', 0)
            ->assertJsonStructure(['data' => ['finance' => ['available_wage_budget_minor_units']]])
            ->assertJsonPath('data.squad_contracts.0.club_name', 'My Club')
            ->assertJsonStructure(['data' => ['club_finances' => ['My Club' => [
                'balance_minor_units', 'transfer_budget_minor_units',
                'available_transfer_funds_minor_units', 'wage_budget_minor_units',
                'available_wage_budget_minor_units', 'squad_value_minor_units',
                'overdraft_limit_minor_units',
            ]]]])
            ->assertJsonPath('data.squad_contracts.0.country', 'England')
            ->assertJsonStructure(['data' => ['club_directory' => [[
                'name', 'division', 'country', 'reputation', 'default_formation',
                'default_tactics' => ['positioning', 'possession', 'passing', 'aggression', 'defence', 'offside', 'marking'],
            ]]]])
            ->assertJsonFragment(['division' => 'European non-league'])
            ->assertJsonFragment(['division' => 'English non-league'])
            ->assertJsonFragment(['name' => 'Parma', 'division' => 'European non-league', 'country' => 'Italy'])
            ->assertJsonStructure(['data' => ['incoming_offers' => [[
                'selection_key', 'player_age', 'player_position', 'player_skill',
                'valuation_minor_units', 'weekly_wage_minor_units', 'contract_years_remaining',
            ]]]])
            ->assertJsonPath('data.incoming_offers.0.player_skill', 'Good')
            ->assertJsonPath('data.incoming_offers.0.weekly_wage_minor_units', 766666)
            ->assertJsonPath('data.free_agents.0.name', 'Jamie Mercer')
            ->assertJsonPath('data.free_agents.0.country', 'England')
            ->assertJsonStructure(['data' => ['market' => [[
                'valuation_minor_units', 'asking_price_minor_units', 'listed',
                'projected_weekly_wage_minor_units',
                'scout_report' => ['current_ability', 'potential_ability', 'trend', 'summary'],
                'player_history',
                'statistics' => ['appearances', 'substitute_appearances', 'goals', 'yellow_cards', 'red_cards'],
            ]]]])
            ->assertJsonCount(22, 'data.market.0.skills')
            ->assertJsonCount(22, 'data.free_agents.0.skills')
            ->assertJsonMissingPath('data.market.0.talent_tag')
            ->assertJsonMissingPath('data.free_agents.0.ability')
            ->assertJsonMissingPath('data.market.0.club_key');
        $directory = $response->json('data.club_directory');
        self::assertCount(15, array_filter($directory, fn (array $club): bool => $club['division'] === 'English non-league'));
        self::assertCount(81, array_filter($directory, fn (array $club): bool => $club['division'] === 'European non-league'));
    }

    public function test_legacy_new_season_save_funds_the_advertised_transfer_allocation(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['calendar']['season'] = 2;
        $state['football']['calendar']['stage'] = 'preseason-weeks';
        $state['football']['economy']['cash_minor_units'] = 780000000;
        $state['football']['economy']['transfer_budget_minor_units'] = 13800000000;
        $state['football']['economy']['budget_review']['season'] = 2;
        unset($state['football']['economy']['budget_review']['transfer_allocation_funded']);
        $snapshots->commit($career, $state, 'legacy-new-season-budget', 1, 'legacy-new-season-budget');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.finance.cash_minor_units', 13800000000)
            ->assertJsonPath('data.finance.transfer_budget_minor_units', 13800000000)
            ->assertJsonPath('data.finance.available_transfer_funds_minor_units', 13800000000)
            ->assertJsonPath('data.finance.budget_review.transfer_allocation_funded', true)
            ->assertJsonPath('data.finance.budget_review.transfer_allocation_decision', 'chairman-cash-injection')
            ->assertJsonPath('data.finance.budget_review.chairman_cash_input_minor_units', 13020000000);
    }

    public function test_legacy_season_contract_is_migrated_to_an_expired_game_contract(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['calendar']['season'] = 2;
        $state['football']['calendar']['week'] = 1;
        unset($state['football']['calendar']['contract_tick']);
        unset($state['football']['players'][0]['contract']['expires_tick']);
        $state['football']['players'][0]['contract']['expires_season'] = 1;
        $snapshots->commit($career, $state, 'legacy-season-contract', 1, 'legacy-season-contract');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.squad_contracts.0.contract.games_remaining', 0)
            ->assertJsonPath('data.squad_contracts.0.renewal.expired', true)
            ->assertJsonMissingPath('data.squad_contracts.0.contract.expires_season');
    }

    public function test_under_18_players_do_not_expose_potential_or_trend(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $index = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] !== (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($index);
        $state['football']['players'][$index]['age'] = 17;
        $snapshots->commit($career, $state, 'under-18-scout-report', 1, 'under-18-scout-report');

        $youth = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->json('data.youth_players.0');

        self::assertIsArray($youth);
        self::assertLessThan(18, $youth['age']);
        self::assertNull($youth['scout_report']['potential_ability']);
        self::assertNull($youth['scout_report']['trend']);
    }

    public function test_manager_can_move_a_player_to_reserves_and_back_to_the_main_squad(): void
    {
        [$user, $career] = $this->career();

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'move-to-reserves', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 1, 'player_key' => 0,
        ])->assertOk()
            ->assertJsonPath('data.finance.main_squad_count', 19)
            ->assertJsonPath('data.finance.reserve_squad_count', 1)
            ->assertJsonPath('data.finance.overall_squad_count', 20);

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/squad")
            ->assertOk()
            ->assertJsonPath('data.main_squad_limit', 25)
            ->assertJsonPath('data.overall_squad_limit', 35)
            ->assertJsonPath('data.players.0.squad_status', 'reserve')
            ->assertJsonPath('data.players.0.availability', 'Reserves');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'move-to-main-squad', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => 0,
        ])->assertOk()
            ->assertJsonPath('data.finance.main_squad_count', 20)
            ->assertJsonPath('data.finance.reserve_squad_count', 0);
    }

    public function test_manager_can_pay_remaining_wages_to_release_any_player_as_a_free_agent(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['players'][0]['age'] = 17;
        $state['football']['players'][0]['squad_status'] = 'reserve';
        $state['football']['players'][0]['contract']['youth_contract'] = true;
        $state['football']['players'][0]['contract']['weekly_wage_minor_units'] = 1000000;
        $state['football']['players'][0]['contract']['expires_tick'] = (int) $state['football']['calendar']['contract_tick'] + 4;
        $state['football']['players'][0]['development_profile'] = 'journeyman';
        $releasedName = (string) $state['football']['players'][0]['name'];
        $openingCash = (int) $state['football']['economy']['cash_minor_units'];
        $openingBudget = (int) $state['football']['economy']['transfer_budget_minor_units'];
        $snapshots->commit($career, $state, 'youth-release', 1, 'youth-release');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'release-player', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => 0,
        ])->assertOk()
            ->assertJsonCount(19, 'data.squad_contracts')
            ->assertJsonPath('data.finance.cash_minor_units', $openingCash - 100000)
            ->assertJsonPath('data.finance.transfer_budget_minor_units', $openingBudget - 100000);

        $world = $snapshots->load($career->fresh())['football'];
        self::assertNotContains($releasedName, array_column($world['players'], 'name'));
        self::assertContains($releasedName, array_column($world['economy']['free_agents'], 'name'));
        $releasedPlayer = current(array_filter(
            $world['economy']['free_agents'],
            fn (array $player): bool => $player['name'] === $releasedName,
        ));
        self::assertIsArray($releasedPlayer);
        self::assertArrayHasKey('assessment_seed', $releasedPlayer);
        self::assertSame('journeyman', $releasedPlayer['development_profile']);
        self::assertSame('Free agent', $world['economy']['transfer_history'][0]['to_club']);
        self::assertSame('contract-release', end($world['economy']['ledger'])['category']);
    }

    public function test_player_release_is_refused_when_remaining_wages_exceed_available_transfer_funds(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['players'][0]['contract']['weekly_wage_minor_units'] = 1000000;
        $state['football']['players'][0]['contract']['expires_tick'] = (int) $state['football']['calendar']['contract_tick'] + 4;
        $state['football']['economy']['transfer_budget_minor_units'] = 3999999;
        $snapshots->commit($career, $state, 'unaffordable-release', 1, 'unaffordable-release');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'release-player', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => 0,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'The club does not have enough available transfer funds to pay the player’s remaining wages.');

        self::assertContains(0, array_column($snapshots->load($career->fresh())['football']['players'], 'player_key'));
    }

    public function test_a_signing_above_25_main_squad_players_joins_the_reserves(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $added = 0;
        foreach ($state['football']['players'] as &$player) {
            if ((int) $player['club_key'] !== $human && $added < 5) {
                $player['club_key'] = $human;
                $added++;
            }
        }
        unset($player);
        $snapshots->commit($career, $state, 'full-main-squad', 1, 'full-main-squad');

        $negotiation = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'free_agent_key' => 'fa-1',
        ])->assertOk()->json('data.finance.free_agent_negotiations.0');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 3, 'free_agent_key' => 'fa-1',
            'weekly_wage_minor_units' => $negotiation['minimum_weekly_wage_minor_units'],
            'signing_fee_minor_units' => $negotiation['minimum_signing_fee_minor_units'],
            'agent_fee_minor_units' => $negotiation['agent_fee_minor_units'],
            'promised_role' => 'Squad player', 'years' => 2,
        ])->assertOk()
            ->assertJsonPath('data.finance.main_squad_count', 25)
            ->assertJsonPath('data.finance.reserve_squad_count', 1)
            ->assertJsonPath('data.finance.overall_squad_count', 26)
            ->assertJsonFragment(['name' => 'Jamie Mercer', 'squad_status' => 'reserve']);
    }

    public function test_available_wage_budget_is_negative_when_payroll_exceeds_the_limit(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['economy']['wage_budget_minor_units'] = 1;
        $snapshots->commit($career, $state, 'over-wage-budget', 1, 'over-wage-budget');

        $response = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk();

        self::assertLessThan(0, $response->json('data.finance.available_wage_budget_minor_units'));
    }

    public function test_finance_summary_uses_current_squad_payroll_instead_of_stale_review(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $payroll = array_sum(array_map(
            fn (array $player): int => (int) $player['contract']['weekly_wage_minor_units'],
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['economy']['budget_review']['weekly_payroll_minor_units'] = 0;
        $snapshots->commit($career, $state, 'stale-payroll', 1, 'stale-payroll');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.finance.budget_review.weekly_payroll_minor_units', $payroll)
            ->assertJsonPath(
                'data.finance.available_wage_budget_minor_units',
                (int) $state['football']['economy']['wage_budget_minor_units'] - $payroll,
            );
    }

    public function test_manager_cannot_bid_for_a_player_under_eighteen(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] !== (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($playerIndex);
        $playerKey = (int) $state['football']['players'][$playerIndex]['player_key'];
        $state['football']['players'][$playerIndex]['age'] = 17;
        $snapshots->commit($career, $state, 'scouting-youth', 1, 'scouting-youth');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => $playerKey, 'amount_minor_units' => 1,
        ])->assertConflict()
            ->assertJsonPath('error.code', 'economy_command_rejected')
            ->assertJsonPath('error.message', 'Players under 18 are not eligible for transfer bids.');
    }

    public function test_player_at_a_deep_rival_refuses_to_sign_for_the_manager(): void
    {
        [$user, $career] = $this->career('Chelsea');
        $state = app(SnapshotService::class)->load($career);
        $arsenalKey = array_find_key(
            $state['football']['clubs'],
            fn (array $club): bool => ($club['source_name'] ?? $club['name']) === 'Arsenal',
        );
        self::assertIsInt($arsenalKey);
        $player = array_find(
            $state['football']['players'],
            fn (array $candidate): bool => (int) $candidate['club_key'] === $arsenalKey
                && (int) $candidate['age'] >= 18,
        );
        self::assertIsArray($player);

        $listing = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")->assertOk();
        $candidate = collect($listing->json('data.market'))->firstWhere('selection_key', $player['player_key']);
        self::assertFalse($candidate['signing_eligibility']['eligible']);
        self::assertSame('This player will not sign for you.', $candidate['signing_eligibility']['reason']);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => $player['player_key'], 'amount_minor_units' => 100000000,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'This player will not sign for you.');
    }

    public function test_only_comparable_same_division_clubs_are_treated_as_direct_competitors(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $humanKey = (int) $state['football']['human_club_key'];
        $humanClub = $state['football']['clubs'][$humanKey];
        $humanName = (string) ($humanClub['source_name'] ?? $humanClub['name']);
        $deepRivals = [
            ['Liverpool', 'Manchester Utd'], ['Manchester Utd', 'Arsenal'],
            ['Arsenal', 'Chelsea'], ['Rangers', 'Celtic'],
        ];
        $sellingKey = array_find_key(
            $state['football']['clubs'],
            fn (array $club, int $key): bool => $key !== $humanKey
                && $club['division'] === $humanClub['division']
                && ! array_any(
                    $deepRivals,
                    fn (array $rivalry): bool => in_array($humanName, $rivalry, true)
                        && in_array((string) ($club['source_name'] ?? $club['name']), $rivalry, true),
                ),
        );
        self::assertIsInt($sellingKey);
        $sellingClub = $state['football']['clubs'][$sellingKey];
        $sellingName = (string) ($sellingClub['source_name'] ?? $sellingClub['name']);
        $playerIndex = array_find_key(
            $state['football']['players'],
            function (array $player) use ($sellingKey, $humanName, $sellingName): bool {
                if ((int) $player['club_key'] !== $sellingKey || (int) $player['age'] < 18) {
                    return false;
                }
                $identity = implode('|', [
                    $humanName, $sellingName,
                    (string) ($player['source_player_id'] ?? $player['player_key']),
                ]);

                return (int) (hexdec(substr(hash('sha256', $identity), 0, 8)) % 100) < 55;
            },
        );
        self::assertIsInt($playerIndex);
        $state['football']['clubs'][$sellingKey]['strength'] = $humanClub['strength'];
        $state['football']['players'][$playerIndex]['age'] = 20;
        $state['football']['players'][$playerIndex]['ability'] = 200;
        $snapshots->commit($career, $state, 'direct-competitor', 1, 'direct-competitor');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => $state['football']['players'][$playerIndex]['player_key'],
            'amount_minor_units' => 100000000,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'This player will not sign for you.');

        $state = $snapshots->load($career->fresh());
        $state['football']['clubs'][$sellingKey]['strength'] = max(0, (int) $humanClub['strength'] - 40);
        $snapshots->commit($career->fresh(), $state, 'not-direct-competitor', 2, 'not-direct-competitor');
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'player_key' => $state['football']['players'][$playerIndex]['player_key'],
            'amount_minor_units' => 100000000,
        ])->assertOk();
    }

    public function test_manager_cannot_offer_a_senior_contract_to_an_under_18_free_agent(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['economy']['free_agents'][0]['age'] = 17;
        $snapshots->commit($career, $state, 'under-18-free-agent', 1, 'under-18-free-agent');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'free_agent_key' => 'fa-1',
        ])->assertConflict()
            ->assertJsonPath('error.message', 'Players under 18 can only join on youth terms after a reserve-squad trial.');
    }

    public function test_player_accepts_an_adequate_renewal_and_server_returns_the_outcome(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($playerIndex);
        $state['football']['players'][$playerIndex]['contract']['expires_tick'] = 51;
        $snapshots->commit($career, $state, 'short-contract', 1, 'short-contract');

        $economy = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")->assertOk();
        $player = collect($economy->json('data.squad_contracts'))->firstWhere(
            'selection_key',
            $state['football']['players'][$playerIndex]['player_key'],
        );
        self::assertIsArray($player);
        $signingFee = (int) $player['renewal']['minimum_signing_fee_minor_units'];
        self::assertGreaterThan(0, $signingFee);
        $startingCash = (int) $economy->json('data.finance.cash_minor_units');
        $startingTransferBudget = (int) $economy->json('data.finance.transfer_budget_minor_units');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'renew', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => $player['selection_key'],
            'weekly_wage_minor_units' => $player['renewal']['minimum_weekly_wage_minor_units'],
            'signing_fee_minor_units' => $signingFee,
            'years' => 3,
        ])->assertOk()
            ->assertJsonPath('data.finance.last_contract_outcome.status', 'agreed')
            ->assertJsonPath('data.finance.last_contract_outcome.attempts', 1)
            ->assertJsonPath('data.finance.last_contract_outcome.minimum_signing_fee_minor_units', $signingFee)
            ->assertJsonPath('data.finance.last_contract_outcome.agreed_weekly_wage_minor_units', $player['renewal']['minimum_weekly_wage_minor_units'])
            ->assertJsonPath('data.finance.last_contract_outcome.agreed_contract_years', 3)
            ->assertJsonPath('data.finance.last_contract_outcome.agreed_contract_games', 156)
            ->assertJsonPath('data.finance.cash_minor_units', $startingCash - $signingFee)
            ->assertJsonPath('data.finance.transfer_budget_minor_units', $startingTransferBudget - $signingFee)
            ->assertJsonFragment([
                'category' => 'signing-on-fee',
                'amount_minor_units' => -$signingFee,
                'description' => 'Renewal signing-on fee for '.$player['name'],
            ]);

        $renewedPlayer = collect($response->json('data.squad_contracts'))->firstWhere(
            'selection_key',
            $player['selection_key'],
        );
        self::assertSame(156, $renewedPlayer['contract']['expires_tick']);
        self::assertSame(156, $renewedPlayer['contract']['games_remaining']);
    }

    public function test_renewal_with_exactly_one_year_remaining_does_not_require_a_signing_fee(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($playerIndex);
        $state['football']['players'][$playerIndex]['contract']['expires_tick'] = 52;
        $snapshots->commit($career, $state, 'one-year-contract', 1, 'one-year-contract');

        $economy = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")->assertOk();
        $player = collect($economy->json('data.squad_contracts'))->firstWhere(
            'selection_key',
            $state['football']['players'][$playerIndex]['player_key'],
        );
        self::assertIsArray($player);
        self::assertSame(0, $player['renewal']['minimum_signing_fee_minor_units']);
        $startingTransferBudget = (int) $economy->json('data.finance.transfer_budget_minor_units');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'renew', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => $player['selection_key'],
            'weekly_wage_minor_units' => $player['renewal']['minimum_weekly_wage_minor_units'],
            'signing_fee_minor_units' => 0,
            'years' => 3,
        ])->assertOk()
            ->assertJsonPath('data.finance.last_contract_outcome.status', 'agreed')
            ->assertJsonPath('data.finance.transfer_budget_minor_units', $startingTransferBudget);
    }

    public function test_renewal_signing_fee_must_be_affordable_from_available_transfer_funds(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($playerIndex);
        $playerKey = (int) $state['football']['players'][$playerIndex]['player_key'];
        $state['football']['players'][$playerIndex]['contract']['expires_tick'] = 51;
        $snapshots->commit($career, $state, 'short-contract', 1, 'short-contract');

        $economy = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")->assertOk();
        $player = collect($economy->json('data.squad_contracts'))->firstWhere('selection_key', $playerKey);
        self::assertIsArray($player);
        $signingFee = (int) $player['renewal']['minimum_signing_fee_minor_units'];

        $state = $snapshots->load($career->fresh());
        $state['football']['economy']['transfer_budget_minor_units'] = $signingFee - 1;
        $state['football']['economy']['cash_minor_units'] = $signingFee * 2;
        $snapshots->commit($career->fresh(), $state, 'insufficient-renewal-budget', 2, 'insufficient-renewal-budget');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'renew', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'player_key' => $playerKey,
            'weekly_wage_minor_units' => $player['renewal']['minimum_weekly_wage_minor_units'],
            'signing_fee_minor_units' => $signingFee,
            'years' => 3,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'The club does not have enough available transfer funds to pay the signing-on fee.');

        $unchanged = $snapshots->load($career->fresh())['football'];
        self::assertSame(51, $unchanged['players'][$playerIndex]['contract']['expires_tick']);
        self::assertSame($signingFee - 1, $unchanged['economy']['transfer_budget_minor_units']);
    }

    public function test_youth_contract_cannot_be_extended_before_the_player_turns_18(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $index = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($index);
        $playerKey = (int) $state['football']['players'][$index]['player_key'];
        $state['football']['players'][$index]['age'] = 17;
        $state['football']['players'][$index]['contract']['youth_contract'] = true;
        $snapshots->commit($career, $state, 'youth-contract', 1, 'youth-contract');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'renew', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => $playerKey, 'weekly_wage_minor_units' => 10000000,
            'signing_fee_minor_units' => 0, 'years' => 5,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'Youth contracts cannot be extended. Senior contract talks begin when the player turns 18.');
    }

    public function test_third_rejected_offer_releases_an_expired_player(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $state['football']['human_club_key'],
        );
        self::assertIsInt($playerIndex);
        $playerKey = (int) $state['football']['players'][$playerIndex]['player_key'];
        $playerName = (string) $state['football']['players'][$playerIndex]['name'];
        $state['football']['players'][$playerIndex]['age'] = 27;
        $state['football']['players'][$playerIndex]['contract']['expires_tick'] = 0;
        $snapshots->commit($career, $state, 'expiring-contract', 1, 'expiring-contract');

        foreach ([2, 3, 4] as $attempt => $version) {
            $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
                'operation' => 'renew', 'operation_id' => (string) Str::uuid(), 'expected_version' => $version,
                'player_key' => $playerKey, 'weekly_wage_minor_units' => 1,
                'signing_fee_minor_units' => 0, 'years' => 3,
            ])->assertOk();
            $response->assertJsonPath(
                'data.finance.last_contract_outcome.status',
                $attempt === 2 ? 'failed' : 'rejected',
            );
        }

        $response->assertJsonMissing(['selection_key' => $playerKey]);
        self::assertContains($playerName, array_column($response->json('data.free_agents'), 'name'));
    }

    public function test_weekly_accounts_show_attendance_and_division_based_television_income_separately(): void
    {
        [$user, $career] = $this->career();

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
        ])->assertOk();

        $entries = collect($response->json('data.finance.ledger'))->keyBy('category');
        self::assertSame(25035000, $entries['gate-and-commercial']['amount_minor_units']);
        self::assertSame('Matchday and commercial income', $entries['gate-and-commercial']['description']);
        self::assertSame(90000000, $entries['television-income']['amount_minor_units']);
        self::assertSame('Premier League television distribution', $entries['television-income']['description']);
        $computerTransfers = $response->json('data.finance.computer_transfers');
        self::assertNotEmpty($computerTransfers);
        self::assertSame(
            ['player_name', 'position', 'from_club', 'to_club'],
            array_keys($computerTransfers[0]),
        );
    }

    public function test_weekly_accounts_compact_legacy_match_animation_frames(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['match_reports'][0] = [
            'fixture_date' => '2026-08-08',
            'fixture_index' => 0,
            'ratings' => [],
            'frames' => [['simulation_tick' => 1, 'players' => []]],
        ];
        $snapshots->commit($career, $state, 'legacy-match-frames', 1, 'legacy-match-frames');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
        ])->assertOk();

        $saved = $snapshots->load($career->fresh());
        self::assertArrayNotHasKey('frames', $saved['football']['match_reports'][0]);
    }

    public function test_rejected_and_unavailable_incoming_offers_are_removed(): void
    {
        [$user, $career] = $this->career();

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reject-offer', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 1, 'offer_key' => 'opening-offer',
        ])->assertOk()->assertJsonCount(0, 'data.incoming_offers');

        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career->fresh());
        $state['football']['economy']['incoming_offers'][] = [
            'offer_key' => 'stale-offer', 'player_key' => 19, 'club_key' => 1,
            'amount_minor_units' => 180000000, 'status' => 'pending',
        ];
        $state['football']['players'][19]['club_key'] = 1;
        $snapshots->commit($career->fresh(), $state, 'stale-offer', 2, 'stale-offer');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonCount(0, 'data.incoming_offers');
    }

    public function test_under_18_players_cannot_be_listed_or_retain_incoming_offers(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['players'][0]['age'] = 17;
        $state['football']['players'][0]['listed'] = true;
        $state['football']['economy']['incoming_offers'][] = [
            'offer_key' => 'youth-offer', 'player_key' => 0, 'club_key' => 1,
            'amount_minor_units' => 180000000, 'status' => 'pending',
        ];
        $snapshots->commit($career, $state, 'under-18-offer', 1, 'under-18-offer');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonMissing(['offer_key' => 'youth-offer']);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'list-player', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => 0,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'Players under 18 cannot be transfer listed or receive transfer offers.');
    }

    public function test_club_browser_read_model_contains_every_player(): void
    {
        [$user, $career] = $this->career();
        $state = app(SnapshotService::class)->load($career);

        $response = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonStructure(['data' => ['market', 'squad_contracts', 'youth_players']]);
        $visiblePlayerKeys = array_unique(array_merge(
            array_column($response->json('data.market'), 'selection_key'),
            array_column($response->json('data.squad_contracts'), 'selection_key'),
            array_column($response->json('data.youth_players'), 'selection_key'),
        ));

        self::assertCount(count($state['football']['players']), $visiblePlayerKeys);
    }

    public function test_wage_shortfall_can_be_funded_from_the_transfer_budget_for_the_remaining_season(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $humanClubName = (string) $state['football']['clubs'][$human]['name'];
        $payroll = array_sum(array_map(
            fn (array $player): int => (int) $player['contract']['weekly_wage_minor_units'],
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['calendar']['week'] = 50;
        $state['football']['economy']['wage_budget_minor_units'] = $payroll - 1000;
        $state['football']['economy']['transfer_budget_minor_units'] = 5000;
        $snapshots->commit($career, $state, 'budget-reallocation', 1, 'budget-reallocation');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reallocate-wage-budget', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
        ])->assertOk()
            ->assertJsonPath('data.finance.wage_budget_minor_units', $payroll)
            ->assertJsonPath('data.finance.transfer_budget_minor_units', 2000)
            ->assertJsonPath('data.finance.available_transfer_funds_minor_units', 2000)
            ->assertJsonPath('data.finance.available_wage_budget_minor_units', 0)
            ->assertJsonPath("data.club_finances.{$humanClubName}.transfer_budget_minor_units", 2000)
            ->assertJsonPath('data.finance.wage_budget_reallocation.eligible', false);

        $saved = $snapshots->load($career->fresh());
        self::assertSame(2000, $saved['football']['economy']['transfer_budget_minor_units']);
        self::assertSame($payroll, $saved['football']['economy']['wage_budget_minor_units']);
    }

    public function test_wage_budget_reallocation_cannot_make_the_transfer_budget_negative(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $payroll = array_sum(array_map(
            fn (array $player): int => (int) $player['contract']['weekly_wage_minor_units'],
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['calendar']['week'] = 50;
        $state['football']['economy']['wage_budget_minor_units'] = $payroll - 1000;
        $state['football']['economy']['transfer_budget_minor_units'] = 2999;
        $snapshots->commit($career, $state, 'unaffordable-reallocation', 1, 'unaffordable-reallocation');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reallocate-wage-budget', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
        ])->assertConflict()
            ->assertJsonPath('error.code', 'economy_command_rejected');

        $saved = $snapshots->load($career->fresh());
        self::assertSame(2999, $saved['football']['economy']['transfer_budget_minor_units']);
        self::assertSame($payroll - 1000, $saved['football']['economy']['wage_budget_minor_units']);
    }

    public function test_manager_can_move_transfer_budget_into_the_weekly_wage_budget(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['calendar']['week'] = 50;
        $state['football']['economy']['transfer_budget_minor_units'] = 300000;
        $openingWageBudget = (int) $state['football']['economy']['wage_budget_minor_units'];
        $snapshots->commit($career, $state, 'budget-allocation', 1, 'budget-allocation');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'allocate-budget',
            'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
            'allocation_direction' => 'transfer-to-wage',
            'weekly_wage_minor_units' => 25000,
        ])->assertOk()
            ->assertJsonPath('data.finance.transfer_budget_minor_units', 225000)
            ->assertJsonPath('data.finance.wage_budget_minor_units', $openingWageBudget + 25000)
            ->assertJsonPath('data.finance.budget_allocation.weeks_remaining', 3)
            ->assertJsonPath('data.finance.budget_allocation.base_wage_budget_minor_units', $openingWageBudget)
            ->assertJsonPath(
                'data.finance.budget_allocation.maximum_wage_budget_minor_units',
                intdiv($openingWageBudget * 125, 100),
            );
    }

    public function test_transfer_budget_cannot_raise_wage_budget_above_one_hundred_twenty_five_percent_of_season_base(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['calendar']['week'] = 50;
        $state['football']['economy']['base_wage_budget_minor_units'] = 100000;
        $state['football']['economy']['wage_budget_minor_units'] = 124000;
        $state['football']['economy']['transfer_budget_minor_units'] = 1000000;
        $snapshots->commit($career, $state, 'seasonal-wage-ceiling', 1, 'seasonal-wage-ceiling');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'allocate-budget',
            'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
            'allocation_direction' => 'transfer-to-wage',
            'weekly_wage_minor_units' => 1001,
        ])->assertConflict()
            ->assertJsonPath('error.message', "The wage budget cannot exceed 125% of the season's base wage budget.");

        $saved = $snapshots->load($career->fresh());
        self::assertSame(124000, $saved['football']['economy']['wage_budget_minor_units']);
        self::assertSame(1000000, $saved['football']['economy']['transfer_budget_minor_units']);
    }

    public function test_over_budget_reallocation_cannot_bypass_seasonal_wage_budget_ceiling(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $firstHumanPlayer = true;
        foreach ($state['football']['players'] as &$player) {
            if ((int) $player['club_key'] !== $human) {
                continue;
            }
            $player['contract']['weekly_wage_minor_units'] = $firstHumanPlayer ? 125001 : 0;
            $firstHumanPlayer = false;
        }
        unset($player);
        $state['football']['economy']['base_wage_budget_minor_units'] = 100000;
        $state['football']['economy']['wage_budget_minor_units'] = 125000;
        $state['football']['economy']['transfer_budget_minor_units'] = 1000000;
        $snapshots->commit($career, $state, 'reallocation-wage-ceiling', 1, 'reallocation-wage-ceiling');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reallocate-wage-budget',
            'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
        ])->assertConflict()
            ->assertJsonPath('error.message', "The wage budget cannot exceed 125% of the season's base wage budget.");

        $saved = $snapshots->load($career->fresh());
        self::assertSame(125000, $saved['football']['economy']['wage_budget_minor_units']);
        self::assertSame(1000000, $saved['football']['economy']['transfer_budget_minor_units']);
    }

    public function test_manager_can_move_spare_wage_budget_into_the_transfer_budget(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $payroll = array_sum(array_map(
            fn (array $player): int => (int) $player['contract']['weekly_wage_minor_units'],
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['calendar']['week'] = 50;
        $state['football']['economy']['wage_budget_minor_units'] = $payroll + 30000;
        $state['football']['economy']['transfer_budget_minor_units'] = 100000;
        $snapshots->commit($career, $state, 'reverse-budget-allocation', 1, 'reverse-budget-allocation');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'allocate-budget',
            'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
            'allocation_direction' => 'wage-to-transfer',
            'weekly_wage_minor_units' => 20000,
        ])->assertOk()
            ->assertJsonPath('data.finance.transfer_budget_minor_units', 160000)
            ->assertJsonPath('data.finance.wage_budget_minor_units', $payroll + 10000)
            ->assertJsonPath('data.finance.available_wage_budget_minor_units', 10000);
    }

    public function test_wage_budget_cannot_be_reduced_below_current_payroll(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $payroll = array_sum(array_map(
            fn (array $player): int => (int) $player['contract']['weekly_wage_minor_units'],
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['economy']['wage_budget_minor_units'] = $payroll + 10000;
        $snapshots->commit($career, $state, 'payroll-floor', 1, 'payroll-floor');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'allocate-budget',
            'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
            'allocation_direction' => 'wage-to-transfer',
            'weekly_wage_minor_units' => 10001,
        ])->assertConflict()
            ->assertJsonPath('error.message', "The wage budget cannot be reduced below the club's current weekly payroll.");

        $saved = $snapshots->load($career->fresh());
        self::assertSame($payroll + 10000, $saved['football']['economy']['wage_budget_minor_units']);
    }

    public function test_bid_reserves_decision_once_per_market_window_and_commits_snapshot(): void
    {
        [$user, $career] = $this->career();
        $payload = [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => 1,
        ];

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", $payload)
            ->assertOk()
            ->assertJsonPath('data.finance.pending_bids.0.status', 'rejected')
            ->assertJsonPath('data.finance.pending_bids.0.rejection_reason', 'transfer_fee');

        $payload['operation_id'] = (string) Str::uuid();
        $payload['expected_version'] = 2;
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", $payload)
            ->assertConflict()->assertJsonPath('error.code', 'economy_command_rejected');

        $career->refresh();
        $state = app(SnapshotService::class)->load($career);
        self::assertSame(0, $state['football']['economy']['market_tick']);
    }

    public function test_unlisted_player_bid_uses_the_projected_age_contract_and_club_premium(): void
    {
        [$user, $career] = $this->career();
        $market = $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->json('data.market');
        $player = current(array_filter($market, fn (array $candidate): bool => ! $candidate['listed']));
        self::assertIsArray($player);
        $askingPrice = (int) $player['asking_price_minor_units'];
        self::assertGreaterThan((int) $player['valuation_minor_units'], $askingPrice);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => $player['selection_key'], 'amount_minor_units' => $askingPrice - 1,
        ])->assertOk()->assertJsonPath('data.finance.pending_bids.0.status', 'rejected');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => $player['selection_key'], 'amount_minor_units' => $askingPrice,
        ])->assertOk()->assertJsonPath('data.finance.pending_bids.1.status', 'contract_pending');
    }

    public function test_transfer_offer_cannot_exceed_three_times_valuation(): void
    {
        [$user, $career] = $this->career();
        $state = app(SnapshotService::class)->load($career);
        $player = array_find($state['football']['players'], fn (array $candidate): bool => (int) $candidate['player_key'] === 140);
        self::assertIsArray($player);
        $maximumOffer = PlayerValuation::forPlayer($player) * 3;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => $maximumOffer + 1,
        ])->assertConflict()
            ->assertJsonPath('error.message', 'A transfer offer cannot exceed 300% of the player valuation.');
    }

    public function test_legacy_finances_are_rebalanced_once_for_the_doubled_transfer_market(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        unset($state['football']['economy']['financial_model_version']);
        $state['football']['economy']['cash_minor_units'] = 100000000;
        $state['football']['economy']['transfer_budget_minor_units'] = 50000000;
        $state['football']['economy']['incoming_offers'][0]['amount_minor_units'] = 10000000;
        $snapshots->commit($career, $state, 'legacy-financial-model', 1, 'legacy-financial-model');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.finance.financial_model_version', 2)
            ->assertJsonPath('data.finance.cash_minor_units', 200000000)
            ->assertJsonPath('data.finance.transfer_budget_minor_units', 100000000)
            ->assertJsonPath('data.incoming_offers.0.amount_minor_units', 20000000)
            ->assertJsonFragment(['category' => 'market-revaluation']);
    }

    public function test_cross_user_cannot_read_or_mutate_economy(): void
    {
        [, $career] = $this->career();
        $other = User::factory()->create();

        $this->actingAs($other)->getJson("/api/v1/careers/{$career->id}/economy")->assertNotFound();
        $this->actingAs($other)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
        ])->assertNotFound();
    }

    public function test_transfer_offer_and_finance_postings_conserve_cash(): void
    {
        [$user, $career] = $this->career();
        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => 1000000000,
        ])->assertOk();
        $response->assertJsonPath('data.finance.cash_minor_units', 6520500000)
            ->assertJsonPath('data.finance.pending_bids.0.status', 'contract_pending')
            ->assertJsonPath('data.finance.available_transfer_funds_minor_units', 3347000000)
            ->assertJsonPath('data.finance.reserved_transfer_funds_minor_units', 1000000000)
            ->assertJsonCount(20, 'data.squad_contracts');
        $wage = (int) $response->json('data.finance.pending_bids.0.minimum_weekly_wage_minor_units');
        $signingFee = (int) $response->json('data.finance.pending_bids.0.minimum_signing_fee_minor_units');
        $agentFee = (int) $response->json('data.finance.pending_bids.0.agent_fee_minor_units');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 140, 'weekly_wage_minor_units' => $wage, 'years' => 3,
            'signing_fee_minor_units' => $signingFee, 'agent_fee_minor_units' => $agentFee, 'promised_role' => 'First team',
        ])->assertOk();
        $expectedCashAfterPurchase = 6520500000 - 1000000000 - $signingFee - $agentFee;
        $response->assertJsonPath('data.finance.cash_minor_units', $expectedCashAfterPurchase)
            ->assertJsonPath('data.finance.pending_bids.0.status', 'completed')
            ->assertJsonPath('data.squad_contracts.20.transfer_history.0.from_club', 'Everton')
            ->assertJsonPath('data.squad_contracts.20.transfer_history.0.to_club', 'My Club')
            ->assertJsonPath('data.squad_contracts.20.transfer_history.0.amount_minor_units', 1000000000)
            ->assertJsonPath('data.squad_contracts.20.transfer_history.0.season', 1)
            ->assertJsonPath('data.squad_contracts.20.transfer_history.0.week', 1)
            ->assertJsonCount(21, 'data.squad_contracts');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/living-career")
            ->assertOk()
            ->assertJsonPath('data.manager.transfer_history.0.player_key', 140)
            ->assertJsonPath('data.manager.transfer_history.0.amount_minor_units', 1000000000);

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'accept-offer', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'offer_key' => 'opening-offer',
        ])->assertOk();
        $response->assertJsonPath('data.finance.cash_minor_units', $expectedCashAfterPurchase + 360000000)
            ->assertJsonCount(20, 'data.squad_contracts')
            ->assertJsonCount(0, 'data.incoming_offers');
        self::assertNotContains(19, array_column($response->json('data.squad_contracts'), 'selection_key'));
        $saved = app(SnapshotService::class)->load($career->fresh());
        $soldPlayer = array_find(
            $saved['football']['players'],
            fn (array $player): bool => (int) $player['player_key'] === 19,
        );
        self::assertIsArray($soldPlayer);
        self::assertSame('My Club', $soldPlayer['transfer_history'][0]['from_club']);
        self::assertSame(360000000, $soldPlayer['transfer_history'][0]['amount_minor_units']);

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/squad")
            ->assertOk()
            ->assertJsonCount(20, 'data.players');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 4,
        ])->assertOk();
        $response->assertJsonCount(0, 'data.incoming_offers');
        $ledger = $response->json('data.finance.ledger');
        self::assertSame((int) $response->json('data.finance.cash_minor_units'), array_sum(array_column($ledger, 'amount_minor_units')));
        self::assertContains('agent-fee', array_column($ledger, 'category'));
        self::assertContains('signing-on-fee', array_column($ledger, 'category'));

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 5,
        ])->assertOk()->assertJsonCount(0, 'data.incoming_offers');
    }

    public function test_chairman_blocks_paid_transfer_contract_that_would_breach_the_wage_covenant(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['economy']['base_wage_budget_minor_units'] = $weeklyPayroll;
        $state['football']['economy']['wage_budget_minor_units'] = $weeklyPayroll;
        $snapshots->commit($career, $state, 'paid-transfer-wage-covenant', 1, 'paid-transfer-wage-covenant');

        $bid = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 140, 'amount_minor_units' => 1000000000,
        ])->assertOk();
        $minimumWage = (int) $bid->json('data.finance.pending_bids.0.minimum_weekly_wage_minor_units');
        $signingFee = (int) $bid->json('data.finance.pending_bids.0.minimum_signing_fee_minor_units');
        $agentFee = (int) $bid->json('data.finance.pending_bids.0.agent_fee_minor_units');
        $blockedWage = max($minimumWage, intdiv($weeklyPayroll, 4) + 1);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'player_key' => 140, 'weekly_wage_minor_units' => $blockedWage, 'years' => 3,
            'signing_fee_minor_units' => $signingFee, 'agent_fee_minor_units' => $agentFee, 'promised_role' => 'First team',
        ])->assertConflict()
            ->assertJsonPath('error.message', "The chairman has blocked this signing because it would breach the club's wage covenant of 125% of the season's base wage budget.");

        $saved = $snapshots->load($career->fresh());
        self::assertSame('contract_pending', $saved['football']['economy']['pending_bids'][0]['status']);
        self::assertSame(7, $saved['football']['players'][140]['club_key']);
    }

    public function test_pending_transfer_contract_can_be_cancelled_and_releases_reserved_funds(): void
    {
        [$user, $career] = $this->career();
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => 1000000000,
        ])->assertOk()
            ->assertJsonPath('data.finance.reserved_transfer_funds_minor_units', 1000000000);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'cancel-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 140,
        ])->assertOk()
            ->assertJsonCount(0, 'data.finance.pending_bids')
            ->assertJsonPath('data.finance.reserved_transfer_funds_minor_units', 0)
            ->assertJsonCount(20, 'data.squad_contracts');
    }

    public function test_rejected_contract_terms_do_not_sign_or_charge_for_the_player(): void
    {
        [$user, $career] = $this->career();
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => 1000000000,
        ])->assertOk();

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 140, 'weekly_wage_minor_units' => 1, 'years' => 3,
            'signing_fee_minor_units' => 0, 'agent_fee_minor_units' => 0, 'promised_role' => 'First team',
        ])->assertOk();

        $response->assertJsonPath('data.finance.pending_bids.0.status', 'contract_rejected')
            ->assertJsonPath('data.finance.cash_minor_units', 6520500000)
            ->assertJsonCount(20, 'data.squad_contracts');
    }

    public function test_rejected_transfer_contract_can_be_reopened_at_higher_terms_and_completed_item_expires_next_cycle(): void
    {
        [$user, $career] = $this->career();
        $bid = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => 1000000000,
        ])->assertOk();
        $originalWage = (int) $bid->json('data.finance.pending_bids.0.minimum_weekly_wage_minor_units');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 140, 'weekly_wage_minor_units' => 1, 'years' => 3,
            'signing_fee_minor_units' => 0, 'agent_fee_minor_units' => 0, 'promised_role' => 'First team',
        ])->assertOk()->assertJsonPath('data.finance.pending_bids.0.status', 'contract_rejected');

        $reopened = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reopen-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'player_key' => 140,
        ])->assertOk()
            ->assertJsonPath('data.finance.pending_bids.0.status', 'contract_pending')
            ->assertJsonPath('data.finance.pending_bids.0.renegotiation_count', 1);
        $newWage = (int) $reopened->json('data.finance.pending_bids.0.minimum_weekly_wage_minor_units');
        $newSigningFee = (int) $reopened->json('data.finance.pending_bids.0.minimum_signing_fee_minor_units');
        $newAgentFee = (int) $reopened->json('data.finance.pending_bids.0.agent_fee_minor_units');
        self::assertGreaterThan($originalWage, $newWage);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 4,
            'player_key' => 140, 'weekly_wage_minor_units' => $newWage, 'years' => 3,
            'signing_fee_minor_units' => $newSigningFee, 'agent_fee_minor_units' => $newAgentFee, 'promised_role' => 'First team',
        ])->assertOk()->assertJsonPath('data.finance.pending_bids.0.status', 'completed');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 5,
        ])->assertOk()->assertJsonCount(0, 'data.finance.pending_bids');
    }

    public function test_three_times_the_requested_agent_fee_guarantees_a_transfer_contract(): void
    {
        [$user, $career] = $this->career();
        $bid = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'player_key' => 140, 'amount_minor_units' => 1000000000,
        ])->assertOk();
        $agentFee = (int) $bid->json('data.finance.pending_bids.0.agent_fee_minor_units');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 140, 'weekly_wage_minor_units' => 1, 'years' => 1,
            'signing_fee_minor_units' => 0, 'agent_fee_minor_units' => $agentFee * 3, 'promised_role' => 'Prospect',
        ])->assertOk();

        $response->assertJsonPath('data.finance.pending_bids.0.status', 'completed')
            ->assertJsonCount(21, 'data.squad_contracts')
            ->assertJsonPath('data.finance.ledger.3.amount_minor_units', -150000000);
    }

    public function test_higher_reputation_player_rejects_lower_club_without_doubled_agent_fee(): void
    {
        [$user, $career] = $this->career('Sunderland');
        $this->fundCareer($career);
        $bid = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 0, 'amount_minor_units' => 2000000000,
        ])->assertOk()
            ->assertJsonPath('data.finance.pending_bids.0.status', 'contract_pending')
            ->assertJsonPath('data.finance.pending_bids.0.reputation_concern', true);
        $wage = (int) $bid->json('data.finance.pending_bids.0.minimum_weekly_wage_minor_units');
        $signingFee = (int) $bid->json('data.finance.pending_bids.0.minimum_signing_fee_minor_units');
        $agentFee = (int) $bid->json('data.finance.pending_bids.0.agent_fee_minor_units');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'player_key' => 0, 'weekly_wage_minor_units' => $wage, 'years' => 3,
            'signing_fee_minor_units' => $signingFee, 'agent_fee_minor_units' => $agentFee, 'promised_role' => 'Key player',
        ])->assertOk()
            ->assertJsonPath('data.finance.pending_bids.0.status', 'contract_rejected')
            ->assertJsonPath('data.finance.pending_bids.0.rejection_reason', 'club_reputation');
    }

    public function test_doubled_agent_fee_persuades_higher_reputation_player_to_join(): void
    {
        [$user, $career] = $this->career('Sunderland');
        $this->fundCareer($career);
        $bid = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'bid', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'player_key' => 0, 'amount_minor_units' => 2000000000,
        ])->assertOk();
        $wage = (int) $bid->json('data.finance.pending_bids.0.minimum_weekly_wage_minor_units');
        $signingFee = (int) $bid->json('data.finance.pending_bids.0.minimum_signing_fee_minor_units');
        $agentFee = (int) $bid->json('data.finance.pending_bids.0.agent_fee_minor_units');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-transfer-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'player_key' => 0, 'weekly_wage_minor_units' => $wage, 'years' => 3,
            'signing_fee_minor_units' => $signingFee, 'agent_fee_minor_units' => $agentFee * 2, 'promised_role' => 'Key player',
        ])->assertOk()->assertJsonPath('data.finance.pending_bids.0.status', 'completed');
        self::assertContains(0, array_column($response->json('data.squad_contracts'), 'selection_key'));
    }

    public function test_free_agent_enters_contract_talks_and_joins_after_acceptable_terms(): void
    {
        [$user, $career] = $this->career();

        $negotiation = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'free_agent_key' => 'fa-1',
        ])->assertOk();
        $wage = (int) $negotiation->json('data.finance.free_agent_negotiations.0.minimum_weekly_wage_minor_units');
        $signingFee = (int) $negotiation->json('data.finance.free_agent_negotiations.0.minimum_signing_fee_minor_units');
        $agentFee = (int) $negotiation->json('data.finance.free_agent_negotiations.0.agent_fee_minor_units');
        $negotiation->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'contract_pending')
            ->assertJsonCount(20, 'data.squad_contracts');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1', 'weekly_wage_minor_units' => $wage, 'years' => 2,
            'signing_fee_minor_units' => $signingFee, 'agent_fee_minor_units' => $agentFee, 'promised_role' => 'Squad player',
        ])->assertOk();

        $response->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'completed')
            ->assertJsonPath('data.squad_contracts.20.name', 'Jamie Mercer')
            ->assertJsonCount(1, 'data.free_agents');
        self::assertNotContains('Jamie Mercer', array_column($response->json('data.free_agents'), 'name'));
    }

    public function test_under_28_free_agent_refuses_to_become_the_squads_best_player(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $squad = array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human);
        $state['football']['economy']['free_agents'][0]['age'] = 27;
        $state['football']['economy']['free_agents'][0]['ability'] = max(array_column($squad, 'ability')) + 1;
        $snapshots->commit($career, $state, 'young-elite-free-agent', 1, 'young-elite-free-agent');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()->assertJsonPath('data.free_agents.0.signing_eligibility.eligible', false)
            ->assertJsonPath('data.free_agents.0.signing_eligibility.reason', 'A free agent under 28 will not join as the highest-ability player in your squad.');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'free_agent_key' => 'fa-1',
        ])->assertConflict()
            ->assertJsonPath('error.message', 'A free agent under 28 will not join as the highest-ability player in your squad.');
    }

    public function test_aged_28_free_agent_can_join_as_the_squads_best_player(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $squad = array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human);
        $state['football']['economy']['free_agents'][0]['age'] = 28;
        $state['football']['economy']['free_agents'][0]['ability'] = max(array_column($squad, 'ability')) + 1;
        $state['football']['economy']['free_agents'][0]['former_club_reputation'] = $state['football']['clubs'][$human]['reputation'];
        $snapshots->commit($career, $state, 'veteran-elite-free-agent', 1, 'veteran-elite-free-agent');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()->assertJsonPath('data.free_agents.0.signing_eligibility.eligible', true);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'contract_pending');
    }

    public function test_veteran_accepts_a_lower_wage_for_a_starting_role_but_not_squad_cover(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['base_seed'] = 4;
        $state['football']['economy']['free_agents'][0]['age'] = 32;
        $snapshots->commit($career, $state, 'test-veteran-wages', 1, 'test-veteran-wages');
        $send = fn (int $version, array $terms) => $this->actingAs($user)
            ->postJson("/api/v1/careers/{$career->id}/economy/commands", [
                'operation_id' => (string) Str::uuid(), 'expected_version' => $version,
                'free_agent_key' => 'fa-1', ...$terms,
            ])->assertOk();
        $offer = fn (int $version, array $demand, string $role) => $send($version, [
            'operation' => 'offer-free-agent-contract',
            'weekly_wage_minor_units' => intdiv($demand['minimum_weekly_wage_minor_units'] * 88, 100),
            'signing_fee_minor_units' => $demand['minimum_signing_fee_minor_units'],
            'agent_fee_minor_units' => $demand['agent_fee_minor_units'],
            'years' => 1, 'promised_role' => $role,
        ]);
        $terms = $send(2, ['operation' => 'negotiate-free-agent'])->json('data.finance.free_agent_negotiations.0');

        $offer(3, $terms, 'Squad player')->assertJsonPath('data.finance.free_agent_negotiations.0.rejection_reason', 'contract_wage');
        $reopened = $send(4, ['operation' => 'reopen-free-agent-contract'])->json('data.finance.free_agent_negotiations.0');
        $offer(5, $reopened, 'First team')->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'completed');
    }

    public function test_elite_free_agent_rejects_championship_contract_even_with_an_exceptional_agent_fee(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $world = &$state['football'];
        $world['clubs'][$world['human_club_key']]['division'] = 'Championship';
        $world['economy']['free_agents'][0]['age'] = 32;
        $world['economy']['free_agents'][0]['ability'] = 230;
        $snapshots->commit($career, $state, 'test-elite-league', 1, 'test-elite-league');
        $url = "/api/v1/careers/{$career->id}/economy/commands";
        $terms = $this->actingAs($user)->postJson($url, [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'free_agent_key' => 'fa-1',
        ])->assertOk()->json('data.finance.free_agent_negotiations.0');

        $this->actingAs($user)->postJson($url, [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 3, 'free_agent_key' => 'fa-1',
            'weekly_wage_minor_units' => $terms['minimum_weekly_wage_minor_units'],
            'signing_fee_minor_units' => $terms['minimum_signing_fee_minor_units'],
            'agent_fee_minor_units' => $terms['agent_fee_minor_units'] * 3,
            'years' => 1, 'promised_role' => 'First team',
        ])->assertOk()->assertJsonPath('data.finance.free_agent_negotiations.0.rejection_reason', 'league_level');
    }

    public function test_free_agent_reputation_concern_is_overcome_by_double_agent_fee(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $state['football']['clubs'][$human]['reputation'] = 'Minnow';
        $state['football']['economy']['free_agents'][0]['age'] = 28;
        $state['football']['economy']['free_agents'][0]['ability'] = 140;
        $state['football']['economy']['free_agents'][0]['former_club_reputation'] = 'National';
        $snapshots->commit($career, $state, 'free-agent-reputation', 1, 'free-agent-reputation');

        $negotiation = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.reputation_concern', true);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 3, 'free_agent_key' => 'fa-1',
            'weekly_wage_minor_units' => $negotiation->json('data.finance.free_agent_negotiations.0.minimum_weekly_wage_minor_units'),
            'years' => 2,
            'signing_fee_minor_units' => $negotiation->json('data.finance.free_agent_negotiations.0.minimum_signing_fee_minor_units'),
            'agent_fee_minor_units' => (int) $negotiation->json('data.finance.free_agent_negotiations.0.agent_fee_minor_units') * 2,
            'promised_role' => 'Key player',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'completed');
    }

    public function test_chairman_blocks_free_agent_contract_that_would_breach_the_wage_covenant(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $state['football']['economy']['base_wage_budget_minor_units'] = $weeklyPayroll;
        $state['football']['economy']['wage_budget_minor_units'] = $weeklyPayroll;
        $snapshots->commit($career, $state, 'free-agent-wage-covenant', 1, 'free-agent-wage-covenant');

        $negotiation = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1',
        ])->assertOk();
        $minimumWage = (int) $negotiation->json('data.finance.free_agent_negotiations.0.minimum_weekly_wage_minor_units');
        $signingFee = (int) $negotiation->json('data.finance.free_agent_negotiations.0.minimum_signing_fee_minor_units');
        $agentFee = (int) $negotiation->json('data.finance.free_agent_negotiations.0.agent_fee_minor_units');
        $blockedWage = max($minimumWage, intdiv($weeklyPayroll, 4) + 1);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'free_agent_key' => 'fa-1', 'weekly_wage_minor_units' => $blockedWage, 'years' => 2,
            'signing_fee_minor_units' => $signingFee, 'agent_fee_minor_units' => $agentFee, 'promised_role' => 'Squad player',
        ])->assertConflict()
            ->assertJsonPath('error.message', "The chairman has blocked this signing because it would breach the club's wage covenant of 125% of the season's base wage budget.");

        $saved = $snapshots->load($career->fresh());
        self::assertSame('contract_pending', $saved['football']['economy']['free_agent_negotiations'][0]['status']);
        self::assertContains('fa-1', array_column($saved['football']['economy']['free_agents'], 'free_agent_key'));
    }

    public function test_pending_free_agent_contract_can_be_cancelled_without_removing_the_player(): void
    {
        [$user, $career] = $this->career();
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonCount(1, 'data.finance.free_agent_negotiations');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'cancel-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonCount(0, 'data.finance.free_agent_negotiations')
            ->assertJsonPath('data.free_agents.0.name', 'Jamie Mercer')
            ->assertJsonCount(20, 'data.squad_contracts');
    }

    public function test_contract_role_recommendation_compares_the_candidate_with_current_positional_coverage(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $world = &$state['football'];
        $goalkeeper = current(array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key'] && $player['position'] === 'Goalkeeper'));
        $world['economy']['free_agents'][0]['position'] = 'Goalkeeper';
        $world['economy']['free_agents'][0]['ability'] = (int) $goalkeeper['ability'] - 10;
        $world['economy']['free_agents'][0]['skill'] = 'Good';
        $snapshots->commit($career, $state, 'autosave', 1, 'role-recommendation-coverage');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.recommended_promised_role', 'Squad player');
    }

    public function test_ace_candidate_is_always_recommended_for_the_first_team(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['economy']['free_agents'][0]['position'] = 'Goalkeeper';
        $state['football']['economy']['free_agents'][0]['ability'] = 1;
        $state['football']['economy']['free_agents'][0]['skill'] = 'Ace';
        $snapshots->commit($career, $state, 'autosave', 1, 'role-recommendation-ace');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.recommended_promised_role', 'First team');
    }

    public function test_candidate_aged_twenty_five_or_over_is_not_recommended_as_a_prospect(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['economy']['free_agents'][0]['position'] = 'Goalkeeper';
        $state['football']['economy']['free_agents'][0]['ability'] = 1;
        $state['football']['economy']['free_agents'][0]['skill'] = 'None';
        $state['football']['economy']['free_agents'][0]['age'] = 25;
        $snapshots->commit($career, $state, 'autosave', 1, 'role-recommendation-age');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.recommended_promised_role', 'Squad player');
    }

    public function test_rejected_free_agent_contract_can_be_reopened_at_higher_terms_and_completed_item_expires_next_cycle(): void
    {
        [$user, $career] = $this->career();
        $negotiation = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'free_agent_key' => 'fa-1',
        ])->assertOk();
        $originalWage = (int) $negotiation->json('data.finance.free_agent_negotiations.0.minimum_weekly_wage_minor_units');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1', 'weekly_wage_minor_units' => 1, 'years' => 2,
            'signing_fee_minor_units' => 0, 'agent_fee_minor_units' => 0, 'promised_role' => 'Squad player',
        ])->assertOk()->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'contract_rejected');

        $reopened = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'reopen-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 3,
            'free_agent_key' => 'fa-1',
        ])->assertOk()
            ->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'contract_pending')
            ->assertJsonPath('data.finance.free_agent_negotiations.0.renegotiation_count', 1);
        $newWage = (int) $reopened->json('data.finance.free_agent_negotiations.0.minimum_weekly_wage_minor_units');
        $newSigningFee = (int) $reopened->json('data.finance.free_agent_negotiations.0.minimum_signing_fee_minor_units');
        $newAgentFee = (int) $reopened->json('data.finance.free_agent_negotiations.0.agent_fee_minor_units');
        self::assertGreaterThan($originalWage, $newWage);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 4,
            'free_agent_key' => 'fa-1', 'weekly_wage_minor_units' => $newWage, 'years' => 2,
            'signing_fee_minor_units' => $newSigningFee, 'agent_fee_minor_units' => $newAgentFee, 'promised_role' => 'Squad player',
        ])->assertOk()->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'completed');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(), 'expected_version' => 5,
        ])->assertOk()->assertJsonCount(0, 'data.finance.free_agent_negotiations');
    }

    public function test_three_times_the_requested_agent_fee_guarantees_a_free_agent_contract(): void
    {
        [$user, $career] = $this->career();
        $negotiation = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'negotiate-free-agent', 'operation_id' => (string) Str::uuid(), 'expected_version' => 1,
            'free_agent_key' => 'fa-1',
        ])->assertOk();
        $agentFee = (int) $negotiation->json('data.finance.free_agent_negotiations.0.agent_fee_minor_units');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'offer-free-agent-contract', 'operation_id' => (string) Str::uuid(), 'expected_version' => 2,
            'free_agent_key' => 'fa-1', 'weekly_wage_minor_units' => 1, 'years' => 1,
            'signing_fee_minor_units' => 0, 'agent_fee_minor_units' => $agentFee * 3, 'promised_role' => 'Prospect',
        ])->assertOk();

        $response->assertJsonPath('data.finance.free_agent_negotiations.0.status', 'completed')
            ->assertJsonPath('data.squad_contracts.20.name', 'Jamie Mercer');
    }

    public function test_listing_and_withdrawing_use_the_permanent_player_key_after_reordering(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['players'] = array_values(array_reverse($state['football']['players']));
        $snapshots->commit($career, $state, 'reordered-players', 1, 'reordered-players');
        $career->refresh();

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'list-player', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => 0,
        ])->assertOk();

        $listed = $snapshots->load($career->fresh())['football']['players'];
        $player = current(array_filter($listed, fn (array $candidate): bool => (int) $candidate['player_key'] === 0));
        self::assertIsArray($player);
        self::assertTrue($player['listed']);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'withdraw-listing', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 3, 'player_key' => 0,
        ])->assertOk();

        $withdrawn = $snapshots->load($career->fresh())['football']['players'];
        $player = current(array_filter($withdrawn, fn (array $candidate): bool => (int) $candidate['player_key'] === 0));
        self::assertIsArray($player);
        self::assertFalse($player['listed']);
    }

    public function test_chairman_listed_player_cannot_be_withdrawn_while_club_is_beyond_its_overdraft_limit(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === $human
                && (int) $player['age'] >= 18,
        );
        self::assertIsInt($playerIndex);
        $playerKey = (int) $state['football']['players'][$playerIndex]['player_key'];
        $state['football']['clubs'][$human]['reputation'] = 'Minnow';
        $overdraftLimit = 10000000;
        $state['football']['players'][$playerIndex]['listed'] = true;
        $state['football']['economy']['cash_minor_units'] = -$overdraftLimit - 1;
        $state['football']['economy']['budget_review']['transfer_allocation_funded'] = true;
        $state['football']['economy']['overdraft_review'] = [
            'active' => true,
            'listed_player_count' => 1,
            'warning' => 'The chairman has transfer listed every eligible senior player.',
        ];
        $snapshots->commit($career, $state, 'overdraft-listing-lock', 1, 'overdraft-listing-lock');

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")
            ->assertOk()
            ->assertJsonPath('data.finance.cash_minor_units', -$overdraftLimit - 1)
            ->assertJsonPath('data.finance.overdraft_limit_minor_units', $overdraftLimit);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'withdraw-listing', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => $playerKey,
        ])->assertConflict()
            ->assertJsonPath(
                'error.message',
                'The chairman will not allow players to be withdrawn from the transfer list until the club is back within its overdraft limit.',
            );

        $savedPlayer = array_find(
            $snapshots->load($career->fresh())['football']['players'],
            fn (array $player): bool => (int) $player['player_key'] === $playerKey,
        );
        self::assertIsArray($savedPlayer);
        self::assertTrue($savedPlayer['listed']);
    }

    public function test_chairman_listed_player_can_be_withdrawn_once_club_is_within_its_overdraft_limit(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $playerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === $human
                && (int) $player['age'] >= 18,
        );
        self::assertIsInt($playerIndex);
        $playerKey = (int) $state['football']['players'][$playerIndex]['player_key'];
        $state['football']['clubs'][$human]['reputation'] = 'Minnow';
        $overdraftLimit = 10000000;
        $state['football']['players'][$playerIndex]['listed'] = true;
        $state['football']['economy']['cash_minor_units'] = -$overdraftLimit;
        $state['football']['economy']['budget_review']['transfer_allocation_funded'] = true;
        $state['football']['economy']['overdraft_review'] = [
            'active' => false,
            'listed_player_count' => 0,
            'warning' => null,
        ];
        $snapshots->commit($career, $state, 'overdraft-listing-restored', 1, 'overdraft-listing-restored');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'withdraw-listing', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2, 'player_key' => $playerKey,
        ])->assertOk();

        $savedPlayer = array_find(
            $snapshots->load($career->fresh())['football']['players'],
            fn (array $player): bool => (int) $player['player_key'] === $playerKey,
        );
        self::assertIsArray($savedPlayer);
        self::assertFalse($savedPlayer['listed']);
    }

    public function test_impatient_chairman_forces_a_sale_when_an_over_budget_manager_lists_nobody(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        app(LivingCareerEngine::class)->ensure($state['football']);
        $human = (int) $state['football']['human_club_key'];
        $ownedBefore = count(array_filter($state['football']['players'], fn (array $player): bool => (int) $player['club_key'] === $human));
        $state['football']['economy']['wage_budget_minor_units'] = 1;
        $state['football']['economy']['budget_review'] = [
            'season' => 1, 'weekly_payroll_minor_units' => 0, 'wage_overage_minor_units' => 0,
            'over_budget_weeks' => 0, 'status' => 'action-required', 'warning' => null,
        ];
        $state['football']['living']['board']['chairman_profile']['patience'] = 0;
        foreach ($state['football']['players'] as &$player) {
            if ((int) $player['club_key'] === $human) {
                $player['listed'] = false;
            }
        }
        unset($player);
        $snapshots->commit($career, $state, 'over-budget', 1, 'over-budget');

        foreach ([2, 3] as $version) {
            $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
                'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(),
                'expected_version' => $version,
            ])->assertOk();
        }

        $after = $snapshots->load($career->fresh())['football'];
        $ownedAfter = count(array_filter($after['players'], fn (array $player): bool => (int) $player['club_key'] === $human));
        self::assertSame($ownedBefore - 1, $ownedAfter);
        self::assertSame('forced-sale', $after['economy']['budget_review']['status']);
        self::assertTrue($after['economy']['transfer_history'][0]['forced']);
    }

    public function test_monthly_tick_charges_one_and_a_half_percent_interest_when_the_overdraft_is_used(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $state['football']['clubs'][$human]['reputation'] = 'World';
        $state['football']['clubs'][$human]['division'] = 'Premier League';
        $state['football']['clubs'][$human]['stadium_capacity'] = 0;
        $state['football']['economy']['cash_minor_units'] = -500000000;
        $state['football']['economy']['market_tick'] = 3;
        $state['football']['economy']['incoming_offers'] = [];
        $state['football']['economy']['budget_review'] = [
            'season' => 1,
            'weekly_payroll_minor_units' => 0,
            'wage_overage_minor_units' => 0,
            'over_budget_weeks' => 0,
            'board_confidence_change' => 0,
            'status' => 'within-budget',
            'warning' => null,
            'transfer_allocation_funded' => true,
        ];
        foreach ($state['football']['players'] as &$player) {
            if ((int) $player['club_key'] === $human) {
                $player['contract']['weekly_wage_minor_units'] = 0;
            }
        }
        unset($player);
        $snapshots->commit($career, $state, 'overdraft-interest', 1, 'overdraft-interest');

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
        ])->assertOk()
            ->assertJsonPath('data.finance.market_tick', 4)
            ->assertJsonPath('data.finance.cash_minor_units', -434420000)
            ->assertJsonFragment([
                'category' => 'overdraft-interest',
                'amount_minor_units' => -6420000,
                'description' => 'Monthly overdraft interest at 1.5%',
            ]);

        self::assertFalse($response->json('data.finance.embargo'));
    }

    public function test_overdraft_breach_lists_only_senior_players_and_chairman_accepts_offers_until_recovered(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $human = (int) $state['football']['human_club_key'];
        $state['football']['clubs'][$human]['reputation'] = 'Minnow';
        $state['football']['clubs'][$human]['division'] = 'Premier League';
        $state['football']['clubs'][$human]['stadium_capacity'] = 0;
        $state['football']['economy']['cash_minor_units'] = -100000000;
        $state['football']['economy']['wage_budget_minor_units'] = PHP_INT_MAX;
        $state['football']['economy']['budget_review'] = [
            'season' => 1,
            'weekly_payroll_minor_units' => 0,
            'wage_overage_minor_units' => 0,
            'over_budget_weeks' => 0,
            'board_confidence_change' => 0,
            'status' => 'within-budget',
            'warning' => null,
            'transfer_allocation_funded' => true,
        ];
        $state['football']['players'][0]['age'] = 17;
        $state['football']['players'][0]['listed'] = false;
        $adultPlayerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === $human
                && (int) $player['age'] >= 18,
        );
        self::assertIsInt($adultPlayerIndex);
        $adultPlayerKey = (int) $state['football']['players'][$adultPlayerIndex]['player_key'];
        $buyerClubKey = array_find_key(
            $state['football']['clubs'],
            fn (array $club): bool => (int) $club['club_key'] !== $human,
        );
        self::assertIsInt($buyerClubKey);
        foreach ($state['football']['players'] as &$player) {
            if ((int) $player['club_key'] === $human) {
                $player['listed'] = false;
                $player['contract']['weekly_wage_minor_units'] = 0;
            }
        }
        unset($player);
        $state['football']['economy']['incoming_offers'] = [[
            'offer_key' => 'chairman-rescue-offer',
            'player_key' => $adultPlayerKey,
            'club_key' => $buyerClubKey,
            'amount_minor_units' => 180000000,
            'status' => 'pending',
        ]];
        $snapshots->commit($career, $state, 'overdraft-breach', 1, 'overdraft-breach');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
        ])->assertOk()
            ->assertJsonPath('data.finance.overdraft_limit_minor_units', 10000000)
            ->assertJsonPath('data.finance.embargo', false)
            ->assertJsonPath('data.finance.overdraft_review.active', false)
            ->assertJsonFragment(['category' => 'chairman-player-sale']);

        $world = $snapshots->load($career->fresh())['football'];
        $youthPlayer = array_find(
            $world['players'],
            fn (array $player): bool => (int) $player['player_key'] === 0,
        );
        self::assertIsArray($youthPlayer);
        self::assertFalse($youthPlayer['listed']);
        self::assertNotContains($adultPlayerKey, array_column(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === $human,
        ), 'player_key'));
        foreach ($world['players'] as $player) {
            if ((int) $player['club_key'] === $human && (int) $player['age'] >= 18) {
                self::assertTrue($player['listed']);
            }
        }
        self::assertTrue($world['economy']['transfer_history'][0]['forced']);
        self::assertGreaterThanOrEqual(-10000000, $world['economy']['cash_minor_units']);
    }

    public function test_wage_overspend_gradually_reduces_board_confidence_until_resolved(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        app(LivingCareerEngine::class)->ensure($state['football']);
        $human = (int) $state['football']['human_club_key'];
        $state['football']['economy']['wage_budget_minor_units'] = 1;
        $state['football']['living']['board']['confidence'] = 60;
        $state['football']['living']['board']['chairman_profile']['patience'] = 50;
        foreach ($state['football']['players'] as &$player) {
            if ((int) $player['club_key'] === $human) {
                $player['listed'] = true;
                break;
            }
        }
        unset($player);
        $snapshots->commit($career, $state, 'over-wage-budget', 1, 'confidence-erosion');

        $confidence = [];
        foreach ([2, 3] as $version) {
            $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
                'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(),
                'expected_version' => $version,
            ])->assertOk();
            $confidence[] = $snapshots->load($career->fresh())['football']['living']['board']['confidence'];
        }

        self::assertLessThan(60, $confidence[0]);
        self::assertLessThan($confidence[0], $confidence[1]);

        $state = $snapshots->load($career->fresh());
        $state['football']['economy']['wage_budget_minor_units'] = PHP_INT_MAX;
        $snapshots->commit($career, $state, 'within-wage-budget', 4, 'confidence-erosion-resolved');
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/economy/commands", [
            'operation' => 'market-tick', 'operation_id' => (string) Str::uuid(),
            'expected_version' => 5,
        ])->assertOk();
        $resolved = $snapshots->load($career->fresh())['football'];

        self::assertSame($confidence[1], $resolved['living']['board']['confidence']);
        self::assertSame(0, $resolved['economy']['budget_review']['board_confidence_change']);
    }

    /** @return array{User, Career} */
    private function career(string $clubName = 'My Club'): array
    {
        $user = User::factory()->create();
        DB::table('credit_wallets')->insert(['user_id' => $user->id, 'balance' => 50, 'unlimited' => false, 'created_at' => now(), 'updated_at' => now()]);
        DB::table('credit_ledger')->insert(['user_id' => $user->id, 'entry_type' => 'test_grant', 'amount' => 50, 'balance_after' => 50, 'reference' => 'economy-grant:'.$user->id, 'actor_user_id' => null, 'reason' => 'Test allocation', 'created_at' => now()]);
        $this->actingAs($user)->postJson('/api/v1/careers', ['name' => 'Economy career', 'club_name' => $clubName])->assertCreated();

        return [$user, Career::query()->sole()];
    }

    private function fundCareer(Career $career): void
    {
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['economy']['cash_minor_units'] = 3000000000;
        $state['football']['economy']['transfer_budget_minor_units'] = 2000000000;
        $state['football']['economy']['ledger'][0]['amount_minor_units'] = 3000000000;
        $state['football']['economy']['ledger'][0]['balance_minor_units'] = 3000000000;
        $snapshots->commit($career, $state, 'autosave', 1, 'fund-reputation-test');
        $career->refresh();
    }
}
