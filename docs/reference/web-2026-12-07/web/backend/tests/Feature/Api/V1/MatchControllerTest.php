<?php

namespace Tests\Feature\Api\V1;

use App\Application\Careers\SnapshotService;
use App\Domain\Football\LivingCareerEngine;
use App\Domain\Football\PlayerDevelopmentPlans;
use App\Domain\Football\TeamTactics;
use App\Models\Career;
use App\Models\User;
use Illuminate\Foundation\Testing\LazilyRefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use PHPUnit\Framework\Attributes\PreserveGlobalState;
use PHPUnit\Framework\Attributes\RunInSeparateProcess;
use Tests\TestCase;

class MatchControllerTest extends TestCase
{
    use LazilyRefreshDatabase;

    public function test_competitive_development_minutes_follow_a_live_substitution(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        app(LivingCareerEngine::class)->ensure($state['football']);
        foreach ([18, 8] as $key) {
            $state['football']['players'][$key]['age'] = 20;
            PlayerDevelopmentPlans::set($state['football'], $key, $state['football']['players'][$key]['position'], 900);
        }
        $snapshots->commit($career, $state, 'development-plans', 2, 'development-plans');
        $payload = [...$this->payload(), 'expected_version' => 3];
        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)->assertOk();
        $lineup = $payload['starting'];
        $lineup[10] = 8;
        $this->postJson("/api/v1/careers/{$career->id}/matches/live-management", [
            'operation' => 'substitution', 'operation_id' => (string) Str::uuid(), 'expected_version' => 4,
            'fixture_index' => 0, 'minute' => 67, 'formation' => '4-4-2', 'lineup' => $lineup,
            'tactics' => TeamTactics::defaults(), 'outgoing_player_key' => 18, 'incoming_player_key' => 8,
        ])->assertOk();
        $plans = $snapshots->load($career->fresh())['football']['living']['development_plans'];
        self::assertSame(67, $plans['0-18']['minutes']);
        self::assertSame(23, $plans['0-8']['minutes']);
    }

    public function test_rate_limited_application_routes_allow_two_hundred_requests_per_minute(): void
    {
        $routeNames = [
            'api.v1.careers.loads.store',
            'api.v1.careers.matches.store',
            'api.v1.careers.matches.live-management',
            'api.v1.careers.season-completions.store',
            'api.v1.careers.economy.command',
            'api.v1.careers.living.command',
            'api.v1.commerce.orders.store',
            'api.v1.commerce.chairmen.redeem',
        ];

        foreach ($routeNames as $routeName) {
            $route = app('router')->getRoutes()->getByName($routeName);

            self::assertNotNull($route);
            self::assertContains('throttle:200,1', $route->gatherMiddleware());
        }
    }

    #[RunInSeparateProcess]
    #[PreserveGlobalState(false)]
    public function test_owner_plays_match_autosaves_and_receives_named_timeline_without_internal_diagnostics(): void
    {
        [$user, $career] = $this->career();
        $previousMemoryLimit = (string) ini_get('memory_limit');
        ini_set('memory_limit', '96M');
        memory_reset_peak_usage();

        try {
            $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $this->payload());
            $peakMemory = memory_get_peak_usage(true);
        } finally {
            ini_set('memory_limit', $previousMemoryLimit);
        }
        $response->assertOk()
            ->assertJsonPath('data.match.home_club', 'My Club')
            ->assertJsonPath('data.match.playback_mode', 'full')
            ->assertJsonPath('data.match.competition', 'Premier League')
            ->assertJsonPath('data.match.competition_round', 1)
            ->assertJsonPath('data.match.fixture_index', 0)
            ->assertJsonPath('data.match.fixture_date', '2026-08-08')
            ->assertJsonPath('data.match.formations.home', '4-4-2')
            ->assertJsonPath('data.match.match_week', 5)
            ->assertJsonPath('data.match.next_week', 6)
            ->assertJsonPath('data.match.result_source', 'engine_final_state')
            ->assertJsonPath('data.match.stadium.size', 'large')
            ->assertJsonPath('data.match.stadium.night', false)
            ->assertJsonStructure(['data' => ['match' => ['stadium' => ['size', 'capacity', 'variant', 'night']]]])
            ->assertJsonStructure(['data' => ['match' => ['home_team_strength', 'away_team_strength', 'cup_progression']]])
            ->assertJsonStructure(['data' => ['match' => ['manager_news']]])
            ->assertJsonStructure(['data' => ['match' => ['season_narrative' => [
                'result', 'chairman_statement', 'dressing_room_reaction',
                'context' => ['kind', 'label', 'detail', 'points_gap', 'matches_remaining'],
            ]]]])
            ->assertJsonStructure(['data' => ['match' => ['statistics' => [
                'home' => ['possession', 'shots', 'shots_on_target', 'fouls', 'yellow_cards', 'red_cards'],
                'away' => ['possession', 'shots', 'shots_on_target', 'fouls', 'yellow_cards', 'red_cards'],
            ]]]])
            ->assertJsonCount(11, 'data.match.lineups.home')
            ->assertJsonCount(11, 'data.match.lineups.away')
            ->assertJsonCount(23, 'data.match.ratings')
            ->assertJsonPath('data.match.frames.0.players_packed', true)
            ->assertJsonPath('data.match.frames.0.players.0', 0)
            ->assertJsonPath('data.match.frame_player_identities.0.player_name', 'David Cech')
            ->assertJsonPath('data.match.frame_player_identities.0.side', 'home')
            ->assertJsonPath('data.match.lineups.home.0.position', 'Goalkeeper')
            ->assertJsonPath('data.match.lineups.home.0.assigned_role', 'Goalkeeper')
            ->assertJsonPath('data.match.lineups.home.0.suitability', 'Natural')
            ->assertJsonStructure(['data' => ['match' => ['lineups' => ['home' => [['age', 'rating']], 'away' => [['age', 'rating']]]]]])
            ->assertJsonStructure([
                'data' => ['match' => ['timeline' => [[
                    'simulation_tick', 'commentary_id',
                    'actor_position' => ['x', 'y'],
                    'ball_from' => ['x', 'y'],
                    'ball_to' => ['x', 'y'],
                ]]]],
            ])
            ->assertJsonMissingPath('data.match.diagnostics')
            ->assertJsonMissingPath('data.match.timeline.0.player_key')
            ->assertJsonMissingPath('data.match.timeline.0.primary_player_id')
            ->assertJsonMissingPath('data.match.timeline.0.player_positions');
        self::assertLessThan(96 * 1024 * 1024, $peakMemory);
        self::assertLessThan(512 * 1024, strlen((string) $response->getContent()));
        $response->assertJsonMissingPath('data.match.frame_player_identities.0.player_key');
        $this->assertDatabaseHas('career_heads', ['career_id' => $career->id, 'optimistic_version' => 3]);
        $career->refresh();
        self::assertSame(6, $career->game_week);
        $state = app(SnapshotService::class)->load($career);
        self::assertSame(6, $state['football']['calendar']['week']);
        $report = $state['football']['match_reports'][0];
        self::assertSame(2, $report['report_version']);
        self::assertSame(0, $report['fixture_index']);
        self::assertSame('Premier League', $report['competition']);
        self::assertSame($response->json('data.match.stadium.size'), $report['stadium']['size']);
        self::assertSame($response->json('data.match.stadium.capacity'), $report['stadium']['capacity']);
        self::assertSame($response->json('data.match.stadium.variant'), $report['stadium']['variant']);
        self::assertSame($response->json('data.match.stadium.night'), $report['stadium']['night']);
        self::assertSame('home', $report['live_management']['side']);
        self::assertSame('4-4-2', $report['live_management']['formation']);
        self::assertSame($this->payload()['starting'], $report['live_management']['lineup']);
        self::assertSame($this->payload()['bench'], $report['live_management']['bench']);
        self::assertEquals($response->json('data.match.statistics'), $report['statistics']);
        self::assertArrayNotHasKey('frames', $report);
        self::assertSame(100, $report['statistics']['home']['possession'] + $report['statistics']['away']['possession']);
        self::assertNotEmpty($report['timeline']);
        self::assertArrayNotHasKey('player_positions', $report['timeline'][0]);
        self::assertArrayNotHasKey('goals', $report);
        self::assertSame(1, $state['football']['tables'][0]['played']);
        self::assertSame(40, count(array_filter(
            $state['football']['fixtures'],
            fn (array $fixture): bool => $fixture['date'] === '2026-08-08' && $fixture['home_goals'] !== null,
        )));
        self::assertSame([], array_values(array_filter(
            $state['football']['tables'],
            fn (array $row): bool => $row['played'] !== 1,
        )));
        self::assertNull($state['football']['fixtures'][1]['home_goals']);
        self::assertSame($state['football']['tables'][0]['rank'], $state['football']['living']['board']['league_position']);
        self::assertArrayHasKey('last_assessment', $state['football']['living']['board']);
        self::assertSame(3, $state['football']['living']['youth']['trialists'][0]['trial_matches_remaining']);
        self::assertSame(1, $state['football']['living']['youth']['trialists'][0]['trial_matches_completed']);
        self::assertTrue($state['football']['living']['youth']['trialists'][0]['review_pending']);
        self::assertArrayHasKey(0, $state['football']['confidence_runs']);
        self::assertArrayNotHasKey(1, $state['football']['season_statistics']['players']);
        self::assertSame(
            $response->json('data.match.away_goals'),
            $state['football']['season_statistics']['players'][0]['goals_conceded'],
        );
        self::assertStringNotContainsString('club_key', (string) $response->getContent());
    }

    public function test_instant_result_retains_compact_key_actions_for_replay(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['playback_mode'] = 'instant';

        $response = $this->actingAs($user)
            ->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertOk()
            ->assertJsonPath('data.match.playback_mode', 'instant');
        $timeline = $response->json('data.match.timeline');

        self::assertNotEmpty($timeline);
        self::assertSame([], array_filter(
            $timeline,
            fn (array $action): bool => ! in_array($action['importance'], ['promising', 'major', 'critical'], true),
        ));
    }

    #[RunInSeparateProcess]
    #[PreserveGlobalState(false)]
    public function test_mature_career_reaches_team_lineups_within_production_memory_limit(): void
    {
        [$user, $career] = $this->career(false);
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $timeline = [];
        for ($action = 1; $action <= 80; $action++) {
            $timeline[] = [
                'action_id' => $action,
                'phase' => (int) ceil($action / 20),
                'minute' => min(90, $action),
                'side' => $action % 2 === 0 ? 'home' : 'away',
                'outcome' => $action % 9 === 0 ? 'shot-saved' : 'build-up',
                'player_name' => 'Historical player '.($action % 22),
                'commentary_id' => 'historical-action-'.$action,
                'commentary' => 'A completed match action retained for the career report archive.',
            ];
        }
        for ($report = 0; $report < 100; $report++) {
            $state['football']['match_reports'][1000 + $report] = [
                'report_version' => 2,
                'fixture_index' => 1000 + $report,
                'competition' => 'Premier League',
                'competition_round' => ($report % 38) + 1,
                'fixture_date' => '2025-08-08',
                'home_club' => 'Historical Home',
                'away_club' => 'Historical Away',
                'home_goals' => $report % 4,
                'away_goals' => ($report + 1) % 3,
                'timeline' => $timeline,
            ];
        }
        $snapshots->commit($career, $state, 'mature-career', 1, 'mature-career-memory');
        unset($state, $timeline);
        gc_collect_cycles();
        $career->refresh();
        $payload = $this->payload();
        $payload['fixture_index'] = -4;
        $payload['expected_version'] = 2;
        $previousMemoryLimit = (string) ini_get('memory_limit');
        ini_set('memory_limit', '96M');

        try {
            $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload);
        } finally {
            ini_set('memory_limit', $previousMemoryLimit);
        }

        $response->assertOk()
            ->assertJsonPath('data.match.fixture_index', -4)
            ->assertJsonPath('data.match.competition', 'Pre-season friendly')
            ->assertJsonCount(11, 'data.match.lineups.home')
            ->assertJsonPath('data.match.frames.0.players.0', 0)
            ->assertJsonPath('data.match.frame_player_identities.0.player_name', 'David Cech');
    }

    public function test_match_report_announces_a_future_board_review_without_dismissing_the_manager(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        app(LivingCareerEngine::class)->ensure($state['football']);
        $state['football']['living']['board']['confidence'] = 0;
        $state['football']['living']['board']['appointment_matches_played'] = 30;
        $snapshots->commit($career, $state, 'autosave', 2, 'pending-board-review');

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", [
            ...$this->payload(), 'expected_version' => 3, 'playback_mode' => 'instant',
        ])->assertOk()
            ->assertJsonPath('data.match.match_week', 5)
            ->assertJsonPath('data.match.board_review.stage', 'scheduled')
            ->assertJsonPath('data.match.board_review.week', 7)
            ->assertJsonPath('data.match.board_review.detail', 'The manager’s future will be reviewed after Week 7.');

        $saved = $snapshots->load($career->fresh())['football']['living'];
        self::assertSame('employed', $saved['manager']['status']);
        self::assertSame(7, $saved['board']['performance_review']['due']);
        self::assertFalse($saved['board']['performance_review']['backed']);
    }

    public function test_match_uses_permanent_player_keys_after_player_storage_is_reindexed(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['players'] = array_values(array_reverse($state['football']['players']));
        $snapshots->commit($career, $state, 'autosave', 2, 'reindex-players');
        $payload = $this->payload();
        $payload['expected_version'] = 3;

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload);

        $response->assertOk()
            ->assertJsonCount(11, 'data.match.lineups.home')
            ->assertJsonPath('data.match.lineups.home.0.name', 'David Cech')
            ->assertJsonPath('data.match.lineups.home.0.position', 'Goalkeeper');

        $career->refresh();
        $saved = $snapshots->load($career);
        self::assertArrayNotHasKey(1, $saved['football']['season_statistics']['players']);
        self::assertSame('David Cech', $saved['football']['match_reports'][0]['live_management']['engine_names'][0]);
    }

    public function test_playing_a_match_expires_contracts_on_the_game_clock(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $playerName = (string) $state['football']['players'][0]['name'];
        $state['football']['players'][0]['contract']['expires_tick'] = 1;
        $snapshots->commit($career, $state, 'contract-due-next-game', 2, 'contract-due-next-game');
        $payload = $this->payload();
        $payload['expected_version'] = 3;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)->assertOk();

        $saved = $snapshots->load($career->fresh());
        self::assertSame(1, $saved['football']['calendar']['contract_tick']);
        self::assertSame('pending', $saved['football']['players'][0]['contract']['renewal_status']);
        self::assertContains($playerName, $saved['football']['calendar']['expired_contracts']);
    }

    public function test_playing_a_match_compacts_legacy_historical_animation_data(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $state['football']['match_reports'][9999] = [
            'report_version' => 1,
            'frames' => [['players' => [['player_key' => 1]]]],
            'timeline' => [[
                'outcome' => 'build-up',
                'player_positions' => [['player_key' => 1, 'x' => 20, 'y' => 30]],
                'actor_position' => ['x' => 20, 'y' => 30],
                'frame_start' => 0,
                'frame_end' => 1,
            ]],
            'goals' => [['player_positions' => [['player_key' => 1]]]],
        ];
        $snapshots->commit($career, $state, 'legacy-match-report', 2, 'legacy-match-report');
        $payload = $this->payload();
        $payload['expected_version'] = 3;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)->assertOk();

        $saved = $snapshots->load($career->fresh());
        $legacyReport = $saved['football']['match_reports'][9999];
        self::assertSame(2, $legacyReport['report_version']);
        self::assertArrayNotHasKey('frames', $legacyReport);
        self::assertArrayNotHasKey('goals', $legacyReport);
        self::assertArrayNotHasKey('player_positions', $legacyReport['timeline'][0]);
        self::assertArrayNotHasKey('frame_start', $legacyReport['timeline'][0]);
    }

    public function test_returns_409_for_invalid_lineup_without_writing_snapshot(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['starting'] = range(2, 12);

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertConflict()->assertJsonPath('error.code', 'match_rejected');

        $this->assertDatabaseHas('career_heads', ['career_id' => $career->id, 'optimistic_version' => 2]);
    }

    public function test_returns_409_for_a_stale_saved_lineup_without_writing_snapshot(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['starting'][5] = 999999;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertConflict()
            ->assertJsonPath('error.code', 'match_rejected')
            ->assertJsonPath('error.message', 'The saved team selection is out of date. Re-select your team and try again.');

        $this->assertDatabaseHas('career_heads', ['career_id' => $career->id, 'optimistic_version' => 2]);
    }

    public function test_friendly_is_saved_without_updating_tables_or_other_fixtures(): void
    {
        [$user, $career] = $this->career(false);
        $payload = $this->payload();
        $payload['fixture_index'] = -4;
        $payload['expected_version'] = 1;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertOk()
            ->assertJsonPath('data.match.competition', 'Pre-season friendly')
            ->assertJsonPath('data.match.match_week', 1)
            ->assertJsonPath('data.match.next_week', 2);

        $career->refresh();
        $state = app(SnapshotService::class)->load($career);
        self::assertSame(2, $career->game_week);
        self::assertSame(2, $state['football']['calendar']['week']);
        self::assertSame(1, $state['football']['managed_matches_played']);
        self::assertCount(1, $state['football']['calendar']['friendly_results']);
        self::assertSame(0, $state['football']['calendar']['friendly_results'][0]['home_club_key']);
        self::assertSame(
            $state['football']['calendar']['friendly_opponents'][0],
            $state['football']['calendar']['friendly_results'][0]['away_club_key'],
        );
        self::assertSame('Pre-season friendly', $state['football']['calendar']['friendly_match_reports'][0]['competition']);
        self::assertSame(-4, $state['football']['calendar']['friendly_match_reports'][0]['fixture_index']);
        self::assertNotEmpty($state['football']['calendar']['friendly_match_reports'][0]['timeline']);
        self::assertSame([], array_values(array_filter(
            $state['football']['tables'],
            fn (array $row): bool => $row['played'] !== 0,
        )));
        self::assertSame([], array_values(array_filter(
            $state['football']['fixtures'],
            fn (array $fixture): bool => $fixture['home_goals'] !== null,
        )));
        $this->assertDatabaseHas('career_heads', ['career_id' => $career->id, 'optimistic_version' => 2]);
    }

    public function test_league_match_is_rejected_until_preseason_is_complete(): void
    {
        [$user, $career] = $this->career(false);
        $payload = $this->payload();
        $payload['expected_version'] = 1;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertConflict()
            ->assertJsonPath('error.message', 'Complete the four pre-season friendlies before the league begins.');
    }

    public function test_manager_watches_a_neutral_cup_final_without_affecting_the_league_table(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $fixtureIndex = count($state['football']['fixtures']);
        $state['football']['fixtures'][] = [
            'competition' => 'League Cup', 'round' => 7, 'date' => '2026-11-25',
            'home_club_key' => 1, 'away_club_key' => 2,
            'home_goals' => null, 'away_goals' => null, 'winner_club_key' => null,
            'knockout' => true, 'is_final' => true,
        ];
        $state['football']['cups']['League Cup']['current_round'] = 7;
        $state['football']['cups']['League Cup']['fixture_indexes'] = [$fixtureIndex];
        $state['football']['cups']['League Cup']['byes'] = [];
        $snapshots->commit($career, $state, 'autosave', 2, 'neutral-final');
        $payload = $this->payload();
        $payload['fixture_index'] = $fixtureIndex;
        $payload['expected_version'] = 3;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertOk()
            ->assertJsonPath('data.match.competition', 'League Cup')
            ->assertJsonPath('data.match.neutral_final', true)
            ->assertJsonPath('data.match.cup_final', true);

        $career->refresh();
        $saved = $snapshots->load($career);
        self::assertSame(0, $saved['football']['tables'][0]['played']);
        self::assertSame(0, $saved['football']['managed_matches_played'] ?? 0);
        self::assertIsInt($saved['football']['cups']['League Cup']['winner']);
        self::assertSame(
            1,
            $saved['football']['club_records'][$saved['football']['cups']['League Cup']['winner']]['league_cup_wins'],
        );
    }

    public function test_neutral_semi_final_with_an_incorrect_final_flag_is_rejected(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $fixtureIndex = count($state['football']['fixtures']);
        $state['football']['fixtures'][] = [
            'competition' => 'League Cup', 'round' => 6, 'date' => '2026-11-11',
            'home_club_key' => 1, 'away_club_key' => 2,
            'home_goals' => null, 'away_goals' => null, 'winner_club_key' => null,
            'knockout' => true, 'is_final' => true,
        ];
        $snapshots->commit($career, $state, 'autosave', 2, 'incorrect-semi-final-flag');
        $payload = $this->payload();
        $payload['fixture_index'] = $fixtureIndex;
        $payload['expected_version'] = 3;

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertConflict()
            ->assertJsonPath('error.message', 'Only your club fixtures can be played interactively.');
    }

    public function test_european_cup_final_rolls_into_new_season_before_five_preseason_weeks(): void
    {
        [$user, $career] = $this->career();
        $snapshots = app(SnapshotService::class);
        $state = $snapshots->load($career);
        $fixtureIndex = count($state['football']['fixtures']);
        $state['football']['fixtures'][] = [
            'competition' => 'European Cup', 'round' => 4, 'date' => '2027-03-13',
            'home_club_key' => 1, 'away_club_key' => 2,
            'home_goals' => null, 'away_goals' => null, 'winner_club_key' => null,
            'knockout' => true, 'is_final' => true,
        ];
        $state['football']['european_competitions']['European Cup']['stage'] = 'final';
        $state['football']['european_competitions']['European Cup']['round'] = 4;
        $state['football']['european_competitions']['European Cup']['fixture_indexes'] = [$fixtureIndex];
        $state['football']['economy']['transfer_budget_minor_units'] = 1;
        $state['football']['economy']['cash_minor_units'] = 780000000;
        $expiringPlayerIndex = array_find_key(
            $state['football']['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $state['football']['human_club_key']
                && (int) $player['age'] < 30,
        );
        self::assertIsInt($expiringPlayerIndex);
        $expiringPlayerName = $state['football']['players'][$expiringPlayerIndex]['name'];
        $state['football']['players'][$expiringPlayerIndex]['contract']['expires_tick'] = 1;
        $snapshots->commit($career, $state, 'autosave', 2, 'european-cup-final');
        $payload = $this->payload();
        $payload['fixture_index'] = $fixtureIndex;
        $payload['expected_version'] = 3;

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertOk()
            ->assertJsonPath('data.match.competition', 'European Cup')
            ->assertJsonPath('data.match.cup_final', true)
            ->assertJsonPath('data.match.season_advanced', true)
            ->assertJsonPath('data.match.season_completed', true)
            ->assertJsonPath('data.match.season_finance.market_tick', 1)
            ->assertJsonPath('data.match.season_review.season', 1)
            ->assertJsonPath('data.match.season_review.next_season', 2)
            ->assertJsonMissingPath('data.match.season_review.board_grace_matches')
            ->assertJsonStructure(['data' => ['match' => ['season_review' => [
                'board_objectives',
                'squad_snapshot' => ['*' => ['name', 'position', 'age', 'skill']],
            ]]]])
            ->assertJsonCount(7, 'data.match.season_review.movements')
            ->assertJsonStructure(['data' => ['match' => ['season_review' => ['movements' => ['*' => [
                'division',
                'promoted' => ['*' => ['club_name', 'destination']],
                'relegated' => ['*' => ['club_name', 'destination']],
            ]]]]]])
            ->assertJsonStructure(['data' => ['match' => ['season_finance' => [
                'transfer_budget_minor_units', 'available_transfer_funds_minor_units',
                'wage_budget_minor_units', 'weekly_payroll_minor_units',
                'wage_variance_minor_units', 'chairman_warning',
            ]]]])
            ->assertJsonCount(5, 'data.match.season_finance.entries')
            ->assertJsonFragment(['category' => 'chairman-cash-injection']);

        self::assertNotEmpty($response->json('data.match.cup_winner'));
        $career->refresh();
        $saved = $snapshots->load($career);
        self::assertSame(2, $career->season);
        self::assertSame(1, $career->game_week);
        self::assertSame(2, $saved['football']['calendar']['season']);
        self::assertSame('preseason-weeks', $saved['football']['calendar']['stage']);
        self::assertSame(1, $saved['football']['economy']['market_tick']);
        self::assertSame(0, $saved['football']['calendar']['close_season_week']);
        self::assertGreaterThan(1, $saved['football']['economy']['transfer_budget_minor_units']);
        self::assertSame(
            $saved['football']['economy']['transfer_budget_minor_units'],
            $response->json('data.match.season_review.transfer_budget_minor_units'),
        );
        self::assertSame(
            $saved['football']['economy']['transfer_budget_minor_units'],
            $saved['football']['economy']['cash_minor_units'],
        );
        self::assertSame(
            $response->json('data.match.season_review.transfer_budget_minor_units'),
            $response->json('data.match.season_finance.available_transfer_funds_minor_units'),
        );
        self::assertSame(
            $saved['football']['economy']['cash_minor_units'],
            $response->json('data.match.season_finance.closing_balance'),
        );

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", [
            ...$payload, 'fixture_index' => -4, 'expected_version' => 4,
        ])->assertConflict()->assertJsonPath('error.message', 'Complete summer preseason training before playing a friendly.');

        for ($week = 1; $week <= 5; $week++) {
            $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/living-career/commands", [
                'operation' => 'advance-preseason-week',
                'operation_id' => (string) Str::uuid(),
                'expected_version' => 3 + $week,
            ])->assertOk()
                ->assertJsonPath('data.stage', $week === 5 ? 'pre-season' : 'preseason-weeks')
                ->assertJsonPath('data.close_season_week', $week === 5 ? 0 : $week);
        }

        $career->refresh();
        $saved = $snapshots->load($career);
        self::assertSame(2, $career->season);
        self::assertSame(1, $career->game_week);
        self::assertSame(2, $saved['football']['calendar']['season']);
        self::assertSame('pre-season', $saved['football']['calendar']['stage']);
        self::assertSame(6, $saved['football']['economy']['market_tick']);
        self::assertCount(4, $saved['football']['calendar']['friendly_opponents']);
        self::assertSame([], $saved['football']['calendar']['friendly_results']);
        $expiringPlayer = array_find(
            $saved['football']['players'],
            fn (array $player): bool => $player['name'] === $expiringPlayerName,
        );
        self::assertIsArray($expiringPlayer);
        self::assertSame('pending', $expiringPlayer['contract']['renewal_status']);
        self::assertSame([], array_values(array_filter(
            $saved['football']['tables'],
            fn (array $row): bool => $row['played'] !== 0,
        )));
        self::assertCount(80, array_filter(
            $saved['football']['club_records'],
            fn (array $record): bool => count($record['season_history']) === 1,
        ));
        $managerSeason = $saved['football']['living']['manager']['history'][0];
        self::assertSame(1, $managerSeason['season']);
        self::assertSame('My Club', $managerSeason['club_name']);
        self::assertArrayHasKey('points', $managerSeason);
        self::assertArrayHasKey('fa_cup', $managerSeason);
        self::assertArrayHasKey('league_cup', $managerSeason);
        self::assertSame($managerSeason['position'] === 1, $managerSeason['champion']);
        $englishPromotedToSuperLeague = (int) $saved['football']['super_league_exchange']['english_promoted'];
        $englishRelegatedFromSuperLeague = (int) $saved['football']['super_league_exchange']['english_relegated'];
        $championshipPromotionCount = 3 - max(0, $englishRelegatedFromSuperLeague - $englishPromotedToSuperLeague);
        $premierLeagueRelegationCount = 3 - max(0, $englishPromotedToSuperLeague - $englishRelegatedFromSuperLeague);
        self::assertCount($championshipPromotionCount, array_filter(
            $saved['football']['clubs'],
            fn (array $club): bool => $club['division'] === 'Premier League'
                && ($saved['football']['club_records'][$club['club_key']]['season_history'][0]['division'] ?? null) === 'Championship',
        ));
        self::assertCount($premierLeagueRelegationCount, array_filter(
            $saved['football']['clubs'],
            fn (array $club): bool => $club['division'] === 'Championship'
                && ($saved['football']['club_records'][$club['club_key']]['season_history'][0]['division'] ?? null) === 'Premier League',
        ));

        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/club")->assertOk();
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/squad")->assertOk();
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/divisions")->assertOk();
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/fixtures")->assertOk();
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/football/calendar")->assertOk();
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/economy")->assertOk();
        $this->actingAs($user)->getJson("/api/v1/careers/{$career->id}/living-career")
            ->assertOk()
            ->assertJsonCount(1, 'data.manager.history')
            ->assertJsonPath('data.manager.history.0.season', 1);
    }

    public function test_cross_user_match_request_returns_404(): void
    {
        [, $career] = $this->career();

        $this->actingAs(User::factory()->create())->postJson("/api/v1/careers/{$career->id}/matches", $this->payload())->assertNotFound();
    }

    public function test_returns_422_for_unknown_playback_mode(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['playback_mode'] = 'random-result';

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertUnprocessable()->assertJsonPath('error.code', 'validation_failed');
    }

    public function test_accepts_team_and_individual_tactics_for_the_selected_players(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['tactics'] = [
            'positioning' => 'push-forward', 'possession' => 'pass-quickly',
            'passing' => 'long-passes', 'aggression' => 'go-in-hard',
            'defence' => 'full-pitch', 'offside' => 'offside-trap', 'marking' => 'man-to-man',
        ];
        $payload['individual_tactics'] = [0 => ['positioning' => 'stay-back', 'passing' => 'short-passes']];

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertOk()
            ->assertJsonPath('data.match.tactics.home.positioning', 'push-forward')
            ->assertJsonPath('data.match.tactics.home.marking', 'man-to-man');
    }

    public function test_applies_valid_planned_substitutions_at_requested_stoppages(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['planned_substitutions'] = [[
            'outgoing_player_key' => 18,
            'incoming_player_key' => 8,
            'earliest_minute' => 55,
        ], [
            'outgoing_player_key' => 17,
            'incoming_player_key' => 10,
            'earliest_minute' => 72,
        ]];

        $response = $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)->assertOk();
        $substitutions = array_values(array_filter(
            $response->json('data.match.timeline'),
            fn (array $action): bool => $action['outcome'] === 'substitution' && $action['side'] === 'home',
        ));

        self::assertCount(2, $substitutions);
        self::assertSame([55, 72], array_column($substitutions, 'minute'));
        self::assertSame([true, true], array_column($substitutions, 'planned'));
        self::assertNotSame($substitutions[0]['player_name'], $substitutions[0]['replaced_player_name']);
    }

    public function test_only_the_ai_team_makes_an_automatic_substitution(): void
    {
        [$user, $career] = $this->career();

        $response = $this->actingAs($user)->postJson(
            "/api/v1/careers/{$career->id}/matches",
            $this->payload(),
        )->assertOk();
        $substitutions = array_values(array_filter(
            $response->json('data.match.timeline'),
            fn (array $action): bool => $action['outcome'] === 'substitution',
        ));

        self::assertCount(0, array_filter($substitutions, fn (array $action): bool => $action['side'] === 'home'));
        self::assertCount(1, array_filter($substitutions, fn (array $action): bool => $action['side'] === 'away'));
    }

    public function test_manager_can_refit_the_live_team_and_make_a_substitution(): void
    {
        [$user, $career] = $this->career();
        $this->actingAs($user)->postJson(
            "/api/v1/careers/{$career->id}/matches",
            $this->payload(),
        )->assertOk();

        $reorderedLineup = [0, 4, 3, 2, 5, 6, 9, 7, 12, 17, 18];
        $formationResponse = $this->actingAs($user)->postJson(
            "/api/v1/careers/{$career->id}/matches/live-management",
            [
                'operation' => 'set-formation',
                'operation_id' => (string) Str::uuid(),
                'expected_version' => 3,
                'fixture_index' => 0,
                'minute' => 54,
                'formation' => '4-3-3',
                'lineup' => $reorderedLineup,
                'tactics' => TeamTactics::defaults(),
            ],
        );

        $formationResponse->assertOk()
            ->assertJsonPath('data.version', 4)
            ->assertJsonPath('data.formation', '4-3-3')
            ->assertJsonCount(11, 'data.lineup')
            ->assertJsonPath('data.lineup.0.assigned_role', 'Goalkeeper')
            ->assertJsonPath('data.lineup.8.assigned_role', 'Left wing')
            ->assertJsonStructure(['data' => ['lineup' => [['selection_key', 'position', 'assigned_role', 'suitability', 'frame_anchor']]]]);

        $outgoingName = $formationResponse->json('data.lineup.10.engine_name');
        $substitutedLineup = $reorderedLineup;
        $substitutedLineup[10] = 8;
        $substitutionResponse = $this->actingAs($user)->postJson(
            "/api/v1/careers/{$career->id}/matches/live-management",
            [
                'operation' => 'substitution',
                'operation_id' => (string) Str::uuid(),
                'expected_version' => 4,
                'fixture_index' => 0,
                'minute' => 67,
                'formation' => '4-3-3',
                'lineup' => $substitutedLineup,
                'tactics' => TeamTactics::defaults(),
                'outgoing_player_key' => 18,
                'incoming_player_key' => 8,
            ],
        );

        $substitutionResponse->assertOk()
            ->assertJsonPath('data.version', 5)
            ->assertJsonPath('data.substitutions_used', 1)
            ->assertJsonPath('data.lineup.10.selection_key', 8)
            ->assertJsonPath('data.lineup.10.engine_name', $outgoingName);

        $saved = app(SnapshotService::class)->load($career->fresh());
        $management = $saved['football']['match_reports'][0]['live_management'];
        self::assertSame('4-3-3', $management['formation']);
        self::assertSame($substitutedLineup, $management['lineup']);
        self::assertSame(1, $management['substitutions_used']);
        self::assertCount(2, $management['adjustments']);
    }

    public function test_rejects_more_than_three_planned_substitutions(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['planned_substitutions'] = [
            ['outgoing_player_key' => 18, 'incoming_player_key' => 8, 'earliest_minute' => 50],
            ['outgoing_player_key' => 17, 'incoming_player_key' => 10, 'earliest_minute' => 60],
            ['outgoing_player_key' => 15, 'incoming_player_key' => 11, 'earliest_minute' => 70],
            ['outgoing_player_key' => 13, 'incoming_player_key' => 14, 'earliest_minute' => 80],
        ];

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertUnprocessable()
            ->assertJsonPath('error.code', 'validation_failed');
    }

    public function test_returns_422_for_an_unknown_tactical_instruction(): void
    {
        [$user, $career] = $this->career();
        $payload = $this->payload();
        $payload['tactics'] = ['positioning' => 'run-everywhere'];

        $this->actingAs($user)->postJson("/api/v1/careers/{$career->id}/matches", $payload)
            ->assertUnprocessable()
            ->assertJsonPath('error.code', 'validation_failed');
    }

    public function test_returns_401_when_unauthenticated(): void
    {
        [, $career] = $this->career();
        auth()->logout();

        $this->postJson("/api/v1/careers/{$career->id}/matches", $this->payload())->assertUnauthorized();
    }

    public function test_live_match_management_returns_401_when_unauthenticated(): void
    {
        [, $career] = $this->career();
        auth()->logout();

        $this->postJson("/api/v1/careers/{$career->id}/matches/live-management", [
            'operation' => 'set-formation',
            'operation_id' => (string) Str::uuid(),
            'expected_version' => 2,
            'fixture_index' => 0,
            'minute' => 1,
            'formation' => '4-4-2',
            'lineup' => $this->payload()['starting'],
            'tactics' => TeamTactics::defaults(),
        ])->assertUnauthorized();
    }

    /** @return array{User, Career} */
    private function career(bool $completePreseason = true): array
    {
        $user = User::factory()->create();
        DB::table('credit_wallets')->insert(['user_id' => $user->id, 'balance' => 50, 'unlimited' => false, 'created_at' => now(), 'updated_at' => now()]);
        DB::table('credit_ledger')->insert(['user_id' => $user->id, 'entry_type' => 'test_grant', 'amount' => 50, 'balance_after' => 50, 'reference' => 'match-grant:'.$user->id, 'actor_user_id' => null, 'reason' => 'Test allocation', 'created_at' => now()]);
        $this->actingAs($user)->postJson('/api/v1/careers', ['name' => 'Match career', 'club_name' => 'My Club'])->assertCreated();

        $career = Career::query()->sole();
        if ($completePreseason) {
            $snapshots = app(SnapshotService::class);
            $state = $snapshots->load($career);
            $state['football']['calendar']['friendly_results'] = array_fill(0, 4, ['home_goals' => 1, 'away_goals' => 1]);
            $snapshots->commit($career, $state, 'autosave', 1, 'complete-preseason');
            $career->refresh();
        }

        return [$user, $career];
    }

    /** @return array<string, mixed> */
    private function payload(): array
    {
        return [
            'fixture_index' => 0, 'starting' => [0, 2, 3, 4, 5, 6, 7, 9, 12, 17, 18],
            'bench' => [1, 8, 10, 11, 13], 'formation' => '4-4-2',
            'mentality' => 'balanced', 'playback_mode' => 'full', 'expected_version' => 2,
        ];
    }
}
