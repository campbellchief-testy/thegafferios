<?php

namespace App\Domain\Football;

final class LivingCareerEngine
{
    public const TRIALIST_LIMIT = 10;

    public const YOUTH_LIMIT = 10;

    private const DEEP_RIVALRIES = [
        ['Liverpool', 'Manchester Utd'],
        ['Manchester Utd', 'Arsenal'],
        ['Arsenal', 'Chelsea'],
        ['Rangers', 'Celtic'],
    ];

    public function __construct(
        private readonly PlayerCountryGenerator $playerCountries,
        private readonly SeasonNarrative $seasonNarrative,
    ) {}

    /** @param array<string, mixed> $world */
    public function ensure(array &$world): void
    {
        $this->reconcileCalendarStage($world);
        ContractClock::ensure($world);
        foreach ($world['players'] as &$player) {
            if ((int) ($player['age'] ?? 18) < 18) {
                $player['contract']['weekly_wage_minor_units'] = PlayerWage::YOUTH_WEEKLY_WAGE_MINOR_UNITS;
                $player['contract']['youth_contract'] = true;
                $player['listed'] = false;
            }
        }
        unset($player);
        foreach ($world['clubs'] as $clubKey => &$clubProfile) {
            $generatedProfile = ChairmanProfile::forClub(
                (string) ($clubProfile['source_name'] ?? $clubProfile['name']),
                (string) ($clubProfile['reputation'] ?? ClubReputation::National->value),
                (int) $clubKey,
            );
            $clubProfile['chairman_profile'] = array_merge(
                $generatedProfile,
                is_array($clubProfile['chairman_profile'] ?? null) ? $clubProfile['chairman_profile'] : [],
            );
        }
        unset($clubProfile);
        if (isset($world['living'])) {
            $humanProfile = $world['clubs'][$world['human_club_key']]['chairman_profile'];
            $world['living']['board']['chairman_profile'] = array_merge(
                $humanProfile,
                is_array($world['living']['board']['chairman_profile'] ?? null)
                    ? $world['living']['board']['chairman_profile']
                    : [],
            );
            if (($world['living']['board']['assessment']['decision'] ?? null) === 'Protected review period'
                || ($world['living']['board']['assessment']['decision'] ?? null) === 'Review deferred after a win') {
                $world['living']['board']['assessment']['decision'] = 'Monitoring performance';
                $world['living']['board']['assessment']['explanation'] = 'The board considers the league objective, the wider record and recent form.';
            }
            if (($world['living']['board']['warning'] ?? null) === 'Last season’s results have earned the manager extra time from the board.') {
                $world['living']['board']['warning'] = null;
            } elseif (is_string($world['living']['board']['warning'] ?? null)) {
                $world['living']['board']['warning'] = str_replace('Victory has earned a stay of execution. ', '', $world['living']['board']['warning']);
            }
            $manager = &$world['living']['manager'];
            $manager['reputation_scores'] ??= array_map(
                fn (string $level): int => $this->scoreForReputation($level),
                $manager['reputation'],
            );
            $manager['reputation_markers'] ??= [
                'transfer_history_count' => count($this->transferHistory($world['economy']['transfer_history'] ?? null)),
            ];
            $manager['reputation_markers']['cup_honours'] ??= [];
            $manager['employment_history'] ??= $this->legacyEmploymentHistory($world);
            if (($manager['status'] ?? 'employed') === 'employed') {
                $world['living']['board']['dismissed'] = false;
                $warning = strtolower((string) ($world['living']['board']['warning'] ?? ''));
                $objective = strtolower((string) ($world['living']['board']['objective'] ?? ''));
                if (str_contains($warning, 'terminated your contract') || str_contains($warning, 'dismissed')) {
                    $world['living']['board']['warning'] = null;
                }
                if (str_contains($objective, 'terminated') || str_contains($objective, 'dismissed')) {
                    $rank = (int) ($world['tables'][$world['human_club_key']]['rank'] ?? 1);
                    $world['living']['board']['objective'] = $this->objectiveForRank($rank);
                }
            }
            $patience = max(0, min(100, (int) ($world['living']['board']['chairman_profile']['patience'] ?? 55)));
            $world['living']['board']['appointment_matches_played'] ??= (int) ($world['tables'][$world['human_club_key']]['played'] ?? 0);
            $world['living']['board']['appointment_grace_matches'] = max(
                (int) ($world['living']['board']['appointment_grace_matches'] ?? 0),
                $this->appointmentGraceMatches($patience),
            );
            if ((int) ($world['living']['board']['assessment_version'] ?? 1) < 2) {
                $rank = (int) ($world['tables'][$world['human_club_key']]['rank'] ?? 1);
                $target = $this->boardTargetRank(
                    $world,
                    (int) $world['human_club_key'],
                    (string) ($world['living']['board']['objective'] ?? ''),
                );
                $clubName = (string) $world['clubs'][$world['human_club_key']]['name'];
                $dismissal = array_find(
                    array_reverse($world['living']['manager_news'] ?? []),
                    fn (array $news): bool => ($news['type'] ?? null) === 'dismissal'
                        && ($news['player_manager'] ?? false)
                        && ($news['club_name'] ?? null) === $clubName,
                );
                $recentDismissal = is_array($dismissal)
                    && (int) ($dismissal['season'] ?? -1) === (int) $world['calendar']['season']
                    && (int) $world['calendar']['tick'] - (int) ($dismissal['tick'] ?? -100) >= 0
                    && (int) $world['calendar']['tick'] - (int) ($dismissal['tick'] ?? -100) <= 1;
                if (($world['living']['board']['dismissed'] ?? false) && $rank <= $target && $recentDismissal) {
                    $manager['status'] = 'employed';
                    $manager['club_name'] = $clubName;
                    $world['living']['board']['dismissed'] = false;
                    $world['living']['board']['warning'] = null;
                    $world['living']['board']['confidence'] = max(
                        55,
                        min(75, 55 + ($target - $rank)),
                    );
                    $world['living']['board']['league_position'] = $rank;
                    $world['living']['board']['expected_league_position'] = $target;
                    $world['living']['board']['last_assessment'] = $target - $rank;
                    foreach ($world['living']['ai_managers'] as &$aiManager) {
                        if ($aiManager['club_name'] === $clubName && ($aiManager['status'] ?? 'employed') === 'employed') {
                            $aiManager['status'] = 'departed';
                        }
                    }
                    unset($aiManager);
                    if (! array_any(
                        $manager['employment_history'],
                        fn (array $employment): bool => $employment['club_name'] === $clubName
                            && $employment['to_season'] === null,
                    )) {
                        $manager['employment_history'][] = [
                            'club_name' => $clubName,
                            'from_season' => (int) $world['calendar']['season'],
                            'to_season' => null,
                            'departure' => null,
                        ];
                    }
                }
                $world['living']['board']['assessment_version'] = 2;
            }
            unset($manager);
            $world['living']['manager']['transfer_history'] = $this->transferHistory(
                $world['living']['manager']['transfer_history'] ?? $world['economy']['transfer_history'] ?? null,
            );
            foreach ($world['living']['manager']['transfer_history'] as &$transfer) {
                $transfer += [
                    'player_key' => -1,
                    'season' => (int) $world['calendar']['season'],
                    'week' => max(1, (int) ($transfer['tick'] ?? 1)),
                    'forced' => false,
                ];
            }
            unset($transfer);
            $world['living']['job_search'] ??= ['offer' => null, 'active_interview' => null, 'last_outcome' => null, 'approaches' => []];
            $world['living']['job_search']['last_approach_tick'] ??= -8;
            $appointmentAnnouncement = $world['living']['job_search']['appointment_announcement'] ?? null;
            if (is_array($appointmentAnnouncement) && ! isset($appointmentAnnouncement['appointment_id'])) {
                $world['living']['job_search']['appointment_announcement'] = null;
            }
            $this->ensureApproachIds($world);
            $this->deduplicateSameSeasonApproaches($world);
            $this->closeUnwantedApproaches($world);
            $world['living']['vacancies'] ??= [];
            $this->removeNonPlayableJobOpportunities($world);
            $legacyInterview = $world['living']['job_search']['active_interview'] ?? null;
            if (is_array($legacyInterview) && ! is_array($world['living']['job_search']['offer'] ?? null)) {
                $this->createJobOffer($world, (string) $legacyInterview['club_name']);
            }
            $world['living']['job_search']['active_interview'] = null;
            $world['living']['job_search']['offer'] ??= null;
            $world['living']['manager_news'] ??= [];
            foreach ($world['living']['ai_managers'] as $index => &$manager) {
                $club = array_find(
                    $world['clubs'],
                    fn (array $candidate): bool => $candidate['name'] === ($manager['club_name'] ?? null),
                );
                $country = (string) ($club['country'] ?? $manager['country'] ?? 'England');
                if ((int) ($manager['name_version'] ?? 1) < ManagerProfile::NAME_VERSION
                    || preg_match('/\s+\d+$/', (string) ($manager['name'] ?? '')) === 1) {
                    $manager['name'] = ManagerProfile::generatedName(
                        $index,
                        (int) $world['base_seed'],
                        $country,
                    );
                }
                $manager['name_version'] = ManagerProfile::NAME_VERSION;
                $reputation = (string) ($club['reputation'] ?? ClubReputation::Regional->value);
                $manager += [
                    'manager_id' => 'legacy-manager-'.substr(hash('sha256', $world['base_seed'].'|'.$index.'|'.$manager['name']), 0, 16),
                    'ability' => ManagerProfile::targetAbility($reputation),
                    'reputation' => $reputation,
                    'confidence' => 55,
                    'patience' => 35 + (($index * 17) % 46),
                    'poor_run' => 0,
                    'assessments' => 0,
                    'country' => $country,
                ];
                $manager['country'] = $country;
            }
            unset($manager);
            $this->ensureUnemployedManagerPool($world);
            foreach ($world['living']['unemployed_managers'] as $index => &$manager) {
                $country = (string) ($manager['country'] ?? $this->managerCountryForSequence(
                    $world,
                    count($world['living']['ai_managers']) + $index,
                ));
                if ((int) ($manager['name_version'] ?? 1) < ManagerProfile::NAME_VERSION) {
                    $manager['name'] = ManagerProfile::generatedName(
                        count($world['living']['ai_managers']) + $index,
                        (int) $world['base_seed'],
                        $country,
                    );
                }
                $manager['name_version'] = ManagerProfile::NAME_VERSION;
                $manager['country'] = $country;
            }
            unset($manager);
            $this->ensureAiManagerCoverage($world);
            $this->ensureRecoveryVacancy($world);
            $this->syncManagerCupHonours($world);
            $this->ensureSeasonNarrative($world);
            $this->ensureYouthTrials($world);

            return;
        }
        $club = $world['clubs'][$world['human_club_key']];
        $world['living'] = [
            'manager' => [
                'status' => 'employed', 'club_name' => $club['name'],
                'reputation' => ['results' => 'Local', 'transfers' => 'Local', 'development' => 'Local', 'infrastructure' => 'Local'],
                'reputation_scores' => ['results' => 0, 'transfers' => 0, 'development' => 0, 'infrastructure' => 0],
                'reputation_markers' => ['transfer_history_count' => 0],
                'seasons' => 0, 'matches' => 0, 'wins' => 0, 'trophies' => 0,
                'history' => [],
                'transfer_history' => $this->transferHistory($world['economy']['transfer_history'] ?? null),
                'employment_history' => [[
                    'club_name' => $club['name'], 'from_season' => 1,
                    'to_season' => null, 'departure' => null,
                ]],
            ],
            'board' => [
                'chairman_profile' => $club['chairman_profile'] ?? ChairmanProfile::forClub((string) ($club['source_name'] ?? $club['name'])),
                'objective' => 'Build a stable league campaign', 'confidence' => 65,
                'warning' => null, 'dismissed' => false, 'assessment_version' => 2,
                'appointment_matches_played' => 0, 'appointment_grace_matches' => $this->appointmentGraceMatches(55),
            ],
            'youth' => ['last_intake_season' => 0, 'trialist_sequence' => 0, 'trialists' => []],
            'stadium' => ['capacity' => $club['stadium_capacity'], 'project' => null, 'infrastructure_reputation' => 'Local'],
            'ai_managers' => array_map(fn (array $club, int $index): array => ManagerProfile::employed(
                $club,
                $index,
                (int) $world['base_seed'],
            ), array_values(array_filter(
                $world['clubs'],
                fn (array $candidate): bool => (int) $candidate['club_key'] !== (int) $world['human_club_key'],
            )), array_keys(array_values(array_filter(
                $world['clubs'],
                fn (array $candidate): bool => (int) $candidate['club_key'] !== (int) $world['human_club_key'],
            )))),
            'unemployed_managers' => [],
            'manager_sequence' => count($world['clubs']) - 1,
            'world_history' => [],
            'vacancies' => [],
            'manager_news' => [],
            'job_search' => ['offer' => null, 'active_interview' => null, 'last_outcome' => null, 'approaches' => [], 'last_approach_tick' => -8],
        ];
        $world['living']['manager']['reputation_markers']['cup_honours'] = [];
        $this->ensureUnemployedManagerPool($world);
        $this->ensureSeasonNarrative($world);
        $this->syncManagerCupHonours($world);
        $this->intake($world);
    }

    /** @param array<string, mixed> $world */
    private function reconcileCalendarStage(array &$world): void
    {
        if (! in_array(($world['calendar']['stage'] ?? null), ['preseason-weeks', 'pre-season'], true)) {
            return;
        }

        $competitiveSeasonStarted = array_any(
            $world['fixtures'] ?? [],
            fn (array $fixture): bool => ($fixture['home_goals'] ?? null) !== null,
        );
        if ($competitiveSeasonStarted) {
            $world['calendar']['stage'] = 'in-season';
        }
    }

    /**
     * Assess one manager from a losing club and progress existing vacancies.
     *
     * @param  array<string, mixed>  $world
     */
    public function assessAiManagerAfterMatchday(array &$world, string $date, ?int $preferredClubKey = null): void
    {
        $this->ensure($world);
        $this->progressVacancies($world);
        $losingClubKeys = [];
        foreach ($world['fixtures'] as $fixture) {
            if ($fixture['date'] !== $date || $fixture['home_goals'] === null || $fixture['home_goals'] === $fixture['away_goals']) {
                continue;
            }
            $losingClubKeys[] = (int) ($fixture['home_goals'] < $fixture['away_goals']
                ? $fixture['home_club_key']
                : $fixture['away_club_key']);
        }
        $losingClubKeys = array_values(array_unique(array_diff($losingClubKeys, [(int) $world['human_club_key']])));
        if ($losingClubKeys === []) {
            $this->maybeCreateApproach($world, (int) $world['calendar']['season']);

            return;
        }

        $managerIndexes = [];
        foreach ($world['living']['ai_managers'] as $index => $manager) {
            $clubKey = array_search($manager['club_name'], array_column($world['clubs'], 'name'), true);
            if ($manager['status'] === 'employed' && $clubKey !== false && in_array($clubKey, $losingClubKeys, true)) {
                $managerIndexes[(int) $clubKey] = $index;
            }
        }
        if ($managerIndexes === []) {
            $this->maybeCreateApproach($world, (int) $world['calendar']['season']);

            return;
        }

        $candidateClubKeys = array_keys($managerIndexes);
        sort($candidateClubKeys);
        if ($preferredClubKey !== null && isset($managerIndexes[$preferredClubKey])) {
            $candidateClubKeys = [$preferredClubKey, ...array_values(array_diff($candidateClubKeys, [$preferredClubKey]))];
        }
        foreach ($candidateClubKeys as $clubKey) {
            $managerIndex = $managerIndexes[$clubKey];
            $manager = &$world['living']['ai_managers'][$managerIndex];
            $rank = (int) ($world['tables'][$clubKey]['rank'] ?? 1);
            $played = (int) ($world['tables'][$clubKey]['played'] ?? 0);
            $expectedRank = $this->expectedRank($world, $clubKey);
            $recentPoints = $this->recentLeaguePoints($world, $clubKey);
            $manager['assessments'] = (int) $manager['assessments'] + 1;
            $manager['poor_run'] = $recentPoints <= 4 && $rank > $expectedRank
                ? (int) $manager['poor_run'] + 1
                : max(0, (int) $manager['poor_run'] - 1);
            $positionChange = max(-8, min(4, $expectedRank - $rank));
            $formChange = match (true) {
                $recentPoints <= 1 => -8,
                $recentPoints <= 4 => -4,
                $recentPoints <= 7 => -1,
                default => 2,
            };
            $change = $positionChange + $formChange;
            if ($change < 0) {
                $change = -max(1, (int) ceil(abs($change) * (135 - (int) $manager['patience']) / 85));
            }
            $manager['confidence'] = max(0, min(100, (int) $manager['confidence'] + $change));
            $graceMatches = 5 + intdiv((int) $manager['patience'], 20);
            $dismissalThreshold = 24 - intdiv((int) $manager['patience'], 5);
            if ($played >= $graceMatches && (int) $manager['poor_run'] >= 2 && (int) $manager['confidence'] <= $dismissalThreshold) {
                $this->dismissAiManager($world, $managerIndex, $clubKey, $rank, $recentPoints);
            }
            unset($manager);
        }

        $this->maybeCreateApproach($world, (int) $world['calendar']['season']);
    }

    /** @param array<string, mixed> $world
     * @return array{stage: string, season: int, week: int, detail: string}|null
     */
    public function assessAfterMatch(array &$world, ?int $matchWeek = null): ?array
    {
        $this->ensure($world);
        $human = (int) $world['human_club_key'];
        $living = &$world['living'];
        if (($living['manager']['status'] ?? 'employed') !== 'employed' || ($living['board']['dismissed'] ?? false)) {
            return null;
        }

        $table = $world['tables'][$human];
        $living['board']['appointment_matches_played'] = min(
            65535,
            (int) ($living['board']['appointment_matches_played'] ?? 0) + 1,
        );
        $rank = (int) ($table['rank'] ?? 1);
        $expectedRank = $this->boardTargetRank($world, $human, (string) $living['board']['objective']);
        $recentPoints = $this->recentLeaguePoints($world, $human);
        $positionScore = max(-6, min(6, $expectedRank - $rank));
        $formScore = match (true) {
            $recentPoints >= 10 => 3,
            $recentPoints >= 7 => 1,
            $recentPoints <= 1 => -4,
            $recentPoints <= 4 => -2,
            default => 0,
        };
        $matchAssessment = $this->matchBoardAssessment($world, $human);
        $performanceChange = $positionScore + $formScore + $matchAssessment['change'];
        $patience = max(0, min(100, (int) ($living['board']['chairman_profile']['patience'] ?? 55)));
        $earnedGrace = (int) $living['board']['appointment_matches_played']
            <= (int) ($living['board']['season_grace_through_match'] ?? 0);
        if ($performanceChange < 0) {
            $scale = $earnedGrace ? 0.8 : 1;
            $performanceChange = -max(1, (int) ceil(abs($performanceChange) * (140 - $patience) / 85 * $scale));
        } elseif ($performanceChange > 0) {
            $performanceChange = max(1, (int) ceil($performanceChange * (70 + $patience) / 125));
        }

        $confidence = max(0, min(100, (int) $living['board']['confidence'] + $performanceChange));
        $living['board']['confidence'] = $confidence;
        $living['board']['league_position'] = $rank;
        $living['board']['expected_league_position'] = $expectedRank;
        $living['board']['last_assessment'] = $performanceChange;
        $living['board']['last_match_assessment'] = $matchAssessment;
        $living['board']['assessment'] = [
            'season' => (int) $world['calendar']['season'],
            'week' => $matchWeek ?? (int) $world['calendar']['week'],
            'objective' => (string) $living['board']['objective'],
            'league_position' => $rank,
            'recent_points' => $recentPoints,
            'confidence_change' => $performanceChange,
            'match_reason' => $matchAssessment['reason'],
            'decision' => 'Monitoring performance',
            'explanation' => 'The board considers progress against the league objective, points from up to five recent league matches and the latest result.',
        ];
        $living['narrative'] = $this->seasonNarrative->recordMatch(
            $world,
            $human,
            $living['narrative'],
            $confidence,
            $performanceChange,
        );
        $living['board']['expectations'] = $living['narrative']['expectations'];
        $matchesSinceAppointment = (int) $living['board']['appointment_matches_played'];
        $graceMatches = (int) ($living['board']['appointment_grace_matches'] ?? $this->appointmentGraceMatches($patience));
        if ($earnedGrace || $matchesSinceAppointment < $graceMatches) {
            $living['board']['assessment']['decision'] = 'Monitoring performance';
            $living['board']['assessment']['explanation'] = 'The board considers the league objective, the wider record and recent form.';
            $living['board']['warning'] = null;

            return null;
        }

        return $this->reviewManagerPerformance(
            $world,
            $matchWeek ?? (int) $world['calendar']['week'],
            $patience,
            $matchAssessment['won'],
        );
    }

    /** @param array<string, mixed> $world
     * @return array{stage: string, season: int, week: int, detail: string}|null
     */
    private function reviewManagerPerformance(array &$world, int $week, int $patience, bool $won): ?array
    {
        $board = &$world['living']['board'];
        $confidence = (int) $board['confidence'];
        $dismissalThreshold = 20 - intdiv($patience, 10);
        $warningThreshold = 36 - intdiv($patience, 10);
        $season = (int) $world['calendar']['season'];
        $now = ($season - 1) * 52 + $week;
        $review = $board['performance_review'] ?? null;
        if (is_array($review)) {
            $board['assessment']['review_season'] = intdiv((int) $review['due'] - 1, 52) + 1;
            $board['assessment']['review_week'] = ((int) $review['due'] - 1) % 52 + 1;
        }
        $stage = 'scheduled';
        if ($review === null) {
            if ($confidence > $warningThreshold) {
                $board['warning'] = null;

                return null;
            }
            $review = ['due' => $now + 2, 'backed' => false];
        } elseif (! $review['backed'] && $now >= $review['due'] - 1) {
            $stage = 'backed';
            $review = ['due' => max($review['due'], $now + 1), 'backed' => true];
        } elseif ($now >= $review['due']) {
            if ($confidence > $dismissalThreshold) {
                unset($board['performance_review']);
                $board['warning'] = null;
                $board['assessment']['decision'] = 'Manager retained';
                $board['assessment']['explanation'] = 'Board support recovered enough at the announced review for the manager to remain in charge.';

                return [
                    'stage' => 'cleared', 'season' => $season, 'week' => $week,
                    'detail' => 'The board reviewed the manager’s position and agreed that the manager will stay.',
                ];
            }
            if (! $won) {
                $board['assessment']['decision'] = 'Manager dismissed';
                $board['assessment']['explanation'] = 'Support remained too low at the announced review. The decision reflects the wider league record and recent form, not only the latest result.';
                $this->dismissHumanManager(
                    $world,
                    'The board has terminated your contract after reviewing league performance.',
                    'Dismissed after board performance review',
                );
                $world['living']['manager']['last_dismissal']['week'] = $week;

                return null;
            }
            $stage = 'deferred';
            $review['due'] = $now + 1;
        } elseif ($review['backed']) {
            $stage = 'backed';
        }
        $board['performance_review'] = $review;
        $reviewSeason = intdiv($review['due'] - 1, 52) + 1;
        $reviewWeek = ($review['due'] - 1) % 52 + 1;
        $date = "Week {$reviewWeek}".($reviewSeason === $season ? '' : " of Season {$reviewSeason}");
        $announcement = "The manager’s future will be reviewed after {$date}.";
        $detail = match ($stage) {
            'backed' => "The chairman has given the manager a full vote of confidence. {$announcement}",
            'deferred' => $announcement,
            default => $announcement,
        };
        $board['assessment']['decision'] = match ($stage) {
            'backed' => 'Review confirmed',
            'deferred' => 'Performance review scheduled',
            default => 'Performance review scheduled',
        };
        $board['assessment']['review_season'] = $reviewSeason;
        $board['assessment']['review_week'] = $reviewWeek;
        if ($stage === 'deferred') {
            $board['assessment']['explanation'] = 'The board considers the league objective, the wider record and recent form.';
        }
        $board['warning'] = $detail;

        return ['stage' => $stage, 'season' => $reviewSeason, 'week' => $reviewWeek, 'detail' => $detail];
    }

    /** @param array<string, mixed> $world */
    public function advanceSeason(array &$world): void
    {
        $this->ensure($world);
        $season = (int) $world['calendar']['season'];
        $human = (int) $world['human_club_key'];
        $living = &$world['living'];
        $rank = (int) ($world['tables'][$human]['rank'] ?? 20);
        $division = (string) $world['clubs'][$human]['division'];
        $statistics = $world['season_statistics']['players'] ?? [];
        $squadSnapshot = [];
        $nextRegenerationKey = $this->nextPlayerKey($world);
        $regenerations = [];
        $developmentGain = 0;
        foreach ($world['players'] as $index => &$player) {
            $retiring = self::retiresThisSeason($player);
            $stats = $statistics[$player['player_key']] ?? [];
            $appearances = (int) ($stats['appearances'] ?? 0);
            $history = is_array($player['player_history'] ?? null)
                ? array_values(array_filter($player['player_history'], 'is_array'))
                : [];
            $history = array_values(array_filter(
                $history,
                fn (array $entry): bool => (int) ($entry['season'] ?? 0) !== $season,
            ));
            $seasonStats = [
                'season' => $season,
                'club' => (string) ($world['clubs'][(int) $player['club_key']]['name'] ?? 'Free Agent'),
                'appearances' => $appearances,
                'substitute_appearances' => (int) ($stats['substitute_appearances'] ?? 0),
                'goals' => (int) ($stats['goals'] ?? 0),
                'average_rating_tenths' => $appearances > 0 && isset($stats['rating_total_tenths'])
                    ? (int) round((int) $stats['rating_total_tenths'] / $appearances)
                    : null,
            ];
            $history[] = $seasonStats;
            if ((int) $player['club_key'] === $human) {
                $seasonPlayer = [
                    'name' => (string) $player['name'],
                    'position' => (string) $player['position'],
                    'age' => (int) $player['age'],
                    'skill' => (string) $player['skill'],
                ];
                if ($stats !== []) {
                    // Keep the per-player season totals compact in long saves.
                    $seasonPlayer['stats'] = [
                        $seasonStats['appearances'],
                        $seasonStats['substitute_appearances'],
                        $seasonStats['goals'],
                        (int) ($stats['assists'] ?? 0),
                        $seasonStats['average_rating_tenths'],
                    ];
                }
                $squadSnapshot[] = $seasonPlayer;
            }
            $player['player_history'] = array_slice($history, -30);
            $player['age'] = (int) $player['age'] + 1;
            if ((int) $player['club_key'] === $human && (int) $player['age'] === 18 && ($player['contract']['youth_contract'] ?? false)) {
                $player['contract']['expires_tick'] = ContractClock::current($world);
                $player['contract']['renewal_status'] = 'pending';
                $player['contract']['renewal_attempts'] = 0;
                $player['contract']['youth_contract'] = false;
            } elseif ((int) $player['age'] === 18 && ($player['contract']['youth_contract'] ?? false)) {
                $player['contract']['weekly_wage_minor_units'] = PlayerWage::forPlayer($player);
                $player['contract']['youth_contract'] = false;
            }
            $average = $appearances > 0 ? intdiv((int) ($stats['rating_total_tenths'] ?? 600), $appearances) : 60;
            $growth = in_array(($player['development_profile'] ?? null), ['late-superstar', 'wunder-kid'], true) && $player['age'] <= 23
                ? ($player['age'] <= 18 ? 12 : 45)
                : ($player['age'] <= 23 ? min(4, intdiv($appearances, 12) + ($average >= 70 ? 1 : 0)) : ($player['age'] <= 28 ? ($average >= 74 ? 1 : 0) : -max(1, intdiv((int) $player['age'] - 27, 4))));
            if ((int) $player['club_key'] === $human) {
                $developmentGain += max(0, $growth);
            }
            $player['ability'] = max(20, min((int) $player['potential'], (int) $player['ability'] + $growth));
            $player['attributes'] = PlayerAttributes::compact($player);
            $player['skill'] = PlayerSkill::fromRating(PlayerSkill::observedRating((int) $player['ability'], (int) $player['assessment_seed'], 0, (int) $player['form'], (int) $player['confidence']))->value;
            if ($retiring) {
                if ((int) $player['club_key'] !== $human || $living['manager']['status'] === 'unemployed') {
                    $regenerations[] = [
                        'club_key' => $player['club_key'],
                        'position' => $player['position'],
                        'ability' => max(55, (int) $player['ability'] - 45),
                        'country' => $player['country'] ?? null,
                    ];
                }
                unset($world['players'][$index]);
            }
        }
        unset($player);
        $world['players'] = array_values($world['players']);
        foreach ($regenerations as $regeneration) {
            $this->regenerate($world, $regeneration, $season, $nextRegenerationKey++);
        }
        $world['economy']['free_agents'] = array_values(array_filter(
            $world['economy']['free_agents'] ?? [],
            fn (array $player): bool => ! ($player['retiring_this_season'] ?? false),
        ));
        $promotedToSuperLeague = in_array($human, $world['super_league_exchange']['promoted'] ?? [], true);
        $relegatedFromSuperLeague = in_array($human, $world['super_league_exchange']['relegated'] ?? [], true);
        $nonEnglishSuperLeagueDismissal = $relegatedFromSuperLeague
            && ($world['clubs'][$human]['country'] ?? null) !== 'England';
        $confidenceChange = $rank <= 6 ? 8 : ($rank >= 17 ? -18 : 2);
        $living['board']['confidence'] = max(0, min(100, (int) $living['board']['confidence'] + $confidenceChange));
        $mandatoryDismissal = $division === 'League Two' && $rank >= count($world['divisions'][3]['clubs']);
        $boardTarget = $this->boardTargetRank($world, $human, (string) $living['board']['objective']);
        $cupWins = array_keys(array_filter($world['cups'], fn (array $cup): bool => ($cup['winner'] ?? null) === $human));
        $europeanWins = array_keys(array_filter($world['european_competitions'] ?? [], fn (array $competition): bool => ($competition['winner'] ?? null) === $human));
        $managedMatches = (int) $living['board']['appointment_matches_played'];
        unset($living['board']['season_grace_through_match']);
        $earnedGrace = false;
        if (($living['manager']['status'] ?? 'employed') === 'employed'
            && ($nonEnglishSuperLeagueDismissal || $mandatoryDismissal)) {
            $this->dismissHumanManager(
                $world,
                $nonEnglishSuperLeagueDismissal
                    ? 'The board has terminated your contract following relegation from the Euro Super League.'
                    : 'The board has terminated your contract at the end of the season.',
                $nonEnglishSuperLeagueDismissal
                    ? 'Dismissed after relegation from the Euro Super League'
                    : 'Dismissed after the end-of-season review',
            );
        } elseif (($living['manager']['status'] ?? 'employed') === 'employed'
            && $managedMatches > 0
            && ($rank === 1 || $rank < $boardTarget || ($rank === $boardTarget && ($cupWins !== [] || $europeanWins !== [])))) {
            $earnedGrace = true;
            $living['board']['season_grace_through_match'] = $managedMatches + 10;
            unset($living['board']['performance_review']);
            $living['board']['warning'] = null;
        } elseif (! isset($living['board']['performance_review']) && ($living['manager']['status'] ?? 'employed') === 'employed') {
            $living['board']['warning'] = (int) $living['board']['confidence'] < 30
                ? 'Results must improve.'
                : null;
        }
        $living['board']['objective'] = $this->objectiveForRank($rank);
        $manager = &$living['manager'];
        $manager['seasons'] = min(65535, (int) $manager['seasons'] + 1);
        $clubStats = $world['season_statistics']['clubs'][$human] ?? [];
        $manager['matches'] = min(2147483647, (int) $manager['matches'] + (int) ($clubStats['played'] ?? 0));
        $manager['wins'] = min(2147483647, (int) $manager['wins'] + (int) ($world['tables'][$human]['won'] ?? 0));
        $leagueTitle = $rank === 1;
        $manager['trophies'] = min(65535, (int) $manager['trophies'] + (int) $leagueTitle + count($europeanWins));
        $divisionClubKeys = current(array_column(array_filter(
            $world['divisions'],
            fn (array $candidate): bool => $candidate['name'] === $division,
        ), 'clubs')) ?: [];
        $divisionSize = count($divisionClubKeys);
        $isolatedLeague = $division === 'Euro Super League';
        $relegationPlaces = $division === 'League Two' ? 1 : 3;
        $relegated = $relegatedFromSuperLeague
            || (! $isolatedLeague && $divisionSize > 0 && $rank > $divisionSize - $relegationPlaces);
        $promoted = $promotedToSuperLeague
            || (! in_array($division, ['Premier League', 'Euro Super League'], true)
                && ($rank <= 2 || ($world['playoffs'][$division] ?? null) === $human));
        $expectedRank = $this->expectedRank($world, $human);
        $resultGain = max(-6, min(8, $expectedRank - $rank));
        if ($leagueTitle) {
            $resultGain += match ($division) {
                'Premier League' => 45,
                'Championship' => 25,
                'League One' => 18,
                default => 12,
            };
        }
        $resultGain += $promoted && ! $leagueTitle ? 8 : 0;
        $resultGain -= $relegated ? 10 : 0;
        $manager['reputation_scores']['results'] = max(0, (int) $manager['reputation_scores']['results'] + $resultGain);
        $transferCount = count($this->transferHistory($world['economy']['transfer_history'] ?? null));
        $newTransfers = max(0, $transferCount - (int) ($manager['reputation_markers']['transfer_history_count'] ?? 0));
        $manager['reputation_scores']['transfers'] = min(120, (int) $manager['reputation_scores']['transfers'] + min(10, $newTransfers * 2));
        $manager['reputation_markers']['transfer_history_count'] = $transferCount;
        $manager['reputation_scores']['development'] = min(120, (int) $manager['reputation_scores']['development'] + min(12, intdiv($developmentGain, 3)));
        foreach (['results', 'transfers', 'development', 'infrastructure'] as $category) {
            $manager['reputation'][$category] = $this->reputationForScore((int) $manager['reputation_scores'][$category]);
        }
        $honours = [...($leagueTitle ? [$division] : []), ...$cupWins, ...$europeanWins];
        $clubSeason = array_find(
            $world['club_records'][$human]['season_history'] ?? [],
            fn (array $entry): bool => (int) $entry['season'] === $season,
        );
        $manager['history'][] = [
            'season' => $season, 'club_name' => $world['clubs'][$human]['name'],
            'division' => $division, 'position' => $rank,
            'points' => (int) ($world['tables'][$human]['points'] ?? 0),
            'champion' => $leagueTitle, 'promoted' => $promoted,
            'relegated' => $relegated, 'honours' => $honours,
            'fa_cup' => $clubSeason['fa_cup'] ?? ['result' => 'did-not-enter', 'round' => null],
            'league_cup' => $clubSeason['league_cup'] ?? ['result' => 'did-not-enter', 'round' => null],
            'reputation_change' => $resultGain,
            ...(isset($clubSeason['reputation_change']) ? ['club_reputation_change' => $clubSeason['reputation_change']] : []),
            ...($earnedGrace ? ['board_grace_matches' => 10] : []),
            'board_objectives' => array_values(array_map(
                fn (array $expectation): array => [
                    'label' => (string) ($expectation['label'] ?? 'Club objective'),
                    'status' => ($expectation['category'] ?? null) === 'league'
                        ? ($rank <= (int) ($expectation['target_rank'] ?? $boardTarget) ? 'achieved' : 'missed')
                        : (string) ($expectation['status'] ?? 'completed'),
                ],
                $living['board']['expectations'] ?? [],
            )),
            'job_changes' => array_values(array_map(
                fn (array $employment): array => [
                    'club_name' => (string) $employment['club_name'],
                    'departure' => $employment['departure'] ?? null,
                ],
                array_filter(
                    $manager['employment_history'] ?? [],
                    fn (array $employment): bool => (int) ($employment['from_season'] ?? 0) === $season,
                ),
            )),
            'squad_snapshot' => $squadSnapshot,
            'squad_statistics_recorded' => true,
        ];
        $manager['history'] = array_slice($manager['history'], -100);
        $living['world_history'][] = ['season' => $season, 'event' => 'Season completed', 'club_name' => $world['clubs'][$human]['name']];
        $living['world_history'] = array_slice($living['world_history'], -200);
        $this->reviewSeasonBudgets($world, $rank, $division, $cupWins);
        $this->progressStadium($world);
        $this->moveAiManagers($world, $season);
        $this->maybeCreateApproach($world, $season, true);
        $this->intake($world);
    }

    /** @param array<string, mixed> $player */
    public static function retiresThisSeason(array $player): bool
    {
        return ($player['retiring_this_season'] ?? false)
            || (int) $player['age'] + 1 >= 36 + ((int) $player['player_key'] % 3);
    }

    /** @param array<string, mixed> $world */
    public function processExpiredContracts(array &$world): void
    {
        ContractClock::ensure($world);
        $human = (int) $world['human_club_key'];
        $renewed = 0;
        $released = [];
        foreach ($world['players'] as &$player) {
            if ((int) $player['age'] < 18) {
                $player['contract']['weekly_wage_minor_units'] = PlayerWage::YOUTH_WEEKLY_WAGE_MINOR_UNITS;
                $player['contract']['youth_contract'] = true;
            }
            if ((int) $player['club_key'] === $human
                && (int) $player['age'] < 18
                && ContractClock::isExpired($world, $player)) {
                $player['contract']['expires_tick'] = ContractClock::expiryAfterYears(
                    $world,
                    max(1, 18 - (int) $player['age']),
                );
                $player['contract']['youth_contract'] = true;
                $player['contract']['weekly_wage_minor_units'] = PlayerWage::YOUTH_WEEKLY_WAGE_MINOR_UNITS;

                continue;
            }
            if ((int) $player['club_key'] === $human
                || ! ContractClock::isExpired($world, $player)) {
                continue;
            }
            if (! self::retiresThisSeason($player) && $this->aiPlayerRejectsRenewal($world, $player)) {
                $released[] = $player;

                continue;
            }
            $player['contract']['expires_tick'] = ContractClock::expiryAfterYears(
                $world,
                2 + ((int) $player['player_key'] % 3),
            );
            $renewed++;
        }
        unset($player);
        $this->moveExpiredAiPlayersToFreeAgency($world, $released);
        $expired = array_values(array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human
            && ContractClock::isExpired($world, $player)));
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] !== $human
                || ! ContractClock::isExpired($world, $player)) {
                continue;
            }
            if (! in_array($player['contract']['renewal_status'] ?? null, ['pending', 'rejected', 'failed'], true)) {
                $player['contract']['renewal_status'] = 'pending';
                $player['contract']['renewal_attempts'] = 0;
            }
        }
        unset($player);
        $world['calendar']['expired_contracts'] = array_map(fn (array $player): string => (string) $player['name'], $expired);
        $world['calendar']['ai_contracts_renewed'] = $renewed;
        $world['calendar']['ai_contracts_released'] = count($released);
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $player
     */
    private function aiPlayerRejectsRenewal(array $world, array $player): bool
    {
        if ((int) ($player['age'] ?? 18) < 18) {
            return false;
        }
        if (($player['seeded_ai_contract_departure'] ?? false) === true
            && (int) ($player['contract']['expires_tick'] ?? PHP_INT_MAX) <= ContractClock::GAMES_PER_YEAR) {
            return true;
        }

        $playerKey = (int) $player['player_key'];
        $baseSeed = (int) ($world['base_seed'] ?? 0);
        $rejectionChance = SeededRandom::named($baseSeed, 'ai-contract-profile-'.$playerKey)->between(10, 25);
        $offerRoll = SeededRandom::named(
            $baseSeed,
            'ai-contract-offer-'.ContractClock::current($world).'-'.$playerKey,
        )->between(1, 100);

        return $offerRoll <= $rejectionChance;
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<array<string, mixed>>  $released
     */
    private function moveExpiredAiPlayersToFreeAgency(array &$world, array $released): void
    {
        if ($released === []) {
            return;
        }

        $releasedPlayerKeys = array_fill_keys(array_column($released, 'player_key'), true);
        $world['players'] = array_values(array_filter(
            $world['players'],
            fn (array $player): bool => ! isset($releasedPlayerKeys[$player['player_key']]),
        ));
        $world['economy']['free_agents'] ??= [];
        foreach ($released as $player) {
            $world['economy']['free_agents'][] = [
                'free_agent_key' => 'expired-'.$world['calendar']['season'].'-'.$player['player_key'],
                'name' => $player['name'],
                'country' => $player['country'] ?? 'England',
                'position' => $player['position'],
                'age' => $player['age'],
                'skill' => $player['skill'],
                'ability' => $player['ability'],
                'assessment_seed' => (int) ($player['assessment_seed'] ?? $player['player_key']),
                ...(isset($player['development_profile']) ? ['development_profile' => $player['development_profile']] : []),
                ...(isset($player['talent_tag']) ? ['talent_tag' => $player['talent_tag']] : []),
                'weekly_wage_minor_units' => (int) ($player['contract']['weekly_wage_minor_units'] ?? PlayerWage::forPlayer($player)),
                'compensation_minor_units' => 0,
                'transfer_history' => $this->transferHistory($player['transfer_history'] ?? null),
                'player_history' => $this->transferHistory($player['player_history'] ?? null),
            ];
        }
    }

    /** @return list<array<string, mixed>> */
    private function transferHistory(mixed $history): array
    {
        if (! is_array($history)) {
            return [];
        }

        return array_values(array_filter($history, 'is_array'));
    }

    /** @param array<string, mixed> $world */
    private function syncManagerCupHonours(array &$world): void
    {
        $human = (int) $world['human_club_key'];
        $season = (int) $world['calendar']['season'];
        $manager = &$world['living']['manager'];
        $recorded = &$manager['reputation_markers']['cup_honours'];
        foreach (['FA Cup' => 25, 'League Cup' => 18] as $competition => $reputationGain) {
            if (($world['cups'][$competition]['winner'] ?? null) !== $human) {
                continue;
            }
            $honourKey = $season.':'.$competition;
            if (in_array($honourKey, $recorded, true)) {
                continue;
            }
            $recorded[] = $honourKey;
            $manager['trophies'] = min(65535, (int) $manager['trophies'] + 1);
            $manager['reputation_scores']['results'] = min(
                120,
                (int) $manager['reputation_scores']['results'] + $reputationGain,
            );
            $manager['reputation']['results'] = $this->reputationForScore(
                (int) $manager['reputation_scores']['results'],
            );
            $world['living']['world_history'][] = [
                'season' => $season,
                'event' => 'Won '.$competition,
                'club_name' => $world['clubs'][$human]['name'],
            ];
            $world['living']['world_history'] = array_slice($world['living']['world_history'], -200);
        }
    }

    /** @param array<string, mixed> $world */
    private function expectedRank(array $world, int $clubKey): int
    {
        $division = current(array_filter(
            $world['divisions'],
            fn (array $division): bool => in_array($clubKey, $division['clubs'], true),
        ));
        if (! is_array($division)) {
            return 12;
        }
        $clubKeys = $division['clubs'];
        usort($clubKeys, fn (int $left, int $right): int => [(int) $world['clubs'][$right]['strength'], -$right]
            <=> [(int) $world['clubs'][$left]['strength'], -$left]);
        $index = array_search($clubKey, $clubKeys, true);

        return $index === false ? 12 : $index + 1;
    }

    /** @param array<string, mixed> $world */
    private function recentLeaguePoints(array $world, int $clubKey): int
    {
        $division = (string) ($world['clubs'][$clubKey]['division'] ?? '');
        $fixtures = array_values(array_filter(
            $world['fixtures'],
            fn (array $fixture): bool => $fixture['home_goals'] !== null
                && ($fixture['competition'] ?? null) === $division
                && in_array($clubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true),
        ));
        $fixtures = array_slice($fixtures, -5);

        return array_sum(array_map(function (array $fixture) use ($clubKey): int {
            $home = (int) $fixture['home_club_key'] === $clubKey;
            $for = (int) ($home ? $fixture['home_goals'] : $fixture['away_goals']);
            $against = (int) ($home ? $fixture['away_goals'] : $fixture['home_goals']);

            return $for > $against ? 3 : ($for === $against ? 1 : 0);
        }, $fixtures));
    }

    /** @param array<string, mixed> $world
     * @return array{change: int, reason: string|null, european: bool, deep_rival: bool, severe_upset: bool, won: bool}
     */
    private function matchBoardAssessment(array $world, int $clubKey): array
    {
        $fixtureIndex = $world['active_fixture_index'] ?? null;
        $fixture = is_int($fixtureIndex) ? ($world['fixtures'][$fixtureIndex] ?? null) : null;
        if (! is_array($fixture) || $fixture['home_goals'] === null
            || ! in_array($clubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)) {
            return ['change' => 0, 'reason' => null, 'european' => false, 'deep_rival' => false, 'severe_upset' => false, 'won' => false];
        }

        $home = (int) $fixture['home_club_key'] === $clubKey;
        $opponentKey = (int) ($home ? $fixture['away_club_key'] : $fixture['home_club_key']);
        $goalsFor = (int) ($home ? $fixture['home_goals'] : $fixture['away_goals']);
        $goalsAgainst = (int) ($home ? $fixture['away_goals'] : $fixture['home_goals']);
        $margin = $goalsAgainst - $goalsFor;
        $strengthDifference = (int) $world['clubs'][$clubKey]['strength'] - (int) $world['clubs'][$opponentKey]['strength'];
        $expectedToWin = $strengthDifference >= 12;
        $underdog = $strengthDifference <= -12;
        $competition = (string) ($fixture['competition'] ?? '');
        $european = in_array($competition, [EuropeanCompetitionScheduler::EuropeanCup, EuropeanCompetitionScheduler::CupWinnersCup, EuropeanCompetitionScheduler::UefaCup], true);
        $deepRival = $this->areDeepRivals((string) $world['clubs'][$clubKey]['name'], (string) $world['clubs'][$opponentKey]['name']);
        $change = 0;
        $reasons = [];

        if ($european) {
            if ($goalsFor > $goalsAgainst) {
                $change += $underdog ? 5 : 2;
                $reasons[] = $underdog ? 'European upset victory' : 'European victory';
            } elseif ($goalsFor === $goalsAgainst) {
                $change += $expectedToWin ? -2 : ($underdog ? 2 : 0);
                $reasons[] = 'European draw';
            } else {
                $change -= $expectedToWin ? 6 : 3;
                $reasons[] = $expectedToWin ? 'European defeat below expectations' : 'European defeat';
            }
            if (($fixture['leg'] ?? null) === 2
                && is_int($fixture['winner_club_key'] ?? null)
                && (int) $fixture['winner_club_key'] !== $clubKey) {
                $change -= $expectedToWin ? 4 : 1;
                $reasons[] = 'Eliminated from Europe';
            }
        }

        if ($deepRival) {
            $change += $goalsFor > $goalsAgainst ? 5 : ($goalsFor < $goalsAgainst ? -6 : 0);
            $reasons[] = $goalsFor > $goalsAgainst ? 'Deep-rival victory' : ($goalsFor < $goalsAgainst ? 'Deep-rival defeat' : 'Deep-rival draw');
        }

        $severeUpset = $margin >= 4 && $expectedToWin;
        if ($severeUpset) {
            $change -= $margin >= 5 ? 9 : 7;
            $reasons[] = 'Humiliating defeat against weaker opposition';
        }

        return [
            'change' => $change,
            'reason' => $reasons === [] ? null : implode('; ', $reasons),
            'european' => $european,
            'deep_rival' => $deepRival,
            'severe_upset' => $severeUpset,
            'won' => $goalsFor > $goalsAgainst
                || ($goalsFor === $goalsAgainst && ($fixture['winner_club_key'] ?? null) === $clubKey),
        ];
    }

    private function areDeepRivals(string $club, string $opponent): bool
    {
        return array_any(self::DEEP_RIVALRIES, fn (array $rivalry): bool => in_array($club, $rivalry, true) && in_array($opponent, $rivalry, true));
    }

    /**
     * @param  array<string, mixed>  $world
     * @return list<array{name: string, club_name: string, division: string, position: int, expected_position: int, losing_streak: int, pressure: string}>
     */
    public function managerPressureReport(array $world): array
    {
        $this->ensure($world);
        $clubsByName = array_column($world['clubs'], null, 'name');
        $report = [];

        foreach ($world['living']['ai_managers'] as $manager) {
            if (($manager['status'] ?? 'employed') !== 'employed') {
                continue;
            }
            $club = $clubsByName[$manager['club_name']] ?? null;
            if (! is_array($club)) {
                continue;
            }
            $clubKey = (int) $club['club_key'];
            $table = $world['tables'][$clubKey] ?? [];
            $played = (int) ($table['played'] ?? 0);
            if ($played < 4) {
                continue;
            }
            $position = (int) ($table['rank'] ?? 1);
            $expectedPosition = $this->expectedRank($world, $clubKey);
            $positionGap = max(0, $position - $expectedPosition);
            $losingStreak = $this->currentLeagueLosingStreak($world, $clubKey, (string) $club['division']);
            if ($losingStreak < 2 && $positionGap < 3) {
                continue;
            }
            $score = $losingStreak * 4 + $positionGap * 2;
            $report[] = [
                'name' => (string) $manager['name'],
                'club_name' => (string) $club['name'],
                'division' => (string) $club['division'],
                'position' => $position,
                'expected_position' => $expectedPosition,
                'losing_streak' => $losingStreak,
                'pressure' => $score >= 18 ? 'Severe' : ($score >= 10 ? 'High' : 'Building'),
                '_score' => $score,
            ];
        }

        usort($report, function (array $left, array $right): int {
            return $right['_score'] <=> $left['_score']
                ?: $right['losing_streak'] <=> $left['losing_streak']
                ?: ($right['position'] - $right['expected_position']) <=> ($left['position'] - $left['expected_position'])
                ?: $left['club_name'] <=> $right['club_name'];
        });

        return array_map(function (array $manager): array {
            unset($manager['_score']);

            return $manager;
        }, array_slice($report, 0, 10));
    }

    /** @param array<string, mixed> $world */
    private function currentLeagueLosingStreak(array $world, int $clubKey, string $division): int
    {
        $fixtures = array_values(array_filter(
            $world['fixtures'],
            fn (array $fixture): bool => $fixture['competition'] === $division
                && $fixture['home_goals'] !== null
                && in_array($clubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true),
        ));
        usort($fixtures, fn (array $left, array $right): int => [$right['date'], $right['round']] <=> [$left['date'], $left['round']]);
        $streak = 0;
        foreach ($fixtures as $fixture) {
            $home = (int) $fixture['home_club_key'] === $clubKey;
            $goalsFor = (int) ($home ? $fixture['home_goals'] : $fixture['away_goals']);
            $goalsAgainst = (int) ($home ? $fixture['away_goals'] : $fixture['home_goals']);
            if ($goalsFor >= $goalsAgainst) {
                break;
            }
            $streak++;
        }

        return $streak;
    }

    /** @param array<string, mixed> $world */
    public function signTrialist(array &$world, string $trialistKey): void
    {
        $this->ensure($world);
        $trialists = &$world['living']['youth']['trialists'];
        $index = array_search($trialistKey, array_column($trialists, 'trialist_key'), true);
        $squad = array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key']);
        $under18 = array_filter($squad, fn (array $player): bool => (int) $player['age'] < 18);
        if ($index === false) {
            throw new \DomainException('That trialist is no longer available.');
        }
        $trialist = $trialists[$index];
        if (! ($trialist['review_pending'] ?? false)) {
            throw new \DomainException('A trialist must complete a trial match before a youth contract can be offered.');
        }
        if ((int) $trialist['age'] >= 18) {
            throw new \DomainException('Trialists can only be signed as youth players before they turn 18.');
        }
        if (count($under18) >= self::YOUTH_LIMIT) {
            throw new \DomainException('The youth squad is full. You may register up to ten players under 18.');
        }
        HumanSquad::statusForNewSigning($world);
        $key = $this->nextPlayerKey($world);
        $contractYears = max(1, 18 - (int) $trialist['age']);
        $world['players'][] = array_merge(array_diff_key($trialist, [
            'trialist_key' => true,
            'trial_matches_remaining' => true,
            'trial_matches_completed' => true,
            'review_pending' => true,
        ]), [
            'player_key' => $key, 'club_key' => $world['human_club_key'], 'proficiency' => 'Natural',
            'preferred_foot' => $trialist['position'] === Position::LeftBack->value ? 'Left' : 'Right',
            'potential' => (int) ($trialist['potential'] ?? min(255, (int) $trialist['ability'] + 35)),
            'maximum_ability' => (int) $trialist['ability'],
            'fitness' => 230, 'form' => 128, 'confidence' => 128, 'registered' => true,
            'squad_status' => HumanSquad::RESERVE,
            'assessment_seed' => $key % 255, 'contract' => ['expires_tick' => ContractClock::expiryAfterYears($world, $contractYears), 'weekly_wage_minor_units' => PlayerWage::YOUTH_WEEKLY_WAGE_MINOR_UNITS, 'promised_role' => 'Prospect', 'renewal_cooldown_until_tick' => null, 'youth_contract' => true],
            'listed' => false, 'last_transfer_tick' => null,
        ]);
        array_splice($trialists, $index, 1);
    }

    /** @param array<string, mixed> $world */
    public function addTrialist(array &$world, string $position, int $trialMatches): void
    {
        $this->ensure($world);
        $trialists = &$world['living']['youth']['trialists'];
        if (count($trialists) >= self::TRIALIST_LIMIT) {
            throw new \DomainException('The reserve squad may host no more than ten trialists at once.');
        }
        $positionType = Position::tryFrom($position);
        if ($positionType === null || $trialMatches < 1 || $trialMatches > 4) {
            throw new \DomainException('Choose a valid position and a trial lasting between one and four matches.');
        }

        $sequence = (int) $world['living']['youth']['trialist_sequence'];
        $world['living']['youth']['trialist_sequence'] = $sequence + 1;
        $random = SeededRandom::named(
            (int) $world['base_seed'],
            'requested-trialist-'.(int) $world['calendar']['season'].'-'.(int) $world['calendar']['tick'].'-'.$sequence.'-'.$position,
        );
        $profile = YouthTrialistProfile::generate($random);
        $country = $this->playerCountries->generate($random);
        $name = $this->regeneratedPlayerName($world, $country, $random);
        $assessmentSeed = $random->between(0, 254);
        $trialist = [
            'trialist_key' => 'open-trial-'.(int) $world['calendar']['season'].'-'.$sequence,
            'name' => $name,
            'country' => $country,
            'position' => $positionType->value,
            'age' => $random->between(14, 17),
            'ability' => $profile['ability'],
            'skill' => PlayerSkill::fromRating($profile['ability'])->value,
            'potential' => $profile['potential'],
            'development_profile' => $profile['development_profile'],
            'trial_matches_remaining' => $trialMatches,
            'trial_matches_completed' => 0,
            'review_pending' => false,
            'assessment_seed' => $assessmentSeed,
            'skill_variant' => $assessmentSeed & 15,
        ];
        $trialist['attributes'] = PlayerAttributes::compact($trialist);
        $trialists[] = $trialist;
    }

    /** @param array<string, mixed> $world */
    public function advanceTrialistsAfterMatch(array &$world): void
    {
        $this->ensure($world);
        foreach ($world['living']['youth']['trialists'] as &$trialist) {
            if (($trialist['review_pending'] ?? false) || (int) $trialist['trial_matches_remaining'] <= 0) {
                continue;
            }
            $trialist['trial_matches_remaining'] = (int) $trialist['trial_matches_remaining'] - 1;
            $trialist['trial_matches_completed'] = (int) ($trialist['trial_matches_completed'] ?? 0) + 1;
            $trialist['review_pending'] = true;
        }
        unset($trialist);
    }

    /** @param array<string, mixed> $world */
    public function retainTrialist(array &$world, string $trialistKey): void
    {
        $this->ensure($world);
        $index = array_search($trialistKey, array_column($world['living']['youth']['trialists'], 'trialist_key'), true);
        if ($index === false || ! ($world['living']['youth']['trialists'][$index]['review_pending'] ?? false)) {
            throw new \DomainException('That trialist does not have a pending review.');
        }
        if ((int) $world['living']['youth']['trialists'][$index]['trial_matches_remaining'] <= 0) {
            throw new \DomainException('The trial has ended. Sign the player as a youth or release them.');
        }
        $world['living']['youth']['trialists'][$index]['review_pending'] = false;
    }

    /** @param array<string, mixed> $world */
    public function releaseTrialist(array &$world, string $trialistKey): void
    {
        $this->ensure($world);
        $index = array_search($trialistKey, array_column($world['living']['youth']['trialists'], 'trialist_key'), true);
        if ($index === false) {
            throw new \DomainException('That trialist is no longer available.');
        }
        array_splice($world['living']['youth']['trialists'], $index, 1);
    }

    /** @param array<string, mixed> $world */
    public function requestStadium(array &$world, int $capacity): void
    {
        $this->ensure($world);
        $stadium = &$world['living']['stadium'];
        if ($stadium['project'] !== null || $capacity <= (int) $stadium['capacity'] || $capacity > (int) $stadium['capacity'] + 20000) {
            throw new \DomainException('That stadium project cannot be approved.');
        }
        $cost = ($capacity - (int) $stadium['capacity']) * 85000;
        if (! isset($world['economy']) || $cost > (int) $world['economy']['cash_minor_units']) {
            throw new \DomainException('The club cannot make the exact stadium commitment.');
        }
        $world['economy']['cash_minor_units'] -= $cost;
        $world['economy']['ledger'][] = ['tick' => $world['economy']['market_tick'], 'category' => 'stadium-commitment', 'amount_minor_units' => -$cost, 'balance_minor_units' => $world['economy']['cash_minor_units'], 'description' => 'Stadium expansion commitment'];
        $stadium['project'] = ['target_capacity' => $capacity, 'cost_minor_units' => $cost, 'home_matches_remaining' => 10 + ((int) $world['calendar']['season'] % 6)];
        $world['clubs'][$world['human_club_key']]['stadium_capacity'] = intdiv((int) $stadium['capacity'] * 9, 10);
    }

    /** @param array<string, mixed> $world */
    public function acknowledgeAppointment(array &$world, string $appointmentId): void
    {
        $this->ensure($world);
        $announcement = $world['living']['job_search']['appointment_announcement'] ?? null;
        if (! is_array($announcement)) {
            return;
        }
        if (($announcement['appointment_id'] ?? null) !== $appointmentId) {
            throw new \DomainException('This appointment announcement is no longer current.');
        }

        $world['living']['job_search']['appointment_announcement'] = null;
    }

    /** @param array<string, mixed> $world */
    public function setJobInterest(array &$world, bool $consideringMoves): void
    {
        $this->ensure($world);
        $world['living']['job_search']['not_considering_moves_season'] = $consideringMoves ? null : (int) $world['calendar']['season'];
    }

    /** @param array<string, mixed> $world */
    public function applyForJob(array &$world, string $clubName): void
    {
        $this->ensure($world);
        if (! $this->isPlayableClub($world, $clubName)) {
            throw new \DomainException('Non-league clubs are not available as management jobs.');
        }
        if (($world['living']['job_search']['offer'] ?? null) !== null) {
            throw new \DomainException('Accept or decline the current job offer before applying elsewhere.');
        }
        if ($world['living']['manager']['club_name'] === $clubName) {
            throw new \DomainException('You already manage this club.');
        }
        $club = array_find($world['clubs'], fn (array $candidate): bool => $candidate['name'] === $clubName);
        if ($this->recentlyManagedClub($world, $clubName)
            || $this->managerHiringReputation($world) < $this->clubHiringReputationRequirement((string) $club['reputation'])) {
            $world['living']['job_search']['last_outcome'] = "{$clubName} are not interested.";

            return;
        }
        $this->createJobOffer($world, $clubName);
    }

    /** @param array<string, mixed> $world */
    private function createJobOffer(array &$world, string $clubName): void
    {
        $search = &$world['living']['job_search'];
        $search['offer_sequence'] = (int) ($search['offer_sequence'] ?? 0) + 1;
        $search['offer'] = [
            'offer_id' => 'job-'.substr(hash('sha256', $world['base_seed'].'|'.$clubName.'|'.$search['offer_sequence']), 0, 20),
            'club_name' => $clubName,
        ];
        $search['active_interview'] = null;
        $search['last_outcome'] = null;
    }

    /** @param array<string, mixed> $world */
    public function respondToJobOffer(array &$world, string $offerId, bool $accept): void
    {
        $this->ensure($world);
        $offer = $world['living']['job_search']['offer'] ?? null;
        if (! is_array($offer) || $offer['offer_id'] !== $offerId) {
            throw new \DomainException('That job offer is no longer available.');
        }
        $clubName = (string) $offer['club_name'];
        $world['living']['job_search']['offer'] = null;
        if (! $accept) {
            $world['living']['job_search']['last_outcome'] = "You declined {$clubName}'s job offer.";

            return;
        }
        if ($this->recentlyManagedClub($world, $clubName)) {
            $world['living']['job_search']['last_outcome'] = "{$clubName} are not interested.";

            return;
        }
        $this->appoint($world, $clubName, 'Accepted job offer');
        $world['living']['job_search']['last_outcome'] = "You accepted {$clubName}'s job offer.";
    }

    /** @param array<string, mixed> $world */
    public function respondToApproach(array &$world, string $approachIdentifier, bool $accept): void
    {
        $this->ensure($world);
        $approaches = &$world['living']['job_search']['approaches'];
        $index = array_find_key(
            $approaches,
            fn (array $approach): bool => ($approach['approach_id'] === $approachIdentifier
                    || $approach['club_name'] === $approachIdentifier)
                && $approach['status'] === 'pending',
        );
        $historicalApproach = array_find(
            $approaches,
            fn (array $approach): bool => $approach['approach_id'] === $approachIdentifier
                || $approach['club_name'] === $approachIdentifier,
        );
        $clubName = $index === null
            ? (string) ($historicalApproach['club_name'] ?? $approachIdentifier)
            : (string) $approaches[$index]['club_name'];
        if ($index === null && ! $accept) {
            $world['living']['job_search']['last_outcome'] = "You declined {$clubName}'s approach.";

            return;
        }
        if ($index === null) {
            throw new \DomainException('That approach is no longer available.');
        }
        if ($accept && $this->recentlyManagedClub($world, $clubName)) {
            $approaches[$index]['status'] = 'rejected';
            $world['living']['job_search']['last_outcome'] = "{$clubName} withdrew their approach because you worked there within the last two seasons.";

            return;
        }
        $approaches[$index]['status'] = $accept ? 'accepted' : 'rejected';
        $world['living']['job_search']['last_outcome'] = $accept
            ? "You accepted {$clubName}'s approach."
            : "You declined {$clubName}'s approach.";
        if ($accept) {
            $this->appoint($world, $clubName, 'Accepted unsolicited approach');
        }
    }

    /** @param array<string, mixed> $world */
    private function appoint(array &$world, string $clubName, string $reason): void
    {
        if (! $this->isPlayableClub($world, $clubName)) {
            throw new \DomainException('Non-league clubs are not available as management jobs.');
        }
        $clubKey = array_search($clubName, array_column($world['clubs'], 'name'), true);
        if ($clubKey === false) {
            throw new \DomainException('That club is no longer available.');
        }
        $world['living']['job_search']['offer'] = null;
        $financialPackage = ClubFinancialPackage::forClub($world, $clubKey);
        HumanSquad::restoreMainSquad($world, (int) $world['human_club_key']);
        $currentClub = $world['living']['manager']['club_name'];
        if (is_string($currentClub) && $currentClub !== $clubName) {
            $this->recordManagerDeparture($world, $currentClub, 'left');
        }
        foreach ($world['living']['ai_managers'] as &$aiManager) {
            if ($aiManager['club_name'] === $clubName && ($aiManager['status'] ?? 'employed') === 'employed') {
                $world['living']['unemployed_managers'][] = [
                    ...$aiManager,
                    'club_name' => null,
                    'previous_club_name' => $clubName,
                    'status' => 'unemployed',
                ];
                $aiManager['status'] = 'departed';
            }
        }
        unset($aiManager);
        $world['human_club_key'] = $clubKey;
        $world['economy']['cash_minor_units'] = $financialPackage['balance_minor_units'];
        $world['economy']['transfer_budget_minor_units'] = $financialPackage['transfer_budget_minor_units'];
        $world['economy']['base_wage_budget_minor_units'] = $financialPackage['wage_budget_minor_units'];
        $world['economy']['wage_budget_minor_units'] = $financialPackage['wage_budget_minor_units'];
        $world['economy']['overdraft_limit_minor_units'] = $financialPackage['overdraft_limit_minor_units'];
        $world['economy']['embargo'] = false;
        $world['economy']['overdraft_review'] = [
            'active' => false,
            'listed_player_count' => 0,
            'warning' => null,
        ];
        unset($world['economy']['chairman_support']);
        $world['economy']['pending_bids'] = [];
        $world['economy']['free_agent_negotiations'] = [];
        $world['economy']['incoming_offers'] = [];
        $world['economy']['budget_review'] = [
            'season' => (int) $world['calendar']['season'],
            'weekly_payroll_minor_units' => $financialPackage['weekly_payroll_minor_units'],
            'wage_overage_minor_units' => 0,
            'over_budget_weeks' => 0,
            'board_confidence_change' => 0,
            'status' => 'within-budget',
            'warning' => null,
        ];
        $world['living']['manager']['status'] = 'employed';
        $world['living']['manager']['club_name'] = $clubName;
        $this->closeUnwantedApproaches($world);
        $world['living']['manager']['employment_history'][] = [
            'club_name' => $clubName,
            'from_season' => (int) $world['calendar']['season'],
            'to_season' => null,
            'departure' => null,
        ];
        $world['living']['manager']['employment_history'] = array_slice(
            $world['living']['manager']['employment_history'],
            -50,
        );
        $world['living']['board']['dismissed'] = false;
        $world['living']['board']['confidence'] = 55;
        $world['living']['board']['warning'] = null;
        unset($world['living']['board']['performance_review'], $world['living']['board']['season_grace_through_match'], $world['living']['board']['assessment']);
        $world['living']['board']['chairman_profile'] = $world['clubs'][$clubKey]['chairman_profile']
            ?? ChairmanProfile::forClub((string) ($world['clubs'][$clubKey]['source_name'] ?? $clubName));
        $patience = max(0, min(100, (int) ($world['living']['board']['chairman_profile']['patience'] ?? 55)));
        $world['living']['board']['appointment_matches_played'] = 0;
        $world['living']['board']['appointment_grace_matches'] = $this->appointmentGraceMatches($patience);
        $appointmentContext = $this->appointmentContext($world, (int) $clubKey);
        $world['living']['board']['appointment_context'] = $appointmentContext;
        $world['living']['board']['objective'] = $appointmentContext['objective'];
        $world['living']['board']['expected_league_position'] = $appointmentContext['target_rank'];
        $world['living']['vacancies'] = array_values(array_filter(
            $world['living']['vacancies'] ?? [],
            fn (array $vacancy): bool => $vacancy['club_name'] !== $clubName,
        ));
        $world['living']['world_history'][] = [
            'season' => (int) $world['calendar']['season'], 'event' => $reason, 'club_name' => $clubName,
        ];
        $world['living']['world_history'] = array_slice($world['living']['world_history'], -200);
        $world['living']['job_search']['recovery_club_name'] = null;
        $world['living']['job_search']['appointment_announcement'] = [
            'appointment_id' => sprintf(
                'appointment-%d-%d-%d-%d',
                (int) $world['calendar']['season'],
                (int) $world['calendar']['tick'],
                $clubKey,
                count($world['living']['manager']['employment_history']),
            ),
            'club_name' => $clubName,
            'division' => $world['clubs'][$clubKey]['division'],
            'balance_minor_units' => $financialPackage['balance_minor_units'],
            'transfer_budget_minor_units' => $financialPackage['transfer_budget_minor_units'],
            'wage_budget_minor_units' => $financialPackage['wage_budget_minor_units'],
            'available_wage_budget_minor_units' => $financialPackage['available_wage_budget_minor_units'],
            'objective' => $appointmentContext['objective'],
            'objective_detail' => $appointmentContext['detail'],
            'inherited_position' => $appointmentContext['inherited_position'],
            'league_matches_remaining' => $appointmentContext['matches_remaining'],
            'season' => (int) $world['calendar']['season'],
            'tick' => (int) $world['calendar']['tick'],
            'chairman_quote' => "We believe this manager can take {$clubName} forward, and the board has provided a clear budget to do it.",
            'fan_quote' => 'A new boss means a fresh start. We want ambition, smart signings and a team we can believe in.',
        ];
        $this->ensureSeasonNarrative($world);
        $this->ensureAiManagerCoverage($world);
    }

    /** @param array<string, mixed> $world
     * @return array{season: int, club_key: int, inherited_position: int, matches_remaining: int, objective: string, detail: string, target_rank: int}
     */
    private function appointmentContext(array $world, int $clubKey): array
    {
        $division = current(array_filter(
            $world['divisions'],
            fn (array $candidate): bool => in_array($clubKey, $candidate['clubs'], true),
        ));
        $divisionName = (string) ($division['name'] ?? $world['clubs'][$clubKey]['division'] ?? '');
        $divisionSize = max(1, count($division['clubs'] ?? []));
        $rank = max(1, min($divisionSize, (int) ($world['tables'][$clubKey]['rank'] ?? $divisionSize)));
        $matchesRemaining = count(array_filter(
            $world['fixtures'],
            fn (array $fixture): bool => ($fixture['competition'] ?? null) === $divisionName
                && $fixture['home_goals'] === null
                && in_array($clubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true),
        ));
        $relegationPlaces = match ($divisionName) {
            'Euro Super League' => 0,
            'League Two' => 1,
            default => 3,
        };
        $lastSafeRank = $relegationPlaces > 0 ? max(1, $divisionSize - $relegationPlaces) : $divisionSize;
        $topHalfRank = (int) ceil($divisionSize / 2);

        if ($relegationPlaces > 0 && $rank > $lastSafeRank) {
            $objective = 'Climb out of the relegation places';
            $targetRank = $lastSafeRank;
        } elseif ($matchesRemaining <= 8) {
            $objective = 'Stabilise the club through the run-in';
            $targetRank = $rank;
        } elseif ($rank <= min(6, $divisionSize)) {
            $objective = 'Protect a top-six place';
            $targetRank = min(6, $divisionSize);
        } elseif ($rank <= $topHalfRank) {
            $objective = 'Secure a top-half finish';
            $targetRank = $topHalfRank;
        } else {
            $objective = 'Secure a stable league finish';
            $targetRank = min($lastSafeRank, $rank);
        }
        $matchWord = $matchesRemaining === 1 ? 'match' : 'matches';
        $detail = "You inherit the club in {$this->ordinal($rank)} place with {$matchesRemaining} league {$matchWord} remaining. The board will judge the recovery from that starting point.";

        return [
            'season' => (int) $world['calendar']['season'],
            'club_key' => $clubKey,
            'inherited_position' => $rank,
            'matches_remaining' => $matchesRemaining,
            'objective' => $objective,
            'detail' => $detail,
            'target_rank' => $targetRank,
        ];
    }

    private function objectiveForRank(int $rank): string
    {
        return $rank <= 6
            ? 'Challenge for honours'
            : ($rank >= 17 ? 'Avoid relegation' : 'Finish in the top half');
    }

    /** @param array<string, mixed> $world */
    private function ensureSeasonNarrative(array &$world): void
    {
        $clubKey = (int) $world['human_club_key'];
        $narrative = $world['living']['narrative'] ?? null;
        if (! is_array($narrative)
            || (int) ($narrative['season'] ?? 0) !== (int) $world['calendar']['season']
            || (int) ($narrative['club_key'] ?? -1) !== $clubKey) {
            $world['living']['narrative'] = $this->seasonNarrative->initialize($world, $clubKey);
        } elseif (is_array($narrative['current'] ?? null)) {
            // Older saves and restored post-match reports may hold a context
            // captured before the division table was fully ranked. Keep the
            // current narrative aligned with the authoritative live table.
            $currentContext = is_array($narrative['current']['context'] ?? null)
                ? $narrative['current']['context']
                : [];
            $freshContext = $this->seasonNarrative->tableContext($world, $clubKey);
            if (($freshContext['kind'] ?? null) === 'champions') {
                $freshContext['championship_clinched_now'] = (bool) ($currentContext['championship_clinched_now'] ?? false);
            }
            $world['living']['narrative']['current']['context'] = $freshContext;
        }
        $world['living']['narrative']['league_title_clinched'] ??= false;
        $world['living']['narrative']['league_title_clinched_tick'] ??= null;
        foreach ($world['living']['narrative']['expectations'] ?? [] as $index => $expectation) {
            if (($expectation['category'] ?? null) !== 'league') {
                continue;
            }
            $world['living']['narrative']['expectations'][$index] = $this->seasonNarrative->leagueExpectation(
                $world,
                $clubKey,
                isset($expectation['target_rank']) ? (int) $expectation['target_rank'] : null,
                (string) ($expectation['status'] ?? 'pending'),
            );
            break;
        }
        $appointmentContext = $world['living']['board']['appointment_context'] ?? null;
        if (is_array($appointmentContext)
            && (int) ($appointmentContext['season'] ?? 0) === (int) $world['calendar']['season']
            && (int) ($appointmentContext['club_key'] ?? -1) === $clubKey) {
            foreach ($world['living']['narrative']['expectations'] ?? [] as $index => $expectation) {
                if (($expectation['category'] ?? null) !== 'league') {
                    continue;
                }
                $world['living']['narrative']['expectations'][$index] = [
                    ...$expectation,
                    'label' => (string) $appointmentContext['objective'],
                    'detail' => (string) $appointmentContext['detail'],
                    'target_rank' => (int) $appointmentContext['target_rank'],
                ];
                break;
            }
        }
        $world['living']['narrative']['expectations'] = $this->seasonNarrative->reconcileCupHonours(
            $world, $clubKey, $world['living']['narrative']['expectations'],
        );
        $world['living']['board']['expectations'] = $world['living']['narrative']['expectations'];
        $leagueExpectation = array_find(
            $world['living']['board']['expectations'],
            fn (array $expectation): bool => ($expectation['category'] ?? null) === 'league',
        );
        if (is_array($leagueExpectation)) {
            $world['living']['board']['expected_league_position'] = (int) ($leagueExpectation['target_rank'] ?? $this->expectedRank($world, $clubKey));
            if (($world['living']['manager']['status'] ?? 'employed') === 'employed'
                && ! ($world['living']['board']['dismissed'] ?? false)
                && is_string($leagueExpectation['label'] ?? null)) {
                $world['living']['board']['objective'] = $leagueExpectation['label'];
            }
        }
    }

    private function appointmentGraceMatches(int $patience): int
    {
        return 20 + intdiv(max(0, min(100, $patience) - 50), 10);
    }

    /** @param array<string, mixed> $world */
    private function boardTargetRank(array $world, int $clubKey, string $objective): int
    {
        $leagueExpectation = array_find(
            $world['living']['board']['expectations'] ?? [],
            fn (array $expectation): bool => ($expectation['category'] ?? null) === 'league',
        );
        if (is_array($leagueExpectation) && isset($leagueExpectation['target_rank'])) {
            return (int) $leagueExpectation['target_rank'];
        }

        $division = current(array_filter(
            $world['divisions'],
            fn (array $candidate): bool => in_array($clubKey, $candidate['clubs'], true),
        ));
        if (! is_array($division)) {
            return $this->expectedRank($world, $clubKey);
        }
        $divisionSize = count($division['clubs']);
        $relegationPlaces = $division['name'] === 'League Two' ? 1 : 3;

        return match ($objective) {
            'Avoid relegation' => $divisionSize - $relegationPlaces,
            'Finish in the top half' => (int) ceil($divisionSize / 2),
            'Challenge for honours' => min(6, $divisionSize),
            default => $this->expectedRank($world, $clubKey),
        };
    }

    /** @param array<string, mixed> $world
     * @return list<array{club_name: string, from_season: int, to_season: ?int, departure: ?string}>
     */
    private function legacyEmploymentHistory(array $world): array
    {
        $history = [];
        foreach ($world['living']['manager']['history'] ?? [] as $season) {
            $history[] = [
                'club_name' => (string) $season['club_name'],
                'from_season' => (int) $season['season'],
                'to_season' => (int) $season['season'],
                'departure' => null,
            ];
        }
        $currentClub = $world['living']['manager']['club_name'] ?? null;
        if (is_string($currentClub)) {
            $history[] = [
                'club_name' => $currentClub,
                'from_season' => (int) $world['calendar']['season'],
                'to_season' => null,
                'departure' => null,
            ];
        }

        return array_slice($history, -50);
    }

    /** @param array<string, mixed> $world */
    private function recordManagerDeparture(array &$world, string $clubName, string $departure): void
    {
        $season = (int) $world['calendar']['season'];
        foreach (array_reverse(array_keys($world['living']['manager']['employment_history'])) as $index) {
            $employment = &$world['living']['manager']['employment_history'][$index];
            if ($employment['club_name'] === $clubName && $employment['to_season'] === null) {
                $employment['to_season'] = $season;
                $employment['departure'] = $departure;
                unset($employment);

                return;
            }
            unset($employment);
        }
    }

    /** @param array<string, mixed> $world */
    private function dismissHumanManager(array &$world, string $warning, string $historyEvent): void
    {
        $human = (int) $world['human_club_key'];
        HumanSquad::restoreMainSquad($world, $human);
        $clubName = (string) $world['clubs'][$human]['name'];
        $living = &$world['living'];
        $this->recordManagerDeparture($world, $clubName, 'sacked');
        $living['board']['dismissed'] = true;
        unset($living['board']['performance_review'], $living['board']['season_grace_through_match']);
        $living['board']['warning'] = $warning;
        $living['board']['dismissal_reason'] = $warning;
        $living['manager']['status'] = 'unemployed';
        $living['manager']['club_name'] = null;
        $living['manager']['last_dismissal'] = [
            'club_name' => $clubName,
            'reason' => $warning,
            'season' => (int) $world['calendar']['season'],
            'week' => (int) $world['calendar']['week'],
        ];
        if ($historyEvent === 'Dismissed after board performance review' && isset($living['board']['assessment'])) {
            $living['manager']['last_dismissal']['assessment'] = $living['board']['assessment'];
        }
        $living['world_history'][] = [
            'season' => (int) $world['calendar']['season'],
            'event' => $historyEvent,
            'club_name' => $clubName,
        ];
        $living['world_history'] = array_slice($living['world_history'], -200);

        $this->restoreDismissedClubFinances($world, $clubName);
        $replacementName = $this->appointDismissedClubReplacement($world, $clubName);
        $storyIndex = ((int) $world['calendar']['season'] + (int) $world['calendar']['tick'] + $human) % 4;
        $headlines = [
            "SACKED! {$clubName} wield the axe",
            "GAFFER GONE in {$clubName} bombshell",
            "THE END: {$clubName} dismiss their manager",
            "BOARDROOM SHOCK as {$clubName} sack the gaffer",
        ];
        $details = [
            "The board called time after its latest review. {$replacementName} has already been installed as the new manager.",
            "A dramatic boardroom decision ends the manager's reign, with {$replacementName} appointed immediately.",
            "The club moved without delay after confirming the dismissal and handed control to {$replacementName}.",
            "There was no reprieve after the final assessment. {$replacementName} now takes charge of the first team.",
        ];
        $boardQuotes = [
            'The board believes a change is necessary to restore stability and meet the standards expected of this club.',
            'This was a difficult decision, but results and confidence left us convinced that a new direction was required.',
            'We thank the manager for their work, but the club must now move forward under new leadership.',
            'Our responsibility is to protect the future of the club, and we could not allow the present run to continue.',
        ];
        $fanQuotes = [
            'The supporters wanted something to believe in. Now the new manager has to give us that quickly.',
            'It is a sad ending, but the terraces had lost faith that results were going to turn around.',
            'Nobody enjoys seeing a manager lose their job, though too many afternoons had ended in frustration.',
            'The fans will remember the good days, but football moves quickly and the club needs a response.',
        ];
        $this->recordManagerNews($world, [
            'type' => 'dismissal',
            'headline' => $headlines[$storyIndex],
            'detail' => $details[$storyIndex],
            'board_quote' => $boardQuotes[$storyIndex],
            'fan_quote' => $fanQuotes[$storyIndex],
            'club_name' => $clubName,
            'manager_name' => 'The Gaffer',
            'replacement_manager' => $replacementName,
            'dismissal_reason' => $warning,
            'player_manager' => true,
            'season' => (int) $world['calendar']['season'],
            'tick' => (int) $world['calendar']['tick'],
        ]);
        $this->ensureRecoveryVacancy($world);
    }

    /** @param array<string, mixed> $world */
    private function restoreDismissedClubFinances(array &$world, string $clubName): void
    {
        $economy = &$world['economy'];
        $human = (int) $world['human_club_key'];
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $healthyWageBudget = max(500000, intdiv($weeklyPayroll * 11, 10));
        $healthyTransferBudget = max(20000000, (int) $economy['transfer_budget_minor_units']);
        $previousCash = (int) $economy['cash_minor_units'];
        $healthyCash = max(
            $previousCash,
            $healthyTransferBudget + max(10000000, intdiv($weeklyPayroll * 13, 2)),
        );
        $economy['cash_minor_units'] = $healthyCash;
        $economy['transfer_budget_minor_units'] = $healthyTransferBudget;
        $economy['base_wage_budget_minor_units'] = $healthyWageBudget;
        $economy['wage_budget_minor_units'] = $healthyWageBudget;
        $economy['overdraft_limit_minor_units'] = ClubOverdraft::limitForClub($world, $human);
        $economy['embargo'] = false;
        $economy['overdraft_review'] = [
            'active' => false,
            'listed_player_count' => 0,
            'warning' => null,
        ];
        $economy['pending_bids'] = [];
        $economy['free_agent_negotiations'] = [];
        $economy['budget_review'] = [
            'season' => (int) $world['calendar']['season'],
            'weekly_payroll_minor_units' => $weeklyPayroll,
            'wage_overage_minor_units' => 0,
            'over_budget_weeks' => 0,
            'board_confidence_change' => 0,
            'status' => 'within-budget',
            'warning' => null,
        ];
        $economy['ledger'][] = [
            'tick' => (int) $economy['market_tick'],
            'category' => 'board-recapitalisation',
            'amount_minor_units' => $healthyCash - $previousCash,
            'balance_minor_units' => $healthyCash,
            'description' => "{$clubName} board financial reset after managerial change",
        ];
        $economy['ledger'] = array_slice($economy['ledger'], -100);
    }

    /** @param array<string, mixed> $world */
    private function appointDismissedClubReplacement(array &$world, string $clubName): string
    {
        $replacement = $this->appointAiManagerFromPool($world, $clubName);
        $replacementName = (string) $replacement['name'];
        $world['living']['ai_managers'][] = $replacement;

        return $replacementName;
    }

    /** @param array<string, mixed> $world */
    private function recentlyManagedClub(array $world, string $clubName): bool
    {
        $minimumSeason = (int) $world['calendar']['season'] - 2;

        return array_any(
            $world['living']['manager']['employment_history'] ?? [],
            fn (array $employment): bool => $employment['club_name'] === $clubName
                && (int) ($employment['to_season'] ?? $employment['from_season']) >= $minimumSeason,
        );
    }

    /** @param array<string, mixed> $world */
    private function deduplicateSameSeasonApproaches(array &$world): void
    {
        $seen = [];
        foreach ($world['living']['job_search']['approaches'] as &$approach) {
            $key = (int) ($approach['season'] ?? 0).'|'.(string) $approach['club_name'];
            if (isset($seen[$key]) && ($approach['status'] ?? 'pending') === 'pending') {
                $approach['status'] = 'rejected';
            }
            $seen[$key] = true;
        }
        unset($approach);
    }

    /** @param array<string, mixed> $world */
    private function closeUnwantedApproaches(array &$world): void
    {
        if (($world['living']['manager']['status'] ?? 'employed') !== 'employed') {
            return;
        }
        $clubName = (string) $world['living']['manager']['club_name'];
        foreach ($world['living']['job_search']['approaches'] as &$approach) {
            if (($approach['status'] ?? 'pending') === 'pending' && ($approach['club_name'] === $clubName
                    || ! $this->isApproachWorthConsidering($world, (string) $approach['club_name']))) {
                $approach['status'] = 'rejected';
            }
        }
        unset($approach);
    }

    /** @param array<string, mixed> $world */
    private function ensureApproachIds(array &$world): void
    {
        foreach ($world['living']['job_search']['approaches'] as $index => &$approach) {
            $approach['approach_id'] ??= 'approach-'.substr(hash('sha256', implode('|', [
                (string) $world['base_seed'],
                (string) ($approach['season'] ?? 0),
                (string) $approach['club_name'],
                (string) $index,
            ])), 0, 20);
        }
        unset($approach);
    }

    /** @param array<string, mixed> $world */
    private function ensureRecoveryVacancy(array &$world): void
    {
        $jobSearch = &$world['living']['job_search'];
        $jobSearch['recovery_club_name'] ??= null;
        $previousRecoveryClub = $jobSearch['recovery_club_name'];
        if (($world['living']['manager']['status'] ?? 'employed') !== 'unemployed') {
            $jobSearch['recovery_club_name'] = null;

            return;
        }
        $openVacancies = array_values(array_filter(
            $world['living']['vacancies'] ?? [],
            fn (array $vacancy): bool => ($vacancy['status'] ?? 'open') === 'open',
        ));
        $clubsByName = array_column($world['clubs'], null, 'name');
        $eligible = array_values(array_filter($openVacancies, function (array $vacancy) use ($world, $clubsByName): bool {
            $club = $clubsByName[$vacancy['club_name']] ?? null;

            return is_array($club)
                && in_array($club['division'], ['League Two', 'League One'], true)
                && $this->managerHiringReputation($world) >= $this->clubHiringReputationRequirement((string) $club['reputation'])
                && ! $this->recentlyManagedClub($world, (string) $club['name']);
        }));
        usort($eligible, function (array $left, array $right) use ($clubsByName): int {
            $divisionOrder = ['League Two' => 0, 'League One' => 1];
            $leftClub = $clubsByName[$left['club_name']];
            $rightClub = $clubsByName[$right['club_name']];

            return $divisionOrder[$leftClub['division']] <=> $divisionOrder[$rightClub['division']]
                ?: $leftClub['strength'] <=> $rightClub['strength'];
        });
        $jobSearch['recovery_club_name'] = $eligible[0]['club_name'] ?? null;
        if (is_string($jobSearch['recovery_club_name'])
            && ($previousRecoveryClub !== $jobSearch['recovery_club_name'] || $jobSearch['last_outcome'] === null)) {
            $jobSearch['last_outcome'] = "{$jobSearch['recovery_club_name']} would consider an application while their manager's office is vacant.";
        }
    }

    /** @param array<string, mixed> $world */
    private function ensureAiManagerCoverage(array &$world): void
    {
        $human = (int) $world['human_club_key'];
        $occupiedClubNames = array_column(array_filter(
            $world['living']['ai_managers'],
            fn (array $manager): bool => ($manager['status'] ?? 'employed') !== 'departed',
        ), 'club_name');
        foreach ($world['clubs'] as $club) {
            if ((int) $club['club_key'] === $human || in_array($club['name'], $occupiedClubNames, true)) {
                continue;
            }
            $world['living']['ai_managers'][] = $this->appointAiManagerFromPool(
                $world,
                (string) $club['name'],
            );
            $occupiedClubNames[] = $club['name'];
        }
    }

    /** @param array<string, mixed> $world */
    private function maybeCreateApproach(array &$world, int $season, bool $endOfSeason = false): void
    {
        $jobSearch = &$world['living']['job_search'];
        $hasPending = array_filter($jobSearch['approaches'], fn (array $approach): bool => $approach['status'] === 'pending') !== [];
        $tick = (int) $world['calendar']['tick'];
        $lastApproachTick = (int) ($jobSearch['last_approach_tick'] ?? -8);
        $human = (int) $world['human_club_key'];
        $played = (int) ($world['tables'][$human]['played'] ?? 0);
        $reputationScore = $this->managerHiringReputation($world);
        $unemployed = ($world['living']['manager']['status'] ?? 'employed') === 'unemployed';
        if (! $unemployed && ($jobSearch['not_considering_moves_season'] ?? null) === $season) {
            return;
        }
        $clubsApproachedThisSeason = array_column(array_filter(
            $jobSearch['approaches'],
            fn (array $approach): bool => (int) ($approach['season'] ?? 0) === $season,
        ), 'club_name');
        if ($hasPending || (! $unemployed && $reputationScore < 10)) {
            return;
        }
        if ($unemployed) {
            $this->ensureRecoveryVacancy($world);
        }
        $openVacancyNames = array_column(array_filter(
            $world['living']['vacancies'] ?? [],
            fn (array $vacancy): bool => ($vacancy['status'] ?? 'open') === 'open',
        ), 'club_name');
        if (! $unemployed && ($played < 8 || $tick - $lastApproachTick < 8)) {
            return;
        }
        $eligible = array_values(array_filter(
            $world['clubs'],
            fn (array $club): bool => (int) $club['club_key'] !== $human
                && $this->isPlayableClub($world, (string) $club['name'])
                && ($unemployed || $this->clubHiringReputationRequirement((string) $club['reputation']) <= $reputationScore)
                && $this->isApproachWorthConsidering($world, (string) $club['name'])
                && ! $this->recentlyManagedClub($world, (string) $club['name'])
                && ! in_array($club['name'], $clubsApproachedThisSeason, true)
                && ($openVacancyNames === [] || in_array($club['name'], $openVacancyNames, true)),
        ));
        if ($eligible === []) {
            return;
        }
        usort($eligible, fn (array $left, array $right): int => $right['strength'] <=> $left['strength'] ?: $left['name'] <=> $right['name']);
        $club = $eligible[0];
        $jobSearch['approaches'][] = [
            'approach_id' => 'approach-'.substr(hash('sha256', implode('|', [
                (string) $world['base_seed'], (string) $season,
                (string) $club['name'], (string) count($jobSearch['approaches']),
            ])), 0, 20),
            'club_name' => $club['name'], 'division' => $club['division'],
            'objective' => sprintf(
                '%s have noticed your %s reputation and want you to lead the next stage of their project.',
                $club['name'],
                strtolower((string) $world['living']['manager']['reputation']['results']),
            ),
            'club_reputation' => $club['reputation'], 'status' => 'pending',
            'season' => $season,
        ];
        $jobSearch['approaches'] = array_slice($jobSearch['approaches'], -10);
        $jobSearch['last_approach_tick'] = $tick;
    }

    /** @param array<string, mixed> $world */
    private function managerHiringReputation(array $world): int
    {
        $scores = $world['living']['manager']['reputation_scores'];

        return intdiv(
            (int) $scores['results'] * 6
            + (int) $scores['transfers'] * 2
            + (int) $scores['development']
            + (int) $scores['infrastructure'],
            10,
        );
    }

    /** @param array<string, mixed> $world */
    private function isApproachWorthConsidering(array $world, string $clubName): bool
    {
        if (($world['living']['manager']['status'] ?? 'employed') === 'unemployed') {
            return true;
        }
        $club = array_find($world['clubs'], fn (array $candidate): bool => $candidate['name'] === $clubName);
        if (! is_array($club)) {
            return false;
        }
        $reputations = array_column(ClubReputation::cases(), 'value');
        $current = ClubReputation::tryFrom((string) $world['clubs'][(int) $world['human_club_key']]['reputation']) ?? ClubReputation::Local;
        $offered = ClubReputation::tryFrom((string) $club['reputation']) ?? ClubReputation::Local;

        return array_search($offered->value, $reputations, true) <= array_search($current->value, $reputations, true);
    }

    private function clubHiringReputationRequirement(string $reputation): int
    {
        return match ($reputation) {
            'World' => 100,
            'Continental' => 50,
            'National' => 25,
            'Regional' => 10,
            default => 0,
        };
    }

    /** @param array<string, mixed> $world */
    private function isPlayableClub(array $world, string $clubName): bool
    {
        $club = array_find(
            $world['clubs'],
            fn (array $candidate): bool => (string) $candidate['name'] === $clubName,
        );

        return is_array($club)
            && in_array((string) $club['division'], array_column($world['divisions'], 'name'), true);
    }

    /** @param array<string, mixed> $world */
    private function removeNonPlayableJobOpportunities(array &$world): void
    {
        $world['living']['vacancies'] = array_values(array_filter(
            $world['living']['vacancies'],
            fn (array $vacancy): bool => $this->isPlayableClub($world, (string) $vacancy['club_name']),
        ));
        foreach ($world['living']['job_search']['approaches'] as &$approach) {
            if (($approach['status'] ?? 'pending') === 'pending'
                && ! $this->isPlayableClub($world, (string) $approach['club_name'])) {
                $approach['status'] = 'rejected';
            }
        }
        unset($approach);
        $offer = $world['living']['job_search']['offer'] ?? null;
        if (is_array($offer) && ! $this->isPlayableClub($world, (string) $offer['club_name'])) {
            $world['living']['job_search']['offer'] = null;
        }
        $interview = $world['living']['job_search']['active_interview'] ?? null;
        if (is_array($interview)
            && ! $this->isPlayableClub($world, (string) $interview['club_name'])) {
            $world['living']['job_search']['active_interview'] = null;
        }
    }

    /** @param array<string, mixed> $world */
    private function ensureYouthTrials(array &$world): void
    {
        $youth = &$world['living']['youth'];
        $youth['trialists'] = is_array($youth['trialists'] ?? null) ? array_values($youth['trialists']) : [];
        $youth['trialist_sequence'] ??= count($youth['trialists']);
        foreach ($youth['trialists'] as &$trialist) {
            $trialist['age'] = max(14, min(17, (int) ($trialist['age'] ?? 16)));
            $trialist['trial_matches_remaining'] = max(0, min(4, (int) ($trialist['trial_matches_remaining'] ?? 4)));
            $trialist['trial_matches_completed'] = max(0, (int) ($trialist['trial_matches_completed'] ?? 0));
            $trialist['review_pending'] = (bool) ($trialist['review_pending'] ?? false);
        }
        unset($trialist);
    }

    /** @param array<string, mixed> $world */
    private function intake(array &$world): void
    {
        $season = (int) $world['calendar']['season'];
        if ((int) $world['living']['youth']['last_intake_season'] === $season) {
            return;
        }
        $prospects = $season === 1
            ? [
                ['name' => 'Taylor Reed', 'position' => Position::Goalkeeper->value],
                ['name' => 'Morgan Price', 'position' => Position::CentreBack->value],
                ['name' => 'Graeme Smith', 'position' => Position::LeftBack->value, 'ability' => 22, 'potential' => 255, 'development_profile' => 'late-superstar', 'talent_tag' => 'Wunder Kid'],
                ['name' => 'Luke Campbell', 'position' => Position::Striker->value, 'ability' => 28, 'potential' => 255, 'development_profile' => 'late-superstar', 'talent_tag' => 'Wunder Kid'],
            ]
            : [
                ['name' => 'Taylor Reed', 'position' => Position::Goalkeeper->value],
                ['name' => 'Morgan Price', 'position' => Position::CentreBack->value],
                ['name' => 'Casey Hart', 'position' => Position::CentreMidfield->value],
                ['name' => 'Jordan Lane', 'position' => Position::Striker->value],
            ];
        foreach ($prospects as $index => $prospect) {
            if (count($world['living']['youth']['trialists']) >= self::TRIALIST_LIMIT) {
                break;
            }
            $rng = SeededRandom::named((int) $world['base_seed'], 'youth-'.$season.'-'.$index);
            $ability = (int) ($prospect['ability'] ?? 65 + $rng->between(0, 75));
            $age = isset($prospect['development_profile']) ? 16 : 16 + $rng->between(0, 1);
            $potential = (int) ($prospect['potential'] ?? min(255, $ability + 20 + $rng->between(0, 90)));
            $country = $this->playerCountries->generate($rng);
            $trialist = [
                'trialist_key' => 'trial-'.$season.'-'.$index,
                'name' => $season === 1 ? $prospect['name'] : $this->regeneratedPlayerName(
                    $world, $country, SeededRandom::named((int) $world['base_seed'], 'youth-name-'.$season.'-'.$index),
                ),
                'country' => $country,
                'position' => $prospect['position'], 'age' => $age, 'ability' => $ability,
                'skill' => PlayerSkill::fromRating($ability)->value, 'potential' => $potential,
                'trial_matches_remaining' => 4,
                'trial_matches_completed' => 0,
                'review_pending' => false,
            ];
            $trialist['assessment_seed'] = ($season * 31 + $index) % 255;
            $trialist['skill_variant'] = $trialist['assessment_seed'] & 15;
            $trialist['attributes'] = PlayerAttributes::compact($trialist);
            if (isset($prospect['development_profile'])) {
                $trialist['development_profile'] = $prospect['development_profile'];
            }
            if (($prospect['talent_tag'] ?? null) === 'Wunder Kid' || $potential >= 230) {
                $trialist['talent_tag'] = 'Wunder Kid';
                $trialist['development_profile'] ??= 'wunder-kid';
            }
            $world['living']['youth']['trialists'][] = $trialist;
        }
        $world['living']['youth']['last_intake_season'] = $season;
    }

    /** @param array<string, mixed> $world
     * @param  array{club_key: int, position: string, ability: int, country?: string|null}  $source
     */
    private function regenerate(array &$world, array $source, int $season, int $key): void
    {
        $ability = (int) $source['ability'];
        $random = SeededRandom::named((int) $world['base_seed'], 'regenerated-player-'.$season.'-'.$key);
        $potential = min(255, $ability + 55);
        $country = is_string($source['country'] ?? null)
            ? $source['country']
            : $this->playerCountries->generate($random);
        $name = $this->regeneratedPlayerName($world, $country, $random);
        $journeyman = $source['position'] !== Position::Goalkeeper->value
            && Journeyman::shouldEmerge($world['players'], $random->between(0, 31));
        $player = [
            'player_key' => $key, 'club_key' => $source['club_key'],
            'name' => $name,
            'source_name' => preg_replace('/^\S+\s+/u', '', $name),
            'country' => $country,
            'position' => $source['position'], 'proficiency' => 'Natural', 'preferred_foot' => 'Right',
            'age' => 16, 'ability' => $ability, 'skill' => PlayerSkill::fromRating($ability)->value,
            'potential' => $potential, 'fitness' => 230, 'form' => 128, 'confidence' => 128,
            ...($potential >= 230 ? ['talent_tag' => 'Wunder Kid', 'development_profile' => 'wunder-kid'] : []),
            'registered' => true, 'assessment_seed' => ($key + $season) % 255,
            'contract' => ['expires_tick' => ContractClock::expiryAfterYears($world, 3), 'weekly_wage_minor_units' => PlayerWage::YOUTH_WEEKLY_WAGE_MINOR_UNITS, 'promised_role' => 'Prospect', 'renewal_cooldown_until_tick' => null, 'youth_contract' => true],
            'listed' => false, 'last_transfer_tick' => null,
        ];
        if ($journeyman) {
            $player = Journeyman::apply($player, $random->between(0, 255));
            $player['contract']['promised_role'] = 'Squad player';
        }
        $player['skill_variant'] = (int) $player['assessment_seed'] & 15;
        $player['attributes'] = PlayerAttributes::compact($player);
        $world['players'][] = $player;
    }

    /** @param array<string, mixed> $world */
    private function regeneratedPlayerName(array $world, string $country, SeededRandom $random): string
    {
        $firstNames = $this->firstNamesForCountry($country);
        $surnames = array_values(array_unique(array_filter(array_map(
            function (array $player) use ($country): ?string {
                if (($player['country'] ?? null) !== $country) {
                    return null;
                }
                $surname = trim((string) ($player['source_name'] ?? ''));
                if ($surname === '') {
                    $parts = preg_split('/\s+/u', trim((string) ($player['name'] ?? '')));
                    $surname = is_array($parts) ? (string) end($parts) : '';
                }

                return preg_match("/^[\\p{L}\\p{M}'’ -]+$/u", $surname) === 1 ? $surname : null;
            }, $world['players']))));
        if ($surnames === []) {
            $surnames = $this->fallbackSurnamesForCountry($country);
        }

        $firstOffset = $random->between(0, count($firstNames) - 1);
        $surnameOffset = $random->between(0, count($surnames) - 1);
        $existingNames = array_fill_keys([
            ...array_column($world['players'], 'name'),
            ...array_column($world['living']['youth']['trialists'] ?? [], 'name'),
        ], true);
        foreach (range(0, count($firstNames) * count($surnames) - 1) as $offset) {
            $firstName = $firstNames[($firstOffset + $offset) % count($firstNames)];
            $surname = $surnames[($surnameOffset + intdiv($offset, count($firstNames))) % count($surnames)];
            $candidate = $firstName.' '.$surname;
            if (! isset($existingNames[$candidate])) {
                return $candidate;
            }
        }

        return $firstNames[$firstOffset].' '.$surnames[$surnameOffset];
    }

    /** @return list<string> */
    private function firstNamesForCountry(string $country): array
    {
        return match ($country) {
            'England', 'Scotland', 'Wales', 'Northern Ireland', 'Ireland' => ['Aaron', 'Adam', 'Ben', 'Callum', 'Daniel', 'Elliot', 'Harry', 'Jack', 'James', 'Jamie', 'Lewis', 'Luke', 'Nathan', 'Oliver', 'Ryan', 'Sam'],
            'France', 'Monaco' => ['Adrien', 'Antoine', 'Bastien', 'Clément', 'Étienne', 'Florian', 'Hugo', 'Julien', 'Lucas', 'Mathieu', 'Nicolas', 'Olivier', 'Rémi', 'Théo'],
            'Germany', 'Austria', 'Switzerland', 'Liechtenstein' => ['Andreas', 'Felix', 'Florian', 'Hannes', 'Jan', 'Jonas', 'Julian', 'Lukas', 'Manuel', 'Matthias', 'Maximilian', 'Niklas', 'Sebastian', 'Tobias'],
            'Spain', 'Andorra' => ['Alejandro', 'Álvaro', 'Carlos', 'Dani', 'Diego', 'Fernando', 'Iker', 'Javier', 'Jorge', 'Luis', 'Marcos', 'Miguel', 'Pablo', 'Sergio'],
            'Portugal', 'Brazil' => ['André', 'Bruno', 'Caio', 'Diogo', 'Eduardo', 'Fábio', 'João', 'Lucas', 'Matheus', 'Paulo', 'Pedro', 'Rafael', 'Renato', 'Tiago'],
            'Italy', 'San Marino', 'Vatican City' => ['Alessandro', 'Andrea', 'Davide', 'Federico', 'Filippo', 'Francesco', 'Giacomo', 'Lorenzo', 'Luca', 'Marco', 'Matteo', 'Niccolò', 'Riccardo', 'Simone'],
            'Netherlands', 'Belgium', 'Luxembourg' => ['Bram', 'Daan', 'Jeroen', 'Jesse', 'Joris', 'Koen', 'Lars', 'Luuk', 'Matthijs', 'Niels', 'Pieter', 'Ruben', 'Sander', 'Wout'],
            'Denmark', 'Norway', 'Sweden', 'Finland', 'Iceland' => ['Anders', 'Emil', 'Erik', 'Henrik', 'Johan', 'Kristian', 'Lars', 'Magnus', 'Mikkel', 'Nils', 'Oskar', 'Søren', 'Viktor'],
            'Poland', 'Czechia', 'Slovakia', 'Ukraine', 'Belarus' => ['Adam', 'Andriy', 'Jakub', 'Jan', 'Kamil', 'Łukasz', 'Marek', 'Mateusz', 'Michal', 'Pavel', 'Piotr', 'Tomasz', 'Viktor'],
            'Croatia', 'Serbia', 'Bosnia and Herzegovina', 'Slovenia', 'Montenegro', 'North Macedonia', 'Yugoslavia' => ['Aleksandar', 'Bojan', 'Dejan', 'Ivan', 'Josip', 'Luka', 'Marko', 'Milan', 'Nikola', 'Stefan', 'Zoran'],
            'Greece', 'Cyprus' => ['Alexandros', 'Andreas', 'Dimitris', 'Giorgos', 'Kostas', 'Manolis', 'Nikos', 'Stavros', 'Theodoros', 'Vasilis'],
            'Turkey' => ['Ali', 'Arda', 'Berk', 'Burak', 'Can', 'Emre', 'Hakan', 'Kerem', 'Mehmet', 'Mert', 'Ozan', 'Selim'],
            'Argentina', 'Uruguay', 'Chile', 'Colombia', 'Ecuador', 'Paraguay', 'Peru', 'Venezuela', 'Bolivia' => ['Agustín', 'Alejandro', 'Diego', 'Emiliano', 'Facundo', 'Federico', 'Joaquín', 'Juan', 'Lautaro', 'Martín', 'Matías', 'Nicolás', 'Santiago', 'Tomás'],
            'Japan' => ['Daichi', 'Haruto', 'Hiroki', 'Kaito', 'Kazuki', 'Kenji', 'Naoki', 'Ren', 'Riku', 'Shota', 'Takumi', 'Yuto'],
            'South Korea', 'Korea, Republic of' => ['Dong-hyun', 'Hyun-woo', 'Jae-sung', 'Ji-hoon', 'Jun-ho', 'Min-jae', 'Sang-ho', 'Seung-min', 'Tae-hyun', 'Woo-jin'],
            'Nigeria', 'Ghana', 'Cameroon', 'Senegal', 'Ivory Coast', "Côte d'Ivoire" => ['Abdoulaye', 'Chinedu', 'Emmanuel', 'Ibrahim', 'Idrissa', 'Kofi', 'Mamadou', 'Michael', 'Samuel', 'Sékou', 'Victor', 'Yaya'],
            default => ['Adrian', 'Alex', 'Daniel', 'David', 'Elias', 'Gabriel', 'Jonas', 'Leo', 'Luca', 'Marco', 'Mateo', 'Milan', 'Nico', 'Noah', 'Samuel', 'Victor'],
        };
    }

    /** @return list<string> */
    private function fallbackSurnamesForCountry(string $country): array
    {
        return match ($country) {
            'England', 'Scotland', 'Wales', 'Northern Ireland', 'Ireland' => ['Campbell', 'Davies', 'Evans', 'Kelly', 'Morgan', 'Murphy', 'Smith', 'Stewart'],
            'France', 'Monaco' => ['Bernard', 'Dubois', 'Fournier', 'Laurent', 'Lefèvre', 'Martin', 'Moreau', 'Roux'],
            'Germany', 'Austria', 'Switzerland', 'Liechtenstein' => ['Bauer', 'Fischer', 'Hoffmann', 'Klein', 'Meyer', 'Schmidt', 'Schneider', 'Weber'],
            'Spain', 'Andorra' => ['García', 'Gómez', 'López', 'Martínez', 'Navarro', 'Romero', 'Ruiz', 'Sánchez'],
            'Portugal', 'Brazil' => ['Almeida', 'Costa', 'Ferreira', 'Oliveira', 'Pereira', 'Rodrigues', 'Silva', 'Sousa'],
            'Italy', 'San Marino', 'Vatican City' => ['Bianchi', 'Colombo', 'Conti', 'Ferrari', 'Gallo', 'Ricci', 'Rossi', 'Romano'],
            'Netherlands', 'Belgium', 'Luxembourg' => ['Bakker', 'De Jong', 'De Vries', 'Janssen', 'Smit', 'Van Dijk', 'Van Leeuwen', 'Visser'],
            'Denmark', 'Norway', 'Sweden', 'Finland', 'Iceland' => ['Andersen', 'Johansen', 'Karlsson', 'Larsen', 'Nielsen', 'Olsen', 'Svensson', 'Virtanen'],
            'Poland', 'Czechia', 'Slovakia', 'Ukraine', 'Belarus' => ['Kowalski', 'Melnyk', 'Novák', 'Nowak', 'Shevchenko', 'Svoboda', 'Veselý', 'Zieliński'],
            'Croatia', 'Serbia', 'Bosnia and Herzegovina', 'Slovenia', 'Montenegro', 'North Macedonia', 'Yugoslavia' => ['Horvat', 'Jovanović', 'Kovač', 'Marković', 'Nikolić', 'Petrović', 'Popović', 'Stojanović'],
            'Greece', 'Cyprus' => ['Georgiou', 'Nikolaidis', 'Papadopoulos', 'Pappas', 'Stavrou', 'Theodorou'],
            'Turkey' => ['Aydın', 'Çelik', 'Demir', 'Kaya', 'Şahin', 'Yıldız'],
            'Argentina', 'Uruguay', 'Chile', 'Colombia', 'Ecuador', 'Paraguay', 'Peru', 'Venezuela', 'Bolivia' => ['Álvarez', 'Castro', 'Fernández', 'González', 'Martínez', 'Pérez', 'Ramírez', 'Rodríguez'],
            'Japan' => ['Hayashi', 'Ito', 'Kobayashi', 'Nakamura', 'Sato', 'Suzuki', 'Takahashi', 'Yamamoto'],
            'South Korea', 'Korea, Republic of' => ['Choi', 'Han', 'Jeong', 'Kim', 'Lee', 'Park', 'Seo', 'Yoon'],
            'Nigeria', 'Ghana', 'Cameroon', 'Senegal', 'Ivory Coast', "Côte d'Ivoire" => ['Abubakar', 'Diallo', 'Mensah', 'Ndiaye', 'Nwosu', 'Okafor', 'Touré', 'Traoré'],
            default => ['Costa', 'Diallo', 'Ivanov', 'Kim', 'Mensah', 'Müller', 'Rossi', 'Silva'],
        };
    }

    /** @param array<string, mixed> $world */
    private function progressStadium(array &$world): void
    {
        $stadium = &$world['living']['stadium'];
        if (! is_array($stadium['project'])) {
            return;
        }
        $stadium['project']['home_matches_remaining'] = max(0, (int) $stadium['project']['home_matches_remaining'] - 19);
        if ($stadium['project']['home_matches_remaining'] === 0) {
            $stadium['capacity'] = $stadium['project']['target_capacity'];
            $world['clubs'][$world['human_club_key']]['stadium_capacity'] = $stadium['capacity'];
            $stadium['project'] = null;
            $scores = &$world['living']['manager']['reputation_scores'];
            $scores['infrastructure'] = min(120, (int) $scores['infrastructure'] + 15);
            $level = $this->reputationForScore((int) $scores['infrastructure']);
            $stadium['infrastructure_reputation'] = $level;
            $world['living']['manager']['reputation']['infrastructure'] = $level;
        }
    }

    private function reputationForScore(int $score): string
    {
        return match (true) {
            $score >= 100 => 'World',
            $score >= 50 => 'Continental',
            $score >= 25 => 'National',
            $score >= 10 => 'Regional',
            default => 'Local',
        };
    }

    private function scoreForReputation(string $level): int
    {
        return match ($level) {
            'World' => 100,
            'Continental' => 50,
            'National' => 25,
            'Regional' => 10,
            default => 0,
        };
    }

    /** @param array<string, mixed> $world
     * @param  list<string>  $cupWins
     */
    private function reviewSeasonBudgets(array &$world, int $rank, string $division, array $cupWins): void
    {
        $economy = &$world['economy'];
        $human = (int) $world['human_club_key'];
        $divisionData = current(array_filter(
            $world['divisions'],
            fn (array $candidate): bool => $candidate['name'] === $division,
        ));
        $divisionSize = is_array($divisionData) ? count($divisionData['clubs']) : 16;
        $position = max(1, min($divisionSize, $rank));
        $allocation = ClubFinancialPackage::transferBudget($division, $position, $divisionSize);
        $honoursPercent = ($rank === 1 ? 15 : 0)
            + (in_array('FA Cup', $cupWins, true) ? 10 : 0)
            + (in_array('League Cup', $cupWins, true) ? 5 : 0);
        $transferBudget = $allocation + intdiv($allocation * $honoursPercent, 100);
        $allocationDecision = NewSeasonTransferAllocation::apply($world, $transferBudget);
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $headroomPercent = $rank <= 6 ? 115 : ($rank >= max(17, $divisionSize - 3) ? 90 : 105);
        $economy['wage_budget_minor_units'] = max(500000, intdiv($weeklyPayroll * $headroomPercent, 100));
        $economy['base_wage_budget_minor_units'] = $economy['wage_budget_minor_units'];
        $overage = max(0, $weeklyPayroll - (int) $economy['wage_budget_minor_units']);
        $economy['budget_review'] = [
            'season' => (int) $world['calendar']['season'] + 1,
            'transfer_allocation_funded' => true,
            'transfer_allocation_decision' => $allocationDecision['decision'],
            'proposed_transfer_budget_minor_units' => $allocationDecision['proposed_budget_minor_units'],
            'chairman_cash_input_minor_units' => $allocationDecision['chairman_cash_input_minor_units'],
            'weekly_payroll_minor_units' => $weeklyPayroll,
            'wage_overage_minor_units' => $overage,
            'over_budget_weeks' => 0,
            'board_confidence_change' => 0,
            'status' => $overage > 0 ? 'action-required' : 'within-budget',
            'warning' => $overage > 0
                ? 'The chairman expects players to be transfer listed until the wage bill is brought under control.'
                : null,
        ];
    }

    /** @param array<string, mixed> $world */
    private function dismissAiManager(array &$world, int $managerIndex, int $clubKey, int $rank, int $recentPoints): void
    {
        $manager = &$world['living']['ai_managers'][$managerIndex];
        $manager['status'] = 'dismissed';
        $clubName = (string) $world['clubs'][$clubKey]['name'];
        if (! array_any(
            $world['living']['unemployed_managers'] ?? [],
            fn (array $candidate): bool => ($candidate['manager_id'] ?? null) === ($manager['manager_id'] ?? null),
        )) {
            $world['living']['unemployed_managers'][] = [
                ...$manager,
                'club_name' => null,
                'previous_club_name' => $clubName,
                'status' => 'unemployed',
            ];
        }
        $event = [
            'type' => 'dismissal',
            'headline' => "AXED! {$clubName} sack {$manager['name']}",
            'detail' => "The board acted with the club {$this->ordinal($rank)} and only {$recentPoints} points from the last five matches. The manager's office is now vacant.",
            'club_name' => $clubName,
            'manager_name' => (string) $manager['name'],
            'season' => (int) $world['calendar']['season'],
            'tick' => (int) $world['calendar']['tick'],
        ];
        $world['living']['vacancies'][] = [
            'club_key' => $clubKey,
            'club_name' => $clubName,
            'manager_index' => $managerIndex,
            'dismissed_manager' => (string) $manager['name'],
            'age' => 0,
            'status' => 'open',
        ];
        $world['living']['vacancies'] = array_slice($world['living']['vacancies'], -20);
        $this->recordManagerNews($world, $event);
        unset($manager);
    }

    /** @param array<string, mixed> $world */
    private function progressVacancies(array &$world): void
    {
        foreach ($world['living']['vacancies'] as &$vacancy) {
            if (($vacancy['status'] ?? 'open') !== 'open') {
                continue;
            }
            if (($world['living']['manager']['status'] ?? 'employed') === 'unemployed'
                && ($world['living']['job_search']['recovery_club_name'] ?? null) === $vacancy['club_name']) {
                continue;
            }
            $vacancy['age'] = (int) ($vacancy['age'] ?? 0) + 1;
            if ((int) $vacancy['age'] < 3) {
                continue;
            }

            $managerIndex = (int) $vacancy['manager_index'];
            $clubName = (string) $vacancy['club_name'];
            $appointment = $this->appointAiManagerFromPool($world, $clubName);
            $world['living']['ai_managers'][$managerIndex] = $appointment;
            $newManager = (string) $appointment['name'];
            $vacancy['status'] = 'filled';
            $this->recordManagerNews($world, [
                'type' => 'appointment',
                'headline' => "NEW BOSS! {$newManager} gets {$clubName} job",
                'detail' => 'The new manager has signed terms and takes charge immediately.',
                'club_name' => $clubName,
                'manager_name' => $newManager,
                'season' => (int) $world['calendar']['season'],
                'tick' => (int) $world['calendar']['tick'],
            ]);
        }
        unset($vacancy);
        $world['living']['vacancies'] = array_values(array_filter(
            $world['living']['vacancies'],
            fn (array $vacancy): bool => ($vacancy['status'] ?? 'open') === 'open',
        ));
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $event
     */
    private function recordManagerNews(array &$world, array $event): void
    {
        $world['living']['manager_news'][] = $event;
        $world['living']['manager_news'] = array_slice($world['living']['manager_news'], -20);
        $world['living']['world_history'][] = [
            'season' => $event['season'],
            'event' => $event['headline'],
            'club_name' => $event['club_name'],
        ];
        $world['living']['world_history'] = array_slice($world['living']['world_history'], -200);
    }

    private function ordinal(int $number): string
    {
        $suffix = match (true) {
            $number % 100 >= 11 && $number % 100 <= 13 => 'th',
            $number % 10 === 1 => 'st',
            $number % 10 === 2 => 'nd',
            $number % 10 === 3 => 'rd',
            default => 'th',
        };

        return $number.$suffix;
    }

    /** @param array<string, mixed> $world */
    private function ensureUnemployedManagerPool(array &$world): void
    {
        $world['living']['unemployed_managers'] = is_array($world['living']['unemployed_managers'] ?? null)
            ? array_values($world['living']['unemployed_managers'])
            : [];
        $world['living']['manager_sequence'] ??= count($world['living']['ai_managers']);
        $reputations = [
            ClubReputation::Minnow->value,
            ClubReputation::Obscure->value,
            ClubReputation::Local->value,
            ClubReputation::Regional->value,
            ClubReputation::National->value,
            ClubReputation::Continental->value,
            ClubReputation::World->value,
        ];
        while (count($world['living']['unemployed_managers']) < 21) {
            $sequence = (int) $world['living']['manager_sequence'];
            $world['living']['unemployed_managers'][] = ManagerProfile::unemployed(
                $sequence,
                (int) $world['base_seed'],
                $reputations[$sequence % count($reputations)],
                $this->managerCountryForSequence($world, $sequence),
            );
            $world['living']['manager_sequence'] = $sequence + 1;
        }
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    private function appointAiManagerFromPool(array &$world, string $clubName): array
    {
        $this->ensureUnemployedManagerPool($world);
        $club = array_find(
            $world['clubs'],
            fn (array $candidate): bool => $candidate['name'] === $clubName,
        );
        $reputation = (string) ($club['reputation'] ?? ClubReputation::Regional->value);
        $country = (string) ($club['country'] ?? 'England');
        $targetAbility = ManagerProfile::targetAbility($reputation);
        $candidates = $world['living']['unemployed_managers'];
        usort($candidates, fn (array $left, array $right): int => ((($left['previous_club_name'] ?? null) === $clubName) <=> (($right['previous_club_name'] ?? null) === $clubName))
            ?: abs((int) $left['ability'] - $targetAbility) <=> abs((int) $right['ability'] - $targetAbility)
            ?: ((string) ($left['country'] ?? 'England') !== $country) <=> ((string) ($right['country'] ?? 'England') !== $country)
            ?: (string) $left['name'] <=> (string) $right['name']
        );
        $appointment = $candidates[0];
        $managerId = (string) $appointment['manager_id'];
        $world['living']['unemployed_managers'] = array_values(array_filter(
            $world['living']['unemployed_managers'],
            fn (array $candidate): bool => (string) $candidate['manager_id'] !== $managerId,
        ));

        return [
            ...$appointment,
            'club_name' => $clubName,
            'previous_club_name' => $appointment['previous_club_name'] ?? null,
            'status' => 'employed',
            'confidence' => 62,
            'poor_run' => 0,
            'assessments' => 0,
        ];
    }

    /** @param array<string, mixed> $world */
    private function managerCountryForSequence(array $world, int $sequence): string
    {
        $countries = array_values(array_unique(array_filter(
            array_map(
                fn (array $club): string => (string) ($club['country'] ?? ''),
                $world['clubs'],
            ),
        )));
        sort($countries);

        return $countries === [] ? 'England' : $countries[$sequence % count($countries)];
    }

    /** @param array<string, mixed> $world */
    private function moveAiManagers(array &$world, int $season): void
    {
        $managers = &$world['living']['ai_managers'];
        if (count($managers) < 2) {
            return;
        }
        $first = $managers[$season % count($managers)]['club_name'];
        $secondIndex = ($season + 1) % count($managers);
        $managers[$season % count($managers)]['club_name'] = $managers[$secondIndex]['club_name'];
        $managers[$secondIndex]['club_name'] = $first;
    }

    /** @param array<string, mixed> $world */
    private function nextPlayerKey(array $world): int
    {
        $keys = array_column($world['players'], 'player_key');

        return ($keys === [] ? -1 : max($keys)) + 1;
    }
}
