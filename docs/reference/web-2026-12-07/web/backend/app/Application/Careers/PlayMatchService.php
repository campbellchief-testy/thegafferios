<?php

namespace App\Application\Careers;

use App\Domain\Football\ContractClock;
use App\Domain\Football\CupScheduler;
use App\Domain\Football\EuropeanCompetitionScheduler;
use App\Domain\Football\FormationRoles;
use App\Domain\Football\LivingCareerEngine;
use App\Domain\Football\Match\PostMatchDevelopment;
use App\Domain\Football\Match\SpatialMatchEngine;
use App\Domain\Football\Match\StadiumPresentation;
use App\Domain\Football\PlayerDevelopmentPlans;
use App\Domain\Football\Position;
use App\Domain\Football\PositionSuitability;
use App\Domain\Football\SeasonEngine;
use App\Domain\Football\SquadConfidence;
use App\Domain\Football\TeamTactics;
use App\Domain\Football\TimelineProjector;
use App\Models\Career;
use Illuminate\Support\Facades\DB;

final class PlayMatchService
{
    public function __construct(
        private readonly SnapshotService $snapshots,
        private readonly SpatialMatchEngine $matches,
        private readonly SeasonEngine $seasons,
        private readonly TimelineProjector $projector,
        private readonly LivingCareerEngine $living,
        private readonly CupScheduler $cups,
        private readonly EuropeanCompetitionScheduler $europe,
        private readonly SquadConfidence $confidence,
        private readonly EconomyService $economy,
        private readonly PostMatchDevelopment $development,
        private readonly StadiumPresentation $stadiums,
    ) {}

    /**
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality: string, tactics: array<string, string>, individual_tactics: array<int|string, array<string, string>>}  $selection
     * @return array<string, mixed>
     */
    public function play(Career $career, int $fixtureIndex, array $selection, string $mode, int $expectedVersion): array
    {
        $playedMatch = DB::transaction(function () use ($career, $fixtureIndex, $selection, $mode, $expectedVersion): array {
            $state = $this->snapshots->load($career);
            $world = $state['football'];
            unset($state['football']);
            $this->compactHistoricalMatchReports($world);
            $this->cups->ensureInitialDraws($world);
            $this->europe->initialize($world);
            $isFriendly = $fixtureIndex < 0;
            $fixture = $isFriendly
                ? $this->friendlyFixture($world, $fixtureIndex)
                : ($world['fixtures'][$fixtureIndex] ?? null);
            if (! is_array($fixture)) {
                throw new \DomainException('The selected fixture does not exist.');
            }
            if ($fixture['home_goals'] !== null) {
                throw new \DomainException('This fixture has already been completed.');
            }
            $humanClubKey = (int) $world['human_club_key'];
            $this->living->ensure($world);
            $previousManagerNews = $world['living']['manager_news'];
            $matchWeek = $this->seasonWeekForDate($world, (string) $fixture['date']);
            $boardReview = null;
            $isManagedFixture = in_array($humanClubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true);
            $isCupFinal = $this->cups->isFinal($fixture);
            $isNeutralFinal = ! $isManagedFixture && $this->cups->isWatchableFinal($fixture);
            $completesSeason = ($fixture['competition'] ?? null) === EuropeanCompetitionScheduler::EuropeanCup
                && $isCupFinal;
            $division = current(array_filter(
                $world['divisions'],
                fn (array $division): bool => $division['name'] === ($fixture['competition'] ?? null),
            ));
            $isFinalLeagueFixture = $isManagedFixture && is_array($division)
                && ! array_any($world['fixtures'], fn (array $candidate): bool => $candidate !== $fixture
                    && $candidate['competition'] === $fixture['competition']
                    && $candidate['home_goals'] === null
                    && in_array($humanClubKey, [(int) $candidate['home_club_key'], (int) $candidate['away_club_key']], true));
            if (! $isManagedFixture && ! $isNeutralFinal) {
                throw new \DomainException('Only your club fixtures can be played interactively.');
            }
            $this->assertFixtureSequence($world, $fixtureIndex, $isFriendly);
            $home = (int) $fixture['home_club_key'];
            $away = (int) $fixture['away_club_key'];
            if (! $isFriendly) {
                $world['active_fixture_index'] = $fixtureIndex;
            }
            $homeSelection = $home === $humanClubKey && ! $isNeutralFinal ? $selection : $this->seasons->selection($world, $home);
            $awaySelection = $away === $humanClubKey && ! $isNeutralFinal ? $selection : $this->seasons->selection($world, $away);
            $homeSelection['user_controlled'] = $home === $humanClubKey && ! $isNeutralFinal;
            $awaySelection['user_controlled'] = $away === $humanClubKey && ! $isNeutralFinal;
            if ($isManagedFixture) {
                $this->confidence->applySelectionResponse($world, $humanClubKey, $selection);
            }
            $seed = $isFriendly
                ? SeededMatchKey::forFriendly((int) $world['base_seed'], $fixtureIndex + 4)
                : SeededMatchKey::forFixture((int) $world['base_seed'], $fixtureIndex);
            $twoLegContext = $this->europe->decidingLegContext($world, $fixture);
            $homeSelection['compact_frames'] = true;
            $awaySelection['compact_frames'] = true;
            $result = $this->matches->play($world, $home, $away, $homeSelection, $awaySelection, $seed, (bool) ($fixture['knockout'] ?? false), $twoLegContext);
            $deferredReplay = $this->deferReplayFrames($result);
            $result['stadium'] = $this->stadiums->forMatch($world['clubs'][$home], $fixture);
            $publicLineups = [
                'home' => $this->publicLineup($world, $homeSelection['starting'], $homeSelection['formation']),
                'away' => $this->publicLineup($world, $awaySelection['starting'], $awaySelection['formation']),
            ];
            if ($isManagedFixture) {
                $world['last_managed_selection'] = [
                    'starting' => $selection['starting'],
                    'bench' => $selection['bench'],
                    'ratings' => array_column($result['ratings'], 'rating_tenths', 'player_key'),
                ];
            }
            $storedReport = $this->storedReport($result, $fixtureIndex, $fixture);
            if ($isManagedFixture) {
                $managedSide = $home === $humanClubKey ? 'home' : 'away';
                $managedSelection = $managedSide === 'home' ? $homeSelection : $awaySelection;
                $playersByKey = array_column($world['players'], null, 'player_key');
                $storedReport['live_management'] = [
                    'side' => $managedSide,
                    'season' => (int) $world['calendar']['season'],
                    'formation' => (string) $managedSelection['formation'],
                    'lineup' => $managedSelection['starting'],
                    'bench' => $managedSelection['bench'],
                    'tactics' => $managedSelection['tactics'] ?? TeamTactics::defaults(),
                    'engine_names' => array_combine(
                        $managedSelection['starting'],
                        array_map(
                            fn (int $playerKey): string => (string) $playersByKey[$playerKey]['name'],
                            $managedSelection['starting'],
                        ),
                    ),
                    'substitutions_used' => 0,
                    'adjustments' => [],
                ];
            }
            $this->development->apply($world, $result, $isFriendly);
            if ($isManagedFixture && ! $isFriendly) {
                PlayerDevelopmentPlans::recordMatch($world, $result, $fixtureIndex);
            }
            if ($isManagedFixture) {
                $world['managed_matches_played'] = (int) ($world['managed_matches_played'] ?? 0) + 1;
                $this->living->advanceTrialistsAfterMatch($world);
            }
            $this->seasons->settleFitness($world, $home, $homeSelection['starting'], $result, 'home');
            $this->seasons->settleFitness($world, $away, $awaySelection['starting'], $result, 'away');
            if ($isFriendly) {
                $world['calendar']['friendly_results'][$fixtureIndex + 4] = [
                    'home_club_key' => $home,
                    'away_club_key' => $away,
                    'home_goals' => $result['home_goals'],
                    'away_goals' => $result['away_goals'],
                ];
                $world['calendar']['friendly_match_reports'][$fixtureIndex + 4] = $storedReport;
            } else {
                $world['fixtures'][$fixtureIndex]['home_goals'] = $result['home_goals'];
                $world['fixtures'][$fixtureIndex]['away_goals'] = $result['away_goals'];
                if ($fixture['knockout'] ?? false) {
                    $world['fixtures'][$fixtureIndex]['winner_club_key'] = $this->knockoutWinner($fixture, $result);
                } elseif ($twoLegContext !== null && $result['penalties'] !== null) {
                    $world['fixtures'][$fixtureIndex]['winner_club_key'] = $this->knockoutWinner($fixture, $result);
                }
                $this->seasons->recordMatch($world, $fixtureIndex, $result, false);
                $this->seasons->completePlayedMatchdays($world, $humanClubKey);
                $this->cups->advanceCompletedRounds($world);
                $this->europe->advanceCompletedStages($world);
                $managedClubWon = ($home === $humanClubKey && $result['home_goals'] > $result['away_goals'])
                    || ($away === $humanClubKey && $result['away_goals'] > $result['home_goals']);
                $preferredClubKey = $managedClubWon ? ($home === $humanClubKey ? $away : $home) : null;
                $this->living->assessAiManagerAfterMatchday($world, (string) $fixture['date'], $preferredClubKey);
                if ($isManagedFixture) {
                    // Completing the matchday simulates the other fixtures and clears their
                    // active fixture marker. Restore the player's fixture for board and
                    // narrative assessment.
                    $world['active_fixture_index'] = $fixtureIndex;
                    $boardReview = $this->living->assessAfterMatch($world, $matchWeek);
                }
                $world['match_reports'][$fixtureIndex] = $storedReport;
            }
            $world['calendar']['tick']++;
            ContractClock::advance($world);
            $this->living->processExpiredContracts($world);
            $winnerClubKey = $world['cups'][$fixture['competition']]['winner']
                ?? $world['european_competitions'][$fixture['competition']]['winner']
                ?? null;
            $cupWinner = $isCupFinal && is_int($winnerClubKey)
                ? $world['clubs'][$winnerClubKey]['name']
                : null;
            $fixtureAggregate = $isFriendly ? null : ($world['fixtures'][$fixtureIndex]['aggregate'] ?? null);
            $tieResolvedBy = $isFriendly ? null : ($world['fixtures'][$fixtureIndex]['resolved_by'] ?? null);
            $seasonFinance = null;
            $seasonReview = null;
            if ($completesSeason) {
                $seasonFinance = $this->economy->processWeeklyTick($world);
                $world = $this->seasons->complete($world);
                $this->living->advanceSeason($world);
                $seasonReview = $world['living']['manager']['history'][array_key_last($world['living']['manager']['history'])] ?? null;
                if (is_array($seasonReview)) {
                    unset($seasonReview['board_grace_matches']);
                    $seasonReview['next_season'] = (int) $world['calendar']['season'] + 1;
                    $seasonReview['transfer_budget_minor_units'] = (int) $world['economy']['transfer_budget_minor_units'];
                    $seasonReview['wage_budget_minor_units'] = (int) $world['economy']['wage_budget_minor_units'];
                }
                $reservedTransferFunds = (int) array_sum(array_column(array_filter(
                    $world['economy']['pending_bids'],
                    fn (array $bid): bool => in_array($bid['status'], ['pending', 'contract_pending'], true),
                ), 'amount_minor_units'));
                $seasonFinance['closing_balance'] = (int) $world['economy']['cash_minor_units'];
                $seasonFinance['transfer_budget_minor_units'] = (int) $world['economy']['transfer_budget_minor_units'];
                $seasonFinance['available_transfer_funds_minor_units'] = max(0, min(
                    (int) $world['economy']['cash_minor_units'],
                    (int) $world['economy']['transfer_budget_minor_units'],
                ) - $reservedTransferFunds);
                $seasonFinance['entries'] = array_values(array_filter(
                    $world['economy']['ledger'],
                    fn (array $entry): bool => (int) $entry['tick'] === (int) $world['economy']['market_tick'],
                ));
                $seasonFinance['wage_budget_minor_units'] = (int) $world['economy']['wage_budget_minor_units'];
                $seasonFinance['wage_variance_minor_units'] = (int) $world['economy']['wage_budget_minor_units']
                    - (int) $seasonFinance['weekly_payroll_minor_units'];
                $this->living->processExpiredContracts($world);
                $world = $this->seasons->rollover($world);
                if (is_array($seasonReview)) {
                    $seasonReview['movements'] = $world['last_season_movement']['divisions'] ?? [];
                }
                $career->forceFill([
                    'season' => (int) $world['calendar']['season'],
                    'game_week' => 1,
                ])->save();
            }
            if (! $completesSeason) {
                $nextWeek = $this->nextScheduledWeek($world, $matchWeek);
                $world['calendar']['week'] = $nextWeek;
                $career->forceFill(['game_week' => $nextWeek])->save();
            }
            unset($world['active_fixture_index']);
            $homeTeamStrength = (int) $result['diagnostics']['home']['raw_total'];
            $awayTeamStrength = (int) $result['diagnostics']['away']['raw_total'];
            $cupProgression = $isFriendly || ! $isManagedFixture || $isCupFinal
                ? null
                : $this->cupProgression($world, $fixtureIndex, $humanClubKey);
            $finalLeaguePosition = $isFinalLeagueFixture ? (int) $world['tables'][$humanClubKey]['rank'] : null;
            $expectedLeaguePosition = $isFinalLeagueFixture
                ? (int) ($world['living']['board']['expected_league_position'] ?? $world['tables'][$humanClubKey]['rank'])
                : null;
            $divisionSize = $isFinalLeagueFixture ? count($division['clubs']) : null;
            $nextWeek = (int) $world['calendar']['week'];
            $managerNews = array_values(array_filter(
                $world['living']['manager_news'],
                fn (array $news): bool => ! in_array($news, $previousManagerNews, true),
            ));
            $seasonNarrative = $isManagedFixture
                ? ($world['living']['narrative']['current'] ?? null)
                : null;
            // Compact private engine data before retaining the result as JSON while the
            // complete career snapshot is serialised. This keeps mature saves below the
            // production memory ceiling without reducing the public replay contract.
            $public = $this->publicResult($result, $mode);
            unset($result);
            $publicPayload = json_encode($public, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
            unset($public);
            $state['football'] = $world;
            unset($world);
            $this->snapshots->commit($career, $state, 'autosave', $expectedVersion, 'match-'.$fixtureIndex.'-'.$expectedVersion);
            unset($state);
            $public = json_decode($publicPayload, true, flags: JSON_THROW_ON_ERROR);
            unset($publicPayload);
            if (! is_array($public)) {
                throw new \UnexpectedValueException('The match engine result could not be restored.');
            }
            $public['frames'] = $this->restorePublicFrames($deferredReplay);
            unset($deferredReplay);
            $public['lineups'] = $publicLineups;
            $public['formations'] = [
                'home' => (string) $homeSelection['formation'],
                'away' => (string) $awaySelection['formation'],
            ];
            $public['tactics'] = [
                'home' => $homeSelection['tactics'] ?? TeamTactics::defaults(),
                'away' => $awaySelection['tactics'] ?? TeamTactics::defaults(),
            ];
            $public['playback_mode'] = $mode;
            $public['fixture_index'] = $fixtureIndex;
            $public['fixture_date'] = (string) $fixture['date'];
            $public['competition'] = $fixture['competition'];
            $public['competition_round'] = (int) $fixture['round'];
            $public['competition_leg'] = isset($fixture['leg']) ? (int) $fixture['leg'] : null;
            $public['aggregate_context'] = $twoLegContext
                ?? ($this->europe->isEuropeanFixture($fixture) && ($fixture['leg'] ?? null) === 1
                    ? ['first_leg_home' => 0, 'first_leg_away' => 0]
                    : null);
            $public['home_team_strength'] = $homeTeamStrength;
            $public['away_team_strength'] = $awayTeamStrength;
            $public['aggregate'] = $fixtureAggregate;
            $public['tie_resolved_by'] = $tieResolvedBy;
            $public['neutral_final'] = $isNeutralFinal;
            $public['cup_final'] = $isCupFinal;
            $public['cup_winner'] = $cupWinner;
            $public['cup_progression'] = $cupProgression;
            $public['season_advanced'] = $completesSeason;
            $public['season_completed'] = $completesSeason;
            $public['season_finance'] = $seasonFinance;
            $public['season_review'] = $seasonReview;
            $public['final_league_game'] = $isFinalLeagueFixture;
            $public['final_league_position'] = $finalLeaguePosition;
            $public['expected_league_position'] = $expectedLeaguePosition;
            $public['division_size'] = $divisionSize;
            $public['relegation_places'] = $isFinalLeagueFixture
                ? ($fixture['competition'] === 'League Two' ? 1 : 3)
                : null;
            $public['match_week'] = $matchWeek;
            $public['next_week'] = $nextWeek;
            $public['manager_news'] = $managerNews;
            $public['board_review'] = $boardReview;
            $public['season_narrative'] = $seasonNarrative;

            return $this->stringKeyedPayload($public);
        }, 3);

        return $playedMatch;
    }

    /** @param array<string, mixed> $fixture
     * @param  array<string, mixed>  $result
     */
    private function knockoutWinner(array $fixture, array $result): int
    {
        if ((int) $result['home_goals'] !== (int) $result['away_goals']) {
            return (int) ($result['home_goals'] > $result['away_goals'] ? $fixture['home_club_key'] : $fixture['away_club_key']);
        }

        return ($result['penalties']['winner'] ?? null) === 'home'
            ? (int) $fixture['home_club_key']
            : (int) $fixture['away_club_key'];
    }

    /** @param array<string, mixed> $world */
    private function cupProgression(array $world, int $fixtureIndex, int $humanClubKey): ?string
    {
        $fixture = $world['fixtures'][$fixtureIndex];
        $competition = (string) ($fixture['competition'] ?? '');
        if (isset($world['cups'][$competition])) {
            return (int) ($fixture['winner_club_key'] ?? -1) === $humanClubKey ? 'advanced' : 'eliminated';
        }
        if (! isset($world['european_competitions'][$competition])) {
            return null;
        }
        if (($fixture['leg'] ?? null) === 2) {
            return (int) ($fixture['winner_club_key'] ?? -1) === $humanClubKey ? 'advanced' : 'eliminated';
        }
        if (($fixture['group_matchday'] ?? null) === 6) {
            $finalFixtureIndex = $world['european_competitions'][$competition]['fixture_indexes'][0] ?? null;
            if (! is_int($finalFixtureIndex)) {
                return 'eliminated';
            }
            $final = $world['fixtures'][$finalFixtureIndex];

            return in_array($humanClubKey, [(int) $final['home_club_key'], (int) $final['away_club_key']], true)
                ? 'advanced'
                : 'eliminated';
        }

        return null;
    }

    /** @param array<string, mixed> $world */
    private function seasonWeekForDate(array $world, string $date): int
    {
        $leagueStart = new \DateTimeImmutable((string) $world['fixtures'][0]['date']);
        $seasonStart = $leagueStart->modify('-4 weeks');
        $matchDate = new \DateTimeImmutable($date);
        $days = (int) $seasonStart->diff($matchDate)->format('%r%a');

        return max(1, min(52, intdiv(max(0, $days), 7) + 1));
    }

    /** @param array<string, mixed> $world */
    private function nextScheduledWeek(array $world, int $completedWeek): int
    {
        $human = (int) $world['human_club_key'];
        $dates = [];
        $leagueStart = new \DateTimeImmutable((string) $world['fixtures'][0]['date']);
        foreach (array_keys($world['calendar']['friendly_opponents']) as $slot) {
            if (! isset($world['calendar']['friendly_results'][$slot])) {
                $dates[] = $leagueStart->modify(sprintf('-%d weeks', 4 - (int) $slot))->format('Y-m-d');
            }
        }
        foreach ($world['fixtures'] as $fixture) {
            if ($fixture['home_goals'] !== null) {
                continue;
            }
            if (in_array($human, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)
                || $this->cups->isWatchableFinal($fixture)) {
                $dates[] = (string) $fixture['date'];
            }
        }
        sort($dates);

        return $dates === []
            ? min(52, $completedWeek + 1)
            : $this->seasonWeekForDate($world, $dates[0]);
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>|null
     */
    private function friendlyFixture(array $world, int $fixtureIndex): ?array
    {
        $slot = $fixtureIndex + 4;
        $opponent = $world['calendar']['friendly_opponents'][$slot] ?? null;
        if (! is_int($opponent)) {
            return null;
        }
        $human = (int) $world['human_club_key'];
        $isHome = $slot % 2 === 0;
        $result = $world['calendar']['friendly_results'][$slot] ?? null;
        $leagueStart = new \DateTimeImmutable((string) $world['fixtures'][0]['date']);

        return [
            'competition' => 'Pre-season friendly',
            'round' => $slot + 1,
            'date' => $leagueStart->modify(sprintf('-%d weeks', 4 - $slot))->format('Y-m-d'),
            'home_club_key' => $isHome ? $human : $opponent,
            'away_club_key' => $isHome ? $opponent : $human,
            'home_goals' => $result['home_goals'] ?? null,
            'away_goals' => $result['away_goals'] ?? null,
        ];
    }

    /** @param array<string, mixed> $world */
    private function assertFixtureSequence(array $world, int $fixtureIndex, bool $isFriendly): void
    {
        $friendlyResults = $world['calendar']['friendly_results'] ?? [];
        $leagueStarted = array_any($world['fixtures'], fn (array $fixture): bool => $fixture['home_goals'] !== null);
        if ($isFriendly) {
            if (in_array($world['calendar']['stage'] ?? null, ['close-season', 'preseason-weeks'], true)) {
                throw new \DomainException('Complete summer preseason training before playing a friendly.');
            }
            if ($leagueStarted) {
                throw new \DomainException('Pre-season has already finished.');
            }
            $slot = $fixtureIndex + 4;
            if ($slot !== count($friendlyResults)) {
                throw new \DomainException('Play the next pre-season friendly first.');
            }

            return;
        }
        if (! $leagueStarted && count($friendlyResults) < 4) {
            throw new \DomainException('Complete the four pre-season friendlies before the league begins.');
        }
    }

    /**
     * @param  array<string, mixed>  $result
     * @return array<string, mixed>
     */
    private function publicResult(array &$result, string $mode): array
    {
        $playerIdentities = $result['_frame_player_identities'] ?? [];
        unset(
            $result['_frame_player_identities'],
            $result['diagnostics'],
            $result['goals'],
            $result['assists'],
            $result['cards'],
            $result['injuries'],
            $result['substitutions'],
            $result['assistant_decisions'],
        );
        foreach ($result['ratings'] as &$rating) {
            unset($rating['player_key']);
        }
        unset($rating, $result['man_of_the_match']['player_key']);
        if ($mode !== 'full') {
            $result['timeline'] = $this->projector->forMode(
                $result['timeline'],
                $mode === 'instant' ? 'key-actions' : $mode,
            );
        }
        foreach ($result['timeline'] as &$action) {
            $action['commentary'] = $this->projector->commentary($action);
            if (isset($action['player_positions'])) {
                foreach ($action['player_positions'] as &$position) {
                    unset($position['player_key']);
                }
            }
            if (! str_starts_with((string) ($action['outcome'] ?? ''), 'penalty-kick-')) {
                unset($action['player_positions']);
            }
            unset(
                $position,
                $action['player_key'],
                $action['primary_player_id'],
                $action['replaced_player_key'],
                $action['assist_player_key'],
                $action['secondary_player_key'],
                $action['opponent_player_key'],
            );
        }
        unset($action);
        $result['frame_player_identities'] = array_values($playerIdentities);

        return $result;
    }

    /**
     * @param  array<string, mixed>  $result
     * @return array{payload: string, player_keys: list<int>}
     */
    private function deferReplayFrames(array &$result): array
    {
        $playerIdentities = [];
        foreach ($result['timeline'] ?? [] as &$action) {
            foreach ($action['player_positions'] ?? [] as $position) {
                $playerIdentities[(int) $position['player_key']] = [
                    'player_name' => (string) $position['player_name'],
                    'side' => (string) $position['side'],
                    'assigned_role' => (string) $position['assigned_role'],
                ];
            }
            if (! str_starts_with((string) ($action['outcome'] ?? ''), 'penalty-kick-')) {
                unset($action['player_positions']);
            }
        }
        unset($action);

        $result['_frame_player_identities'] = $playerIdentities;
        $payload = json_encode(
            $result['frames'] ?? [],
            JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE,
        );
        unset($result['frames']);

        return [
            'payload' => $payload,
            'player_keys' => array_keys($playerIdentities),
        ];
    }

    /**
     * @param  array{payload: string, player_keys: list<int>}  $deferredReplay
     * @return list<array<string, mixed>>
     */
    private function restorePublicFrames(array $deferredReplay): array
    {
        $frames = json_decode($deferredReplay['payload'], true, flags: JSON_THROW_ON_ERROR);
        if (! is_array($frames)) {
            throw new \UnexpectedValueException('The spatial replay frames could not be restored.');
        }
        $frameIdentityIndexes = array_flip($deferredReplay['player_keys']);
        foreach ($frames as &$frame) {
            if (($frame['players_packed'] ?? false) === true) {
                for ($index = 0; $index < count($frame['players']); $index += 5) {
                    $playerKey = (int) $frame['players'][$index];
                    $frame['players'][$index] = (int) ($frameIdentityIndexes[$playerKey] ?? -1);
                }
            }
            $frame['ball']['controlling_player_key'] = null;
        }
        unset($frame);

        return array_values($frames);
    }

    /**
     * @param  array<string, mixed>  $result
     * @param  array<string, mixed>  $fixture
     * @return array<string, mixed>
     */
    private function storedReport(array $result, int $fixtureIndex, array $fixture): array
    {
        $timeline = array_map(fn (array $action): array => array_diff_key($action, [
            'player_positions' => true,
            'actor_position' => true,
            'ball_from' => true,
            'ball_to' => true,
            'frame_start' => true,
            'play_frame_start' => true,
            'frame_end' => true,
            'tactical_context' => true,
        ]), $result['timeline'] ?? []);

        return array_merge(array_diff_key($result, [
            'frames' => true,
            'timeline' => true,
            'diagnostics' => true,
            'goals' => true,
            'assists' => true,
            'cards' => true,
            'injuries' => true,
            'substitutions' => true,
            'assistant_decisions' => true,
        ]), [
            'timeline' => $timeline,
            'report_version' => 2,
            'fixture_index' => $fixtureIndex,
            'competition' => (string) $fixture['competition'],
            'competition_round' => (int) $fixture['round'],
            'fixture_date' => (string) $fixture['date'],
        ]);
    }

    /** @param array<string, mixed> $world */
    private function compactHistoricalMatchReports(array &$world): void
    {
        if (isset($world['match_reports']) && is_array($world['match_reports'])) {
            foreach ($world['match_reports'] as &$report) {
                if (is_array($report)) {
                    $this->compactHistoricalMatchReport($report);
                }
            }
            unset($report);
        }
        if (isset($world['calendar']['friendly_match_reports']) && is_array($world['calendar']['friendly_match_reports'])) {
            foreach ($world['calendar']['friendly_match_reports'] as &$report) {
                if (is_array($report)) {
                    $this->compactHistoricalMatchReport($report);
                }
            }
            unset($report);
        }
    }

    /** @param array<string, mixed> $report */
    private function compactHistoricalMatchReport(array &$report): void
    {
        if ((int) ($report['report_version'] ?? 1) >= 2) {
            return;
        }
        unset($report['frames']);
        if (isset($report['timeline']) && is_array($report['timeline'])) {
            foreach ($report['timeline'] as &$action) {
                unset(
                    $action['player_positions'],
                    $action['actor_position'],
                    $action['ball_from'],
                    $action['ball_to'],
                    $action['frame_start'],
                    $action['play_frame_start'],
                    $action['frame_end'],
                    $action['tactical_context'],
                );
            }
            unset($action);
        }
        foreach (['goals', 'assists', 'cards', 'injuries', 'substitutions', 'assistant_decisions'] as $key) {
            unset($report[$key]);
        }
        $report['report_version'] = 2;
    }

    /**
     * @param  array<array-key, mixed>  $payload
     * @return array<string, mixed>
     */
    private function stringKeyedPayload(array $payload): array
    {
        $result = [];
        foreach ($payload as $key => $value) {
            $result[(string) $key] = $value;
        }

        return $result;
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<int>  $selection
     * @return list<array{name: string, position: string, age: int, assigned_role: string, suitability: string, rating: string}>
     */
    private function publicLineup(array $world, array $selection, string $formation): array
    {
        $roles = FormationRoles::for($formation);
        $players = array_column($world['players'], null, 'player_key');

        return array_map(function (int $playerKey, int $index) use ($players, $roles, $formation): array {
            $player = $players[$playerKey] ?? throw new \DomainException(
                'The saved team selection is out of date. Re-select your team and try again.'
            );
            $position = Position::from((string) $player['position']);
            $suitability = PositionSuitability::assess($position, $roles[$index], $formation, $playerKey, $player['skill']);

            return [
                'name' => (string) $player['name'],
                'position' => $position->value,
                'age' => (int) $player['age'],
                'assigned_role' => $roles[$index]->value,
                'suitability' => $suitability['label'],
                'rating' => (string) $player['skill'],
            ];
        }, $selection, array_keys($selection));
    }
}

final class SeededMatchKey
{
    public static function forFixture(int $baseSeed, int $fixtureIndex): int
    {
        $hash = hash('sha256', $baseSeed.':fixture:'.$fixtureIndex, true);

        return ord($hash[0]) | ord($hash[1]) << 8;
    }

    public static function forFriendly(int $baseSeed, int $slot): int
    {
        $hash = hash('sha256', $baseSeed.':friendly:'.$slot, true);

        return ord($hash[0]) | ord($hash[1]) << 8;
    }
}
