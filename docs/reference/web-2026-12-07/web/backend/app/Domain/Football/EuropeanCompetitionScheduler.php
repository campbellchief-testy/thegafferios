<?php

namespace App\Domain\Football;

final class EuropeanCompetitionScheduler
{
    public const EuropeanCup = 'European Cup';

    public const CupWinnersCup = "Cup Winners' Cup";

    public const UefaCup = 'UEFA Cup';

    private const KNOCKOUT_DATES = [
        1 => ['09-02', '09-09'],
        2 => ['10-07', '10-14'],
        3 => ['11-04', '11-11'],
        4 => ['12-02', '12-09'],
        5 => ['01-13', '01-27'],
    ];

    private const EUROPEAN_CUP_GROUP_DATES = ['11-04', '11-18', '12-02', '12-16', '01-13', '01-27'];

    private const EARLY_FINAL_DATE = '01-27';

    private const EUROPEAN_CUP_FINAL_DATE = '03-13';

    /** @param array<string, mixed> $world */
    public function initialize(array &$world): void
    {
        if (isset($world['european_competitions'])) {
            foreach (array_keys($world['european_competitions']) as $competition) {
                $world['european_competitions'][$competition]['reserved_dates'] = $this->reservedDates($world, (string) $competition);
                $this->repairActiveFixtureDates($world, (string) $competition);
            }

            return;
        }
        $entrants = $world['next_european_entrants'] ?? $this->qualificationFields($world);
        $world['european_competitions'] = [];
        foreach ([self::EuropeanCup, self::CupWinnersCup, self::UefaCup] as $competition) {
            $world['european_competitions'][$competition] = [
                'entrants' => $entrants[$competition], 'holder' => null, 'winner' => null,
                'stage' => 'round-1', 'round' => 1, 'fixture_indexes' => [], 'ties' => [], 'groups' => [], 'completed_stages' => [],
                'reserved_dates' => $this->reservedDates($world, $competition),
            ];
            $this->scheduleTwoLegRound($world, $competition, $entrants[$competition], 1);
        }
        unset($world['next_european_entrants']);
    }

    /** @param array<string, mixed> $world
     * @return array<string, list<int>>
     */
    public function qualificationFields(array $world, ?int $season = null): array
    {
        $season ??= (int) ($world['calendar']['season'] ?? 1);
        $euroLeague = $this->orderedDivision($world, 'Euro Super League');
        $premierLeague = $this->orderedDivision($world, 'Premier League');
        $used = [];
        $holders = [];
        foreach (($world['european_competitions'] ?? []) as $competition => $state) {
            if (is_int($state['winner'] ?? null)) {
                $holders[(string) $competition] = (int) $state['winner'];
            }
        }
        $fields = [];
        $fields[self::EuropeanCup] = $this->unique([$holders[self::EuropeanCup] ?? null, ...array_slice($euroLeague, 0, 4)], $used);
        array_push($fields[self::EuropeanCup], ...$this->unique([$this->domesticQualifier($premierLeague[0] ?? null, $premierLeague, $used)], $used));
        $fields[self::CupWinnersCup] = $this->unique([$holders[self::CupWinnersCup] ?? null, ...array_slice($euroLeague, 4, 4)], $used);
        array_push($fields[self::CupWinnersCup], ...$this->unique([$this->domesticQualifier($world['cups']['FA Cup']['winner'] ?? null, $premierLeague, $used)], $used));
        $fields[self::UefaCup] = $this->unique([$holders[self::UefaCup] ?? null, ...array_slice($euroLeague, 8, 8)], $used);
        array_push($fields[self::UefaCup], ...$this->unique([$this->domesticQualifier($premierLeague[1] ?? null, $premierLeague, $used)], $used));
        array_push($fields[self::UefaCup], ...$this->unique([$this->domesticQualifier($world['cups']['League Cup']['winner'] ?? null, $premierLeague, $used)], $used));
        $europeanPool = array_map(
            fn (array $club): int => (int) $club['club_key'],
            array_values(array_filter(
                $world['clubs'],
                fn (array $club): bool => ($club['division'] ?? null) === 'European non-league' && ! isset($used[(int) $club['club_key']]),
            )),
        );
        $europeanPool = $this->seededOrder($europeanPool, (int) $world['base_seed'], 'qualification-season-'.$season);
        $this->fillField($europeanPool, $fields[self::EuropeanCup], $used);
        $this->fillField($europeanPool, $fields[self::CupWinnersCup], $used);
        $this->fillField($europeanPool, $fields[self::UefaCup], $used);

        return $fields;
    }

    /** @param array<string, mixed> $world */
    public function prepareNextSeason(array &$world): void
    {
        $world['next_european_entrants'] = $this->qualificationFields($world, (int) $world['calendar']['season'] + 1);
    }

    /** @param array<string, mixed> $world */
    public function advanceCompletedStages(array &$world): void
    {
        $this->initialize($world);
        foreach (array_keys($world['european_competitions']) as $competitionKey) {
            $competition = (string) $competitionKey;
            $state = $world['european_competitions'][$competition];
            if (($state['winner'] ?? null) !== null || $state['fixture_indexes'] === []) {
                continue;
            }
            if (array_any($state['fixture_indexes'], fn (int $index): bool => $world['fixtures'][$index]['home_goals'] === null)) {
                continue;
            }
            if ($state['stage'] === 'group-phase') {
                $this->completeGroups($world, $competition);

                continue;
            }
            if ($state['stage'] === 'final') {
                $fixture = $world['fixtures'][$state['fixture_indexes'][0]];
                $world['european_competitions'][$competition]['winner'] = (int) $fixture['winner_club_key'];
                $world['european_competitions'][$competition]['fixture_indexes'] = [];

                continue;
            }
            $winners = $this->resolveTies($world, $competition);
            $world['european_competitions'][$competition]['completed_stages'][] = [
                'stage' => $state['stage'],
                'round' => $state['round'],
                'fixture_indexes' => $state['fixture_indexes'],
                'ties' => $world['european_competitions'][$competition]['ties'],
            ];
            $round = (int) $state['round'];
            if ($competition === self::EuropeanCup && $round === 2) {
                $this->scheduleGroups($world, $winners);
            } elseif ($competition === self::CupWinnersCup && $round === 4) {
                $this->scheduleNeutralFinal($world, $competition, $winners, 5, self::EARLY_FINAL_DATE);
            } elseif ($competition === self::UefaCup && $round === 5) {
                $world['european_competitions'][$competition]['winner'] = $winners[0];
                $world['european_competitions'][$competition]['fixture_indexes'] = [];
            } else {
                $this->scheduleTwoLegRound($world, $competition, $winners, $round + 1);
                $world['european_competitions'][$competition]['stage'] = 'round-'.($round + 1);
                $world['european_competitions'][$competition]['round'] = $round + 1;
            }
        }
    }

    /** @param array<string, mixed> $fixture */
    public function isEuropeanFixture(array $fixture): bool
    {
        return in_array($fixture['competition'] ?? null, [self::EuropeanCup, self::CupWinnersCup, self::UefaCup], true);
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $fixture
     * @return null|array{first_leg_home: int, first_leg_away: int}
     */
    public function decidingLegContext(array $world, array $fixture): ?array
    {
        if (($fixture['leg'] ?? null) !== 2 || ! isset($fixture['european_tie_key'])) {
            return null;
        }
        $firstLeg = array_find($world['fixtures'], fn (array $candidate): bool => ($candidate['european_tie_key'] ?? null) === $fixture['european_tie_key'] && ($candidate['leg'] ?? null) === 1);
        if (! is_array($firstLeg) || $firstLeg['home_goals'] === null) {
            return null;
        }

        return ['first_leg_home' => (int) $firstLeg['home_goals'], 'first_leg_away' => (int) $firstLeg['away_goals']];
    }

    /** @param array<string, mixed> $world
     * @param  list<int>  $participants
     */
    private function scheduleTwoLegRound(array &$world, string $competition, array $participants, int $round): void
    {
        $season = (int) ($world['calendar']['season'] ?? 1);
        $participants = $this->seededOrder($participants, (int) $world['base_seed'], 'season-'.$season.'-'.$competition.'-'.$round);
        [$firstLegDate, $secondLegDate] = $this->roundDates($world, $competition, $round);
        $fixtureIndexes = [];
        $ties = [];
        for ($index = 0; $index < count($participants); $index += 2) {
            $teamA = $participants[$index];
            $teamB = $participants[$index + 1];
            $tieKey = mb_strtolower(str_replace([' ', "'"], ['-', ''], $competition)).'-'.$round.'-'.intdiv($index, 2);
            $firstLegIndex = count($world['fixtures']);
            $world['fixtures'][] = $this->fixture($competition, $round, $firstLegDate, $teamA, $teamB, $tieKey, 1);
            $secondLegIndex = count($world['fixtures']);
            $world['fixtures'][] = $this->fixture($competition, $round, $secondLegDate, $teamB, $teamA, $tieKey, 2);
            array_push($fixtureIndexes, $firstLegIndex, $secondLegIndex);
            $ties[] = ['tie_key' => $tieKey, 'team_a' => $teamA, 'team_b' => $teamB, 'first_leg_fixture_index' => $firstLegIndex, 'second_leg_fixture_index' => $secondLegIndex, 'winner_club_key' => null, 'resolved_by' => null];
        }
        $world['european_competitions'][$competition]['fixture_indexes'] = $fixtureIndexes;
        $world['european_competitions'][$competition]['ties'] = $ties;
    }

    /** @param array<string, mixed> $world
     * @return list<int>
     */
    private function resolveTies(array &$world, string $competition): array
    {
        $winners = [];
        foreach ($world['european_competitions'][$competition]['ties'] as $tieIndex => $tie) {
            $first = $world['fixtures'][$tie['first_leg_fixture_index']];
            $second = &$world['fixtures'][$tie['second_leg_fixture_index']];
            $teamA = (int) $tie['team_a'];
            $teamB = (int) $tie['team_b'];
            $aggregateA = (int) $first['home_goals'] + (int) $second['away_goals'];
            $aggregateB = (int) $first['away_goals'] + (int) $second['home_goals'];
            if ($aggregateA !== $aggregateB) {
                $winner = $aggregateA > $aggregateB ? $teamA : $teamB;
                $resolvedBy = 'aggregate';
            } elseif ((int) $second['away_goals'] !== (int) $first['away_goals']) {
                $winner = (int) $second['away_goals'] > (int) $first['away_goals'] ? $teamA : $teamB;
                $resolvedBy = 'away-goals';
            } else {
                $winner = is_int($second['winner_club_key'] ?? null)
                    ? (int) $second['winner_club_key']
                    : (SeededRandom::named((int) $world['base_seed'], 'european-shootout-'.$tie['tie_key'])->between(0, 1) === 0 ? $teamA : $teamB);
                $resolvedBy = 'penalties';
                $second['penalty_winner_club_key'] = $winner;
            }
            $second['winner_club_key'] = $winner;
            $second['aggregate'] = ['team_a' => $aggregateA, 'team_b' => $aggregateB];
            $world['european_competitions'][$competition]['ties'][$tieIndex]['winner_club_key'] = $winner;
            $world['european_competitions'][$competition]['ties'][$tieIndex]['resolved_by'] = $resolvedBy;
            $second['resolved_by'] = $resolvedBy;
            $winners[] = $winner;
            unset($second);
        }

        return $winners;
    }

    /** @param array<string, mixed> $world
     * @param  list<int>  $clubs
     */
    private function scheduleGroups(array &$world, array $clubs): void
    {
        $groups = [array_slice($clubs, 0, 4), array_slice($clubs, 4, 4)];
        $dates = array_map(fn (string $monthDay): string => $this->seasonDate($world, $monthDay), self::EUROPEAN_CUP_GROUP_DATES);
        $fixtureIndexes = [];
        $groupStates = [];
        foreach ($groups as $groupIndex => $teams) {
            $rotation = $teams;
            $groupFixtures = [];
            for ($matchday = 0; $matchday < 3; $matchday++) {
                for ($match = 0; $match < 2; $match++) {
                    $home = $rotation[$match];
                    $away = $rotation[3 - $match];
                    foreach ([$matchday, $matchday + 3] as $dateIndex) {
                        $fixtureIndex = count($world['fixtures']);
                        $reverse = $dateIndex >= 3;
                        $world['fixtures'][] = ['competition' => self::EuropeanCup, 'round' => 3, 'date' => $dates[$dateIndex], 'home_club_key' => $reverse ? $away : $home, 'away_club_key' => $reverse ? $home : $away, 'home_goals' => null, 'away_goals' => null, 'knockout' => false, 'is_final' => false, 'european_group' => $groupIndex + 1, 'group_matchday' => $dateIndex + 1];
                        $fixtureIndexes[] = $fixtureIndex;
                        $groupFixtures[] = $fixtureIndex;
                    }
                }
                $rotation = [$rotation[0], $rotation[3], $rotation[1], $rotation[2]];
            }
            $groupStates[] = ['name' => chr(65 + $groupIndex), 'clubs' => $teams, 'fixture_indexes' => $groupFixtures, 'table' => []];
        }
        $world['european_competitions'][self::EuropeanCup]['stage'] = 'group-phase';
        $world['european_competitions'][self::EuropeanCup]['round'] = 3;
        $world['european_competitions'][self::EuropeanCup]['fixture_indexes'] = $fixtureIndexes;
        $world['european_competitions'][self::EuropeanCup]['groups'] = $groupStates;
        $world['european_competitions'][self::EuropeanCup]['ties'] = [];
    }

    /** @param array<string, mixed> $world */
    private function completeGroups(array &$world, string $competition): void
    {
        $winners = [];
        foreach ($world['european_competitions'][$competition]['groups'] as $groupIndex => $group) {
            $table = $this->emptyGroupTable($group['clubs']);
            foreach ($group['fixture_indexes'] as $fixtureIndex) {
                $fixture = $world['fixtures'][$fixtureIndex];
                $home = (int) $fixture['home_club_key'];
                $away = (int) $fixture['away_club_key'];
                $homeGoals = (int) $fixture['home_goals'];
                $awayGoals = (int) $fixture['away_goals'];
                $table[$home] = $this->groupResult($table[$home], $homeGoals, $awayGoals);
                $table[$away] = $this->groupResult($table[$away], $awayGoals, $homeGoals);
            }
            $clubs = $group['clubs'];
            usort($clubs, fn (int $left, int $right): int => [$table[$right]['points'], $table[$right]['goals_for'] - $table[$right]['goals_against'], $table[$right]['goals_for']] <=> [$table[$left]['points'], $table[$left]['goals_for'] - $table[$left]['goals_against'], $table[$left]['goals_for']]);
            $world['european_competitions'][$competition]['groups'][$groupIndex]['table'] = array_map(fn (int $club): array => ['club_key' => $club, ...$table[$club]], $clubs);
            $winners[] = $clubs[0];
        }
        $world['european_competitions'][$competition]['completed_stages'][] = [
            'stage' => 'group-phase',
            'round' => 3,
            'fixture_indexes' => $world['european_competitions'][$competition]['fixture_indexes'],
            'groups' => $world['european_competitions'][$competition]['groups'],
        ];
        $this->scheduleNeutralFinal($world, $competition, $winners, 4, self::EUROPEAN_CUP_FINAL_DATE);
    }

    /** @param list<int> $clubs
     * @return array<int, array{played: int, won: int, drawn: int, lost: int, goals_for: int, goals_against: int, points: int}>
     */
    private function emptyGroupTable(array $clubs): array
    {
        $table = [];
        foreach ($clubs as $club) {
            $table[$club] = ['played' => 0, 'won' => 0, 'drawn' => 0, 'lost' => 0, 'goals_for' => 0, 'goals_against' => 0, 'points' => 0];
        }

        return $table;
    }

    /** @param array{played: int, won: int, drawn: int, lost: int, goals_for: int, goals_against: int, points: int} $row
     * @return array{played: int, won: int, drawn: int, lost: int, goals_for: int, goals_against: int, points: int}
     */
    private function groupResult(array $row, int $for, int $against): array
    {
        $row['played']++;
        $row['goals_for'] += $for;
        $row['goals_against'] += $against;
        if ($for > $against) {
            $row['won']++;
            $row['points'] += 3;
        } elseif ($for === $against) {
            $row['drawn']++;
            $row['points']++;
        } else {
            $row['lost']++;
        }

        return $row;
    }

    /** @param array<string, mixed> $world
     * @param  list<int>  $clubs
     */
    private function scheduleNeutralFinal(array &$world, string $competition, array $clubs, int $round, string $monthDay): void
    {
        $date = $this->seasonDate($world, $monthDay);
        $fixtureIndex = count($world['fixtures']);
        $world['fixtures'][] = ['competition' => $competition, 'round' => $round, 'date' => $date, 'home_club_key' => $clubs[0], 'away_club_key' => $clubs[1], 'home_goals' => null, 'away_goals' => null, 'winner_club_key' => null, 'knockout' => true, 'is_final' => true, 'neutral_venue' => true];
        $world['european_competitions'][$competition]['stage'] = 'final';
        $world['european_competitions'][$competition]['round'] = $round;
        $world['european_competitions'][$competition]['fixture_indexes'] = [$fixtureIndex];
    }

    /** @return array<string, mixed> */
    private function fixture(string $competition, int $round, string $date, int $home, int $away, string $tieKey, int $leg): array
    {
        return ['competition' => $competition, 'round' => $round, 'date' => $date, 'home_club_key' => $home, 'away_club_key' => $away, 'home_goals' => null, 'away_goals' => null, 'winner_club_key' => null, 'knockout' => false, 'is_final' => $competition === self::UefaCup && $round === 5 && $leg === 2, 'european_tie_key' => $tieKey, 'leg' => $leg, 'deciding_leg' => $leg === 2];
    }

    /** @param array<string, mixed> $world
     * @return array{string, string}
     */
    private function roundDates(array $world, string $competition, int $round): array
    {
        $dates = self::KNOCKOUT_DATES[$round] ?? throw new \DomainException("Unsupported {$competition} round.");

        return array_map(fn (string $monthDay): string => $this->seasonDate($world, $monthDay), $dates);
    }

    /** @param array<string, mixed> $world
     * @return list<array{stage: string, round: int, leg: int|null, date: string}>
     */
    private function reservedDates(array $world, string $competition): array
    {
        $dates = [];
        $lastKnockoutRound = $competition === self::EuropeanCup ? 2 : ($competition === self::CupWinnersCup ? 4 : 5);
        for ($round = 1; $round <= $lastKnockoutRound; $round++) {
            foreach ($this->roundDates($world, $competition, $round) as $leg => $date) {
                $dates[] = ['stage' => 'round-'.$round, 'round' => $round, 'leg' => $leg + 1, 'date' => $date];
            }
        }
        if ($competition === self::EuropeanCup) {
            foreach (self::EUROPEAN_CUP_GROUP_DATES as $matchday => $monthDay) {
                $dates[] = ['stage' => 'group-phase', 'round' => 3, 'leg' => null, 'date' => $this->seasonDate($world, $monthDay)];
            }
            $dates[] = ['stage' => 'final', 'round' => 4, 'leg' => null, 'date' => $this->seasonDate($world, self::EUROPEAN_CUP_FINAL_DATE)];
        } elseif ($competition === self::CupWinnersCup) {
            $dates[] = ['stage' => 'final', 'round' => 5, 'leg' => null, 'date' => $this->seasonDate($world, self::EARLY_FINAL_DATE)];
        }

        return $dates;
    }

    /** @param array<string, mixed> $world */
    private function seasonDate(array $world, string $monthDay): string
    {
        $season = (int) ($world['calendar']['season'] ?? 1);
        $year = (int) substr($monthDay, 0, 2) < 7 ? 2026 + $season : 2025 + $season;

        return $year.'-'.$monthDay;
    }

    /** @param array<string, mixed> $world */
    private function repairActiveFixtureDates(array &$world, string $competition): void
    {
        $state = $world['european_competitions'][$competition];
        foreach ($state['fixture_indexes'] ?? [] as $fixtureIndex) {
            if (($world['fixtures'][$fixtureIndex]['home_goals'] ?? null) !== null) {
                continue;
            }
            $fixture = &$world['fixtures'][$fixtureIndex];
            if (($state['stage'] ?? null) === 'group-phase') {
                $matchday = max(1, (int) ($fixture['group_matchday'] ?? 1));
                $fixture['date'] = $this->seasonDate($world, self::EUROPEAN_CUP_GROUP_DATES[$matchday - 1]);
            } elseif (($state['stage'] ?? null) === 'final' && $competition !== self::UefaCup) {
                $fixture['date'] = $this->seasonDate(
                    $world,
                    $competition === self::EuropeanCup ? self::EUROPEAN_CUP_FINAL_DATE : self::EARLY_FINAL_DATE,
                );
            } else {
                $roundDates = $this->roundDates($world, $competition, (int) ($fixture['round'] ?? 1));
                $fixture['date'] = $roundDates[max(0, (int) ($fixture['leg'] ?? 1) - 1)];
            }
            unset($fixture);
        }
    }

    /** @param array<string, mixed> $world
     * @return list<int>
     */
    private function orderedDivision(array $world, string $name): array
    {
        $division = array_find($world['divisions'], fn (array $candidate): bool => $candidate['name'] === $name);

        return is_array($division) ? LeagueTableRanking::orderedClubKeys($division['clubs'], $world['tables']) : [];
    }

    /** @param list<int|null> $candidates
     * @param  array<int, true>  $used
     * @return list<int>
     */
    private function unique(array $candidates, array &$used): array
    {
        $field = [];
        foreach ($candidates as $candidate) {
            if (! is_int($candidate) || isset($used[$candidate])) {
                continue;
            }
            $field[] = $candidate;
            $used[$candidate] = true;
        }

        return $field;
    }

    /** @param list<int> $premierLeague
     * @param  array<int, true>  $used
     */
    private function domesticQualifier(?int $preferred, array $premierLeague, array $used): ?int
    {
        if ($preferred !== null && ! isset($used[$preferred])) {
            return $preferred;
        }

        return array_find($premierLeague, fn (int $club): bool => ! isset($used[$club]));
    }

    /** @param list<int> $europeanPool
     * @param  list<int>  $field
     * @param  array<int, true>  $used
     */
    private function fillField(array &$europeanPool, array &$field, array &$used): void
    {
        while (count($field) < 32 && $europeanPool !== []) {
            $clubKey = array_shift($europeanPool);
            if (isset($used[$clubKey])) {
                continue;
            }
            $field[] = $clubKey;
            $used[$clubKey] = true;
        }
        if (count($field) !== 32) {
            throw new \DomainException('There are not enough distinct clubs to populate the European competitions.');
        }
    }

    /** @param list<int> $participants
     * @return list<int>
     */
    private function seededOrder(array $participants, int $baseSeed, string $stream): array
    {
        $random = SeededRandom::named($baseSeed, 'european-draw-'.$stream);
        for ($index = count($participants) - 1; $index > 0; $index--) {
            $swap = $random->between(0, $index);
            [$participants[$index], $participants[$swap]] = [$participants[$swap], $participants[$index]];
        }

        return array_values($participants);
    }
}
