<?php

namespace App\Application\Careers;

use App\Domain\Football\ContractClock;
use App\Domain\Football\LivingCareerEngine;
use App\Domain\Football\PlayerDevelopmentPlans;
use App\Domain\Football\PlayerSkillProfile;
use App\Domain\Football\SeasonEngine;
use App\Models\Career;

final class LivingCareerService
{
    public function __construct(
        private readonly SnapshotService $snapshots,
        private readonly LivingCareerEngine $living,
        private readonly SeasonEngine $seasons,
        private readonly EconomyService $economy,
    ) {}

    /** @return array<string, mixed> */
    public function view(Career $career): array
    {
        $state = $this->snapshots->load($career);
        $this->living->ensure($state['football']);

        return $this->project($state['football']);
    }

    /** @param array<string, mixed> $command
     * @return array<string, mixed>
     */
    public function command(Career $career, array $command): array
    {
        $state = $this->snapshots->load($career);
        $world = &$state['football'];
        $this->living->ensure($world);
        match ($command['operation']) {
            'advance-unemployed-week' => $this->advanceUnemployedWeek($world),
            'advance-preseason-week' => $this->advancePreseasonWeek($world, $career),
            'set-development-plan' => PlayerDevelopmentPlans::set($world, (int) $command['player_key'], (string) $command['position'], (int) $command['minutes_goal']),
            'add-trialist' => $this->living->addTrialist(
                $world,
                (string) $command['position'],
                (int) $command['trial_matches'],
            ),
            'sign-trialist' => $this->living->signTrialist($world, (string) $command['trialist_key']),
            'retain-trialist' => $this->living->retainTrialist($world, (string) $command['trialist_key']),
            'release-trialist' => $this->living->releaseTrialist($world, (string) $command['trialist_key']),
            'request-stadium' => $this->living->requestStadium($world, (int) $command['capacity']),
            'acknowledge-appointment' => $this->living->acknowledgeAppointment(
                $world,
                (string) $command['appointment_id'],
            ),
            'set-job-interest' => $this->living->setJobInterest($world, (bool) $command['considering_moves']),
            'apply-job' => $this->living->applyForJob($world, (string) $command['club_name']),
            'respond-job-offer' => $this->living->respondToJobOffer($world, (string) $command['offer_id'], (bool) $command['accept']),
            'respond-approach' => $this->living->respondToApproach(
                $world,
                (string) ($command['approach_id'] ?? $command['approach_club_name']),
                (bool) $command['accept'],
            ),
            default => throw new \DomainException('Unknown living-career command.'),
        };
        $managedClubName = $world['living']['manager']['status'] === 'employed'
            ? $world['living']['manager']['club_name']
            : null;
        if (is_string($managedClubName) && $managedClubName !== '') {
            $career->forceFill(['club_name' => $managedClubName]);
        }
        $this->snapshots->commit(
            $career,
            $state,
            'autosave',
            (int) $command['expected_version'],
            'living-'.$command['operation_id'],
        );

        return $this->project($world);
    }

    /** @param array<string, mixed> $world */
    private function advanceUnemployedWeek(array &$world): void
    {
        if (($world['living']['manager']['status'] ?? 'employed') !== 'unemployed') {
            throw new \DomainException('Only an unemployed manager can advance without a club fixture.');
        }
        $date = $this->seasons->advanceUnmanagedLeagueWeek($world);
        if ($date === null) {
            throw new \DomainException('There are no league fixtures left to process.');
        }
        $world['calendar']['tick'] = (int) $world['calendar']['tick'] + 1;
        $world['calendar']['week'] = (int) $world['calendar']['week'] + 1;
        ContractClock::advance($world);
        $this->living->processExpiredContracts($world);
        $this->living->assessAiManagerAfterMatchday($world, $date);
    }

    /** @param array<string, mixed> $world */
    private function advancePreseasonWeek(array &$world, Career $career): void
    {
        if (! in_array(($world['calendar']['stage'] ?? null), ['close-season', 'preseason-weeks'], true)) {
            throw new \DomainException('The pre-season programme is not currently active.');
        }
        if (($world['living']['manager']['status'] ?? 'employed') !== 'employed') {
            throw new \DomainException('Only an employed manager can advance the club close season.');
        }
        if (($world['calendar']['stage'] ?? null) === 'close-season') {
            $this->living->advanceSeason($world);
            $this->living->processExpiredContracts($world);
            $world = $this->seasons->rollover($world);
            $career->forceFill(['season' => (int) $world['calendar']['season'], 'game_week' => 1]);
        }
        $this->economy->processWeeklyTick($world);
        $week = min(5, (int) ($world['calendar']['close_season_week'] ?? 0) + 1);
        $world['calendar']['close_season_week'] = $week;
        if ($week === 1) {
            $human = (int) $world['human_club_key'];
            $world['living']['retirement_news'] = [
                'club_name' => $world['clubs'][$human]['name'],
                'players' => array_column(array_filter(
                    $world['players'],
                    fn (array $player): bool => (int) $player['club_key'] === $human
                        && LivingCareerEngine::retiresThisSeason($player),
                ), 'name'),
            ];
        } else {
            unset($world['living']['retirement_news']);
        }
        $world['calendar']['tick'] = (int) $world['calendar']['tick'] + 1;
        if ($week === 5) {
            $world['calendar']['stage'] = 'pre-season';
            $world['calendar']['close_season_week'] = 0;
        }
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    private function project(array $world): array
    {
        $living = $world['living'];
        $board = array_diff_key($living['board'], [
            'chairman_profile' => true, 'appointment_grace_matches' => true, 'season_grace_through_match' => true,
        ]);
        $manager = $living['manager'];
        $manager['history'] = array_map(fn (array $season): array => array_diff_key($season, ['board_grace_matches' => true]), $manager['history']);
        $profile = $living['board']['chairman_profile'] ?? [];
        $board['chairman'] = [
            'name' => (string) ($profile['chairman_name'] ?? 'The Chairman'),
            'wealth' => (string) ($profile['wealth'] ?? 'Modest'),
            'attitude' => (string) ($profile['attitude'] ?? 'Balanced'),
            'patience' => (int) ($profile['patience'] ?? 50),
            'ambition' => (int) ($profile['ambition'] ?? 50),
            'youth_focus' => (int) ($profile['youth_focus'] ?? 50),
        ];
        $trialists = array_map(fn (array $trialist): array => [
            ...array_diff_key($trialist, [
                'ability' => true,
                'attributes' => true,
                'assessment_seed' => true,
                'skill' => true,
                'skill_variant' => true,
                'potential' => true,
                'development_profile' => true,
                'talent_tag' => true,
            ]),
            'skills' => PlayerSkillProfile::forPlayer($trialist),
        ], $living['youth']['trialists']);
        $stadium = $living['stadium'];
        $stadium['estimated_expansion_cost_minor_units'] = 5000 * 85000;
        $vacancies = array_column(array_filter(
            $living['vacancies'] ?? [],
            fn (array $vacancy): bool => ($vacancy['status'] ?? 'open') === 'open',
        ), 'club_name');
        $recoveryClub = $living['job_search']['recovery_club_name'] ?? null;
        if (is_string($recoveryClub) && in_array($recoveryClub, $vacancies, true)) {
            $vacancies = [$recoveryClub, ...array_values(array_diff($vacancies, [$recoveryClub]))];
        }
        $humanPlayers = array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key']);
        $under18Count = count(array_filter($humanPlayers, fn (array $player): bool => (int) $player['age'] < 18));
        $seniorCount = count($humanPlayers) - $under18Count;

        return [
            'manager' => $manager, 'board' => $board,
            'development' => PlayerDevelopmentPlans::view($world),
            'youth' => [
                'trialists' => $trialists,
                'trialist_limit' => LivingCareerEngine::TRIALIST_LIMIT,
                'pending_review_count' => count(array_filter($trialists, fn (array $trialist): bool => (bool) ($trialist['review_pending'] ?? false))),
                'under_18_limit' => LivingCareerEngine::YOUTH_LIMIT,
                'under_18_count' => $under18Count,
                'senior_limit' => 25,
                'senior_count' => $seniorCount,
            ],
            'stadium' => $stadium,
            'ai_managers' => array_slice($living['ai_managers'], 0, 12),
            'unemployed_managers' => array_values(array_map(
                fn (array $manager): array => array_intersect_key($manager, array_flip([
                    'manager_id', 'name', 'ability', 'reputation', 'status', 'previous_club_name',
                ])),
                $living['unemployed_managers'] ?? [],
            )),
            'manager_pressure' => $this->living->managerPressureReport($world),
            'vacancies' => $vacancies, 'world_history' => $living['world_history'],
            'manager_news' => $living['manager_news'] ?? [],
            'retirement_news' => (int) ($world['calendar']['close_season_week'] ?? 0) === 1
                && ($living['retirement_news']['club_name'] ?? null) === $living['manager']['club_name']
                ? $living['retirement_news']['players'] ?? []
                : [],
            'narrative' => $living['narrative'] ?? null,
            'job_search' => [...$living['job_search'], 'considering_moves' => ($living['manager']['status'] ?? 'employed') === 'unemployed'
                || ($living['job_search']['not_considering_moves_season'] ?? null) !== (int) $world['calendar']['season']],
            'season' => $world['calendar']['season'], 'week' => $world['calendar']['week'],
            'stage' => $world['calendar']['stage'],
            'close_season_week' => (int) ($world['calendar']['close_season_week'] ?? 0),
            'expired_contracts' => $world['calendar']['expired_contracts'] ?? [],
        ];
    }
}
