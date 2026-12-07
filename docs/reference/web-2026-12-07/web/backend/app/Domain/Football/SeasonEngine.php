<?php

namespace App\Domain\Football;

final class SeasonEngine
{
    public function __construct(
        private readonly MatchEngine $matches,
        private readonly CupScheduler $cups,
        private readonly EuropeanCompetitionScheduler $europe,
        private readonly SquadConfidence $confidence,
        private readonly ClubRecords $records,
        private readonly InternationalDuty $internationalDuty,
        private readonly SeasonMovement $movement,
    ) {}

    /**
     * @param  array<string, mixed>  $world
     * @return array<string, mixed>
     */
    public function complete(array $world): array
    {
        if (($world['calendar']['stage'] ?? null) === 'season-complete-v2') {
            return $world;
        }
        $world['match_reports'] ??= [];
        $world['season_statistics'] ??= ['clubs' => [], 'players' => []];
        $this->cups->ensureInitialDraws($world);
        $this->europe->initialize($world);
        foreach ($world['fixtures'] as $fixtureIndex => $fixture) {
            if ($fixture['home_goals'] !== null) {
                continue;
            }
            $world['active_fixture_index'] = $fixtureIndex;
            $seed = SeededRandom::named((int) $world['base_seed'], 'league-'.$fixtureIndex)->state();
            $result = $this->matches->play(
                $world,
                (int) $fixture['home_club_key'],
                (int) $fixture['away_club_key'],
                $this->selection($world, (int) $fixture['home_club_key']),
                $this->selection($world, (int) $fixture['away_club_key']),
                $seed,
                (bool) ($fixture['knockout'] ?? false),
            );
            $world['fixtures'][$fixtureIndex]['home_goals'] = $result['home_goals'];
            $world['fixtures'][$fixtureIndex]['away_goals'] = $result['away_goals'];
            $world['fixtures'][$fixtureIndex]['winner_club_key'] = $this->winner($fixture, $result);
            $this->recordMatch($world, $fixtureIndex, $result, false);
            unset($world['active_fixture_index']);
        }
        $this->rankTables($world);
        foreach ($world['divisions'] as $division) {
            $winner = LeagueTableRanking::orderedClubKeys($division['clubs'], $world['tables'])[0];
            $this->records->recordLeagueWinner($world, (string) $division['name'], $winner);
        }
        while (array_any($world['cups'], fn (array $cup): bool => $cup['winner'] === null)) {
            $this->cups->advanceCompletedRounds($world);
            foreach ($world['fixtures'] as $fixtureIndex => $fixture) {
                if ($fixture['home_goals'] !== null || ! ($fixture['knockout'] ?? false)) {
                    continue;
                }
                $home = (int) $fixture['home_club_key'];
                $away = (int) $fixture['away_club_key'];
                $world['active_fixture_index'] = $fixtureIndex;
                $result = $this->matches->play(
                    $world,
                    $home,
                    $away,
                    $this->selection($world, $home),
                    $this->selection($world, $away),
                    SeededRandom::named((int) $world['base_seed'], $fixture['competition'].'-'.$fixture['round'].'-'.$fixtureIndex)->state(),
                    true,
                );
                $world['fixtures'][$fixtureIndex]['home_goals'] = $result['home_goals'];
                $world['fixtures'][$fixtureIndex]['away_goals'] = $result['away_goals'];
                $world['fixtures'][$fixtureIndex]['winner_club_key'] = $this->winner($fixture, $result);
                if ($result['penalties'] !== null) {
                    $world['fixtures'][$fixtureIndex]['winner_club_key'] = ($result['penalties']['winner'] ?? null) === 'home' ? $home : $away;
                }
                $this->recordMatch($world, $fixtureIndex, $result, false);
                unset($world['active_fixture_index']);
            }
        }
        while (array_any($world['european_competitions'], fn (array $competition): bool => $competition['winner'] === null)) {
            $this->europe->advanceCompletedStages($world);
            foreach ($world['fixtures'] as $fixtureIndex => $fixture) {
                if ($fixture['home_goals'] !== null || ! $this->europe->isEuropeanFixture($fixture)) {
                    continue;
                }
                $home = (int) $fixture['home_club_key'];
                $away = (int) $fixture['away_club_key'];
                $result = $this->matches->play($world, $home, $away, $this->selection($world, $home), $this->selection($world, $away), SeededRandom::named((int) $world['base_seed'], 'europe-'.$fixtureIndex)->state(), (bool) ($fixture['knockout'] ?? false), $this->europe->decidingLegContext($world, $fixture));
                $world['fixtures'][$fixtureIndex]['home_goals'] = $result['home_goals'];
                $world['fixtures'][$fixtureIndex]['away_goals'] = $result['away_goals'];
                $world['fixtures'][$fixtureIndex]['winner_club_key'] = $this->winner($fixture, $result);
                $this->recordMatch($world, $fixtureIndex, $result, false);
            }
        }
        foreach (['Championship' => 1, 'League One' => 2, 'League Two' => 3] as $name => $divisionIndex) {
            $keys = $world['divisions'][$divisionIndex]['clubs'];
            usort($keys, fn (int $left, int $right): int => $world['tables'][$left]['rank'] <=> $world['tables'][$right]['rank']);
            $world['playoffs'][$name] = $this->tournament($world, array_slice($keys, 2, 4), 'Play-off '.$name);
        }
        $leagueTwo = $world['divisions'][3]['clubs'];
        usort($leagueTwo, fn (int $left, int $right): int => $world['tables'][$left]['rank'] <=> $world['tables'][$right]['rank']);
        $world['national_exchange'] = ['promoted' => null, 'relegated' => $leagueTwo[count($leagueTwo) - 1]];
        $nationalClubs = array_values(array_filter(
            $world['clubs'],
            fn (array $club): bool => $club['division'] === 'English non-league',
        ));
        $nationalRandom = SeededRandom::named(
            (int) $world['base_seed'],
            'season-'.$world['calendar']['season'].'-national-promotions',
        );
        $world['national_exchange']['promoted'] = (int) $nationalClubs[$nationalRandom->between(0, count($nationalClubs) - 1)]['club_key'];
        $this->movement->prepareSuperLeagueExchange($world);
        $this->records->recordSeason($world);
        $world['calendar'] = array_merge($world['calendar'], ['tick' => 50, 'week' => 52, 'stage' => 'season-complete-v2']);

        return $world;
    }

    /** @param array<string, mixed> $world
     * @return array{starting: list<int>, bench: list<int>, formation: string, mentality: string}
     */
    public function selection(array &$world, int $clubKey): array
    {
        $squad = array_values(array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $clubKey
            && ($player['registered'] ?? true)
            && ! HumanSquad::isReserve($player)
            && ($player['injury_matches'] ?? 0) === 0
            && ($player['suspension_matches'] ?? 0) === 0
            && ! $this->internationalDuty->isCalledUp($world, (int) $player['player_key'])));
        if (count($squad) < 11) {
            if ($clubKey === (int) $world['human_club_key']) {
                throw new \DomainException('The club does not have a valid senior match squad.');
            }
            $formation = (string) ($world['clubs'][$clubKey]['default_formation'] ?? '4-4-2-standard');
            foreach ($this->missingFormationRoles($squad, $formation) as $role) {
                $player = $this->emergencyPlayer($world, $clubKey, $role);
                $world['players'][] = $player;
                $squad[] = $player;
            }
        }
        $formation = (string) ($world['clubs'][$clubKey]['default_formation'] ?? '4-4-2-standard');
        $available = $squad;
        $starting = [];
        foreach (FormationRoles::for($formation) as $role) {
            $candidates = $available;
            if ($role !== Position::Goalkeeper) {
                $outfieldCandidates = array_values(array_filter(
                    $available,
                    fn (array $player): bool => $player['position'] !== Position::Goalkeeper->value,
                ));
                if ($outfieldCandidates !== []) {
                    $candidates = $outfieldCandidates;
                }
            }
            usort($candidates, function (array $left, array $right) use ($role, $formation): int {
                $leftSuitability = PositionSuitability::assess(Position::from($left['position']), $role, $formation, (int) $left['player_key'], $left['skill'])['percent'];
                $rightSuitability = PositionSuitability::assess(Position::from($right['position']), $role, $formation, (int) $right['player_key'], $right['skill'])['percent'];

                return [$rightSuitability, $right['ability'], -$right['player_key']] <=> [$leftSuitability, $left['ability'], -$left['player_key']];
            });
            $selectedKey = (int) $candidates[0]['player_key'];
            $starting[] = $selectedKey;
            $available = array_values(array_filter($available, fn (array $player): bool => (int) $player['player_key'] !== $selectedKey));
        }
        $allKeys = array_map(fn (array $player): int => (int) $player['player_key'], $squad);
        $bench = array_values(array_diff($allKeys, $starting));

        $tactics = TeamTactics::normalize($world['clubs'][$clubKey]['default_tactics'] ?? []);

        return ['starting' => $starting, 'bench' => array_slice($bench, 0, 5), 'formation' => $formation, 'mentality' => TeamTactics::mentality($tactics), 'tactics' => $tactics, 'individual_tactics' => []];
    }

    /**
     * @param  list<array<string, mixed>>  $squad
     * @return list<Position>
     */
    private function missingFormationRoles(array $squad, string $formation): array
    {
        $roles = FormationRoles::for($formation);
        $selections = [0 => ['score' => 0, 'mask' => 0]];
        foreach ($squad as $player) {
            $next = $selections;
            foreach ($selections as $selection) {
                foreach ($roles as $index => $role) {
                    $bit = 1 << $index;
                    if (($selection['mask'] & $bit) !== 0) {
                        continue;
                    }
                    $score = $selection['score'] + PositionSuitability::assess(
                        Position::from((string) $player['position']),
                        $role,
                        $formation,
                        (int) $player['player_key'],
                        (string) $player['skill'],
                    )['percent'] * 1000 + (int) $player['ability'];
                    $mask = $selection['mask'] | $bit;
                    if (! isset($next[$mask]) || $score > $next[$mask]['score']) {
                        $next[$mask] = ['score' => $score, 'mask' => $mask];
                    }
                }
            }
            $selections = $next;
        }
        $assignedCount = count($squad);
        $best = null;
        foreach ($selections as $selection) {
            if (substr_count(decbin($selection['mask']), '1') !== $assignedCount
                || ($best !== null && $selection['score'] <= $best['score'])) {
                continue;
            }
            $best = $selection;
        }
        $assignedMask = (int) ($best['mask'] ?? 0);

        return array_values(array_filter(
            $roles,
            fn (Position $role, int $index): bool => ($assignedMask & (1 << $index)) === 0,
            ARRAY_FILTER_USE_BOTH,
        ));
    }

    /**
     * @param  array<string, mixed>  $world
     * @return array<string, mixed>
     */
    private function emergencyPlayer(array $world, int $clubKey, Position $position): array
    {
        $playerKeys = array_map(fn (array $player): int => (int) $player['player_key'], $world['players']);
        $playerKey = $playerKeys === [] ? 1 : max($playerKeys) + 1;
        $assessmentSeed = ($playerKey * 37 + $clubKey * 11) & 255;
        $establishedSquad = array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === $clubKey
                && ($player['development_profile'] ?? null) !== 'emergency-player',
        );
        $averageAbility = $establishedSquad === []
            ? (int) ($world['clubs'][$clubKey]['strength'] ?? 128)
            : intdiv(array_sum(array_column($establishedSquad, 'ability')), count($establishedSquad));
        $potential = max(1, min(255, $averageAbility - ($assessmentSeed % 4)));
        $peakAge = $position === Position::Goalkeeper ? 28 : 26;
        $developmentFactor = 16 - min(15, max(0, intdiv($peakAge - 18, 2)));
        $ability = intdiv($potential * $developmentFactor, 16);
        $clubName = (string) ($world['clubs'][$clubKey]['name'] ?? 'AI Club');
        $player = [
            'player_key' => $playerKey,
            'club_key' => $clubKey,
            'source_player_id' => -$playerKey,
            'name' => $clubName.' Academy '.$playerKey,
            'source_name' => 'Academy '.$playerKey,
            'country' => (string) ($world['clubs'][$clubKey]['country'] ?? 'England'),
            'position' => $position->value,
            'proficiency' => PlayerProficiency::Natural->value,
            'preferred_foot' => in_array($position, [Position::LeftBack, Position::LeftMidfield, Position::LeftWing], true)
                ? PreferredFoot::Left->value
                : PreferredFoot::Right->value,
            'age' => 18,
            'ability' => $ability,
            'maximum_ability' => $potential,
            'potential' => $potential,
            'peak_age' => $peakAge,
            'development_profile' => 'emergency-player',
            'database_code' => $assessmentSeed,
            'skill_tier' => 0,
            'skill_variant' => $assessmentSeed & 15,
            'legacy_profile_selector' => ($assessmentSeed & 15) + 1,
            'development_code' => 0,
            'inferred_ability' => true,
            'skill' => PlayerSkill::fromRating($ability)->value,
            'fitness' => 220,
            'form' => 128,
            'confidence' => 128,
            'registered' => true,
            'assessment_seed' => $assessmentSeed,
            'contract' => [
                'expires_tick' => ContractClock::expiryAfterYears($world, 5),
                'weekly_wage_minor_units' => PlayerWage::forPlayer(['age' => 18, 'ability' => $ability]),
                'promised_role' => 'Squad player',
                'renewal_cooldown_until_tick' => null,
            ],
            'listed' => false,
            'last_transfer_tick' => null,
        ];
        $player['attributes'] = PlayerAttributes::compact($player);

        return $player;
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    public function rollover(array $world): array
    {
        if (! in_array(($world['calendar']['stage'] ?? null), ['season-complete-v2', 'close-season'], true)) {
            throw new \DomainException('The season must be completed before rollover.');
        }
        $this->movement->apply($world);
        $this->europe->prepareNextSeason($world);
        $nextSeason = (int) $world['calendar']['season'] + 1;
        $world['fixtures'] = [];
        foreach ($world['divisions'] as $division) {
            $world['fixtures'] = array_merge(
                $world['fixtures'],
                $this->leagueFixtures((string) $division['name'], $division['clubs'], $nextSeason),
            );
        }
        foreach ($world['tables'] as &$row) {
            $clubKey = $row['club_key'];
            $row = ['club_key' => $clubKey, 'played' => 0, 'won' => 0, 'drawn' => 0, 'lost' => 0, 'goals_for' => 0, 'goals_against' => 0, 'points' => 0];
        }
        unset($row);
        $this->cups->refreshEntryRounds($world);
        foreach ($world['cups'] as &$cup) {
            $cup['winner'] = null;
            unset($cup['current_round'], $cup['fixture_indexes'], $cup['byes'], $cup['rounds']);
        }
        unset($cup);
        unset($world['european_competitions']);
        $world['match_reports'] = [];
        $world['season_statistics'] = ['clubs' => [], 'players' => []];
        $world['calendar'] = array_merge($world['calendar'], [
            'season' => (int) $world['calendar']['season'] + 1,
            'week' => 1, 'stage' => 'preseason-weeks', 'tick' => (int) $world['calendar']['tick'] + 1,
            'friendly_club_key' => (int) $world['human_club_key'],
            'friendly_opponents' => $this->friendlyOpponents($world, $nextSeason),
            'friendly_results' => [], 'friendly_match_reports' => [],
            'close_season_week' => 0,
        ]);
        $season = (int) $world['calendar']['season'];
        foreach ($world['players'] as &$player) {
            $random = SeededRandom::named(
                (int) $world['base_seed'],
                'season-'.$season.'-return-player-'.$player['player_key'],
            );
            $player['fitness'] = $random->between(45, 235);
            $player['confidence'] = $random->between(85, 180);
            $player['skill'] = PlayerSkill::fromRating(PlayerSkill::observedRating(
                (int) $player['ability'],
                (int) $player['assessment_seed'],
                0,
                (int) $player['form'],
                (int) $player['confidence'],
            ))->value;
        }
        unset($player);
        $this->cups->ensureInitialDraws($world);
        $this->europe->initialize($world);

        return $world;
    }

    /** @param array<string, mixed> $world
     * @return list<int>
     */
    private function friendlyOpponents(array $world, int $season): array
    {
        $human = (int) $world['human_club_key'];
        $pool = array_values(array_filter(array_map('intval', array_keys($world['clubs'])), fn (int $clubKey): bool => $clubKey !== $human));
        $random = SeededRandom::named((int) $world['base_seed'], 'friendlies-season-'.$season);
        $opponents = [];
        while (count($opponents) < 4 && $pool !== []) {
            $index = $random->between(0, count($pool) - 1);
            $opponents[] = $pool[$index];
            array_splice($pool, $index, 1);
        }

        return $opponents;
    }

    /** @param list<int> $teamKeys
     * @return list<array<string, mixed>>
     */
    private function leagueFixtures(string $competition, array $teamKeys, int $season): array
    {
        $rotation = $teamKeys;
        $rounds = [];
        $start = new \DateTimeImmutable((2025 + $season).'-08-08');
        for ($round = 0; $round < count($rotation) - 1; $round++) {
            for ($match = 0; $match < count($rotation) / 2; $match++) {
                $left = $rotation[$match];
                $right = $rotation[count($rotation) - 1 - $match];
                if (($round + $match) % 2 === 1) {
                    [$left, $right] = [$right, $left];
                }
                $rounds[] = [
                    'competition' => $competition, 'round' => $round + 1,
                    'date' => $start->modify("+{$round} weeks")->format('Y-m-d'),
                    'home_club_key' => $left, 'away_club_key' => $right,
                    'home_goals' => null, 'away_goals' => null,
                ];
            }
            $rotation = [$rotation[0], $rotation[count($rotation) - 1], ...array_slice($rotation, 1, -1)];
        }
        $fixtures = [];
        $roundCount = count($teamKeys) - 1;
        foreach ($rounds as $fixture) {
            $fixtures[] = $fixture;
            $fixtures[] = array_merge($fixture, [
                'round' => $fixture['round'] + $roundCount,
                'date' => (new \DateTimeImmutable($fixture['date']))->modify("+{$roundCount} weeks")->format('Y-m-d'),
                'home_club_key' => $fixture['away_club_key'],
                'away_club_key' => $fixture['home_club_key'],
            ]);
        }

        return $fixtures;
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $result
     */
    public function recordMatch(array &$world, int $fixtureIndex, array $result, bool $rankTables = true): void
    {
        $players = array_column($world['players'], null, 'player_key');
        $fixture = $world['fixtures'][$fixtureIndex];
        $home = (int) $fixture['home_club_key'];
        $away = (int) $fixture['away_club_key'];
        $homeGoals = (int) $result['home_goals'];
        $awayGoals = (int) $result['away_goals'];
        $this->records->recordMatch($world, $home, $away, $homeGoals, $awayGoals);
        $this->confidence->applyResult($world, $home, $away, $result);
        $this->settleDiscipline($world, $home, $away, $result);
        if (array_any($world['divisions'], fn (array $division): bool => $division['name'] === $fixture['competition'])) {
            $this->applyTableResult($world['tables'][$home], $homeGoals, $awayGoals);
            $this->applyTableResult($world['tables'][$away], $awayGoals, $homeGoals);
        }
        foreach ([[$home, $homeGoals, $awayGoals], [$away, $awayGoals, $homeGoals]] as [$clubKey, $for, $against]) {
            $row = $world['season_statistics']['clubs'][$clubKey] ?? ['played' => 0, 'goals_for' => 0, 'goals_against' => 0];
            $row['played']++;
            $row['goals_for'] += $for;
            $row['goals_against'] += $against;
            $world['season_statistics']['clubs'][$clubKey] = $row;
        }
        foreach ($result['goals'] as $goal) {
            $key = $goal['player_key'];
            $world['season_statistics']['players'][$key]['goals'] = ($world['season_statistics']['players'][$key]['goals'] ?? 0) + 1;
        }
        foreach ($result['assists'] as $assist) {
            $key = $assist['player_key'];
            $world['season_statistics']['players'][$key]['assists'] = ($world['season_statistics']['players'][$key]['assists'] ?? 0) + 1;
        }
        $substituteAppearances = array_fill_keys(array_map(
            fn (array $substitution): int => (int) $substitution['player_key'],
            $result['substitutions'],
        ), true);
        foreach ($result['ratings'] as $rating) {
            $key = $rating['player_key'];
            $row = $world['season_statistics']['players'][$key] ?? [];
            $row['appearances'] = ($row['appearances'] ?? 0) + 1;
            if (isset($substituteAppearances[$key])) {
                $row['substitute_appearances'] = ($row['substitute_appearances'] ?? 0) + 1;
            }
            if ($players[$key]['position'] === Position::Goalkeeper->value) {
                $playerClubKey = (int) $players[$key]['club_key'];
                $goalsConceded = $playerClubKey === $home ? $awayGoals : $homeGoals;
                $row['goals_conceded'] = ($row['goals_conceded'] ?? 0) + $goalsConceded;
            }
            $row['rating_total_tenths'] = ($row['rating_total_tenths'] ?? 0) + $rating['rating_tenths'];
            if ((int) $players[$key]['club_key'] === (int) $world['human_club_key']) {
                $row['performance_ratings'][] = [
                    'fixture_index' => $fixtureIndex,
                    'rating_tenths' => $rating['rating_tenths'],
                ];
            }
            $world['season_statistics']['players'][$key] = $row;
        }
        foreach ($result['injuries'] as $injury) {
            $key = $injury['player_key'];
            $world['season_statistics']['players'][$key]['injuries'] = ($world['season_statistics']['players'][$key]['injuries'] ?? 0) + 1;
        }
        $world['match_reports'][$fixtureIndex] = [
            'report_version' => 2,
            'competition' => $fixture['competition'], 'round' => $fixture['round'],
            'home_club' => $result['home_club'], 'away_club' => $result['away_club'],
            'home_goals' => $homeGoals, 'away_goals' => $awayGoals,
            'man_of_the_match' => $result['man_of_the_match']['player_name'],
        ];
        if ($rankTables) {
            $this->rankTables($world);
        }
    }

    /**
     * Apply competitive discipline after serving any existing ban for this fixture.
     *
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $result
     */
    public function settleDiscipline(array &$world, int $homeClubKey, int $awayClubKey, array $result): void
    {
        $playerIndexes = [];
        foreach ($world['players'] as $index => $player) {
            $playerIndexes[(int) $player['player_key']] = $index;
            if (in_array((int) $player['club_key'], [$homeClubKey, $awayClubKey], true)) {
                $world['players'][$index]['suspension_matches'] = max(0, (int) ($player['suspension_matches'] ?? 0) - 1);
            }
        }

        foreach ($result['cards'] as $card) {
            $key = (int) $card['player_key'];
            $playerIndex = $playerIndexes[$key];
            $secondYellow = ($card['card_reason'] ?? null) === 'second-yellow';
            if ($card['outcome'] === 'yellow-card' || $secondYellow) {
                $yellowCards = (int) ($world['season_statistics']['players'][$key]['yellow_cards'] ?? 0) + 1;
                $world['season_statistics']['players'][$key]['yellow_cards'] = $yellowCards;
                if ($yellowCards % 5 === 0) {
                    $world['players'][$playerIndex]['suspension_matches'] = max(1, (int) $world['players'][$playerIndex]['suspension_matches']);
                }
            }
            if ($card['outcome'] === 'red-card') {
                $world['season_statistics']['players'][$key]['red_cards'] = (int) ($world['season_statistics']['players'][$key]['red_cards'] ?? 0) + 1;
                $ban = $secondYellow ? 1 : 3;
                $world['players'][$playerIndex]['suspension_matches'] = max($ban, (int) $world['players'][$playerIndex]['suspension_matches']);
            }
        }
    }

    /**
     * Complete computer fixtures on every matchday already played by the managed club.
     *
     * @param  array<string, mixed>  $world
     */
    public function completePlayedMatchdays(array &$world, int $humanClubKey): void
    {
        $this->cups->ensureInitialDraws($world);
        $playedDates = array_map(
            fn (array $fixture): string => (string) $fixture['date'],
            array_filter($world['fixtures'], fn (array $fixture): bool => $fixture['home_goals'] !== null
                && in_array($humanClubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)),
        );
        if ($playedDates === []) {
            return;
        }
        $cutoffDate = max($playedDates);
        $fixtureIndexes = array_keys(array_filter($world['fixtures'], fn (array $fixture): bool => $fixture['home_goals'] === null
            && $fixture['date'] <= $cutoffDate
            && ! $this->cups->isWatchableFinal($fixture)
            && ! in_array($humanClubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)));
        usort($fixtureIndexes, fn (int $left, int $right): int => [
            $world['fixtures'][$left]['date'], $left,
        ] <=> [
            $world['fixtures'][$right]['date'], $right,
        ]);

        foreach ($fixtureIndexes as $fixtureIndex) {
            $fixture = $world['fixtures'][$fixtureIndex];
            if ($fixture['home_goals'] !== null) {
                continue;
            }

            $home = (int) $fixture['home_club_key'];
            $away = (int) $fixture['away_club_key'];
            $world['active_fixture_index'] = $fixtureIndex;
            $homeSelection = $this->selection($world, $home);
            $awaySelection = $this->selection($world, $away);
            $seed = SeededRandom::named((int) $world['base_seed'], 'league-'.$fixtureIndex)->state();
            $result = $this->matches->play($world, $home, $away, $homeSelection, $awaySelection, $seed, (bool) ($fixture['knockout'] ?? false));

            $this->settleFitness($world, $home, $homeSelection['starting'], $result, 'home');
            $this->settleFitness($world, $away, $awaySelection['starting'], $result, 'away');
            $world['fixtures'][$fixtureIndex]['home_goals'] = $result['home_goals'];
            $world['fixtures'][$fixtureIndex]['away_goals'] = $result['away_goals'];
            $world['fixtures'][$fixtureIndex]['winner_club_key'] = $this->winner($fixture, $result);
            $this->recordMatch($world, $fixtureIndex, $result, false);
            unset($world['active_fixture_index']);
        }

        $this->cups->advanceCompletedRounds($world);
        $this->rankTables($world);
    }

    /** @param array<string, mixed> $world */
    public function advanceUnmanagedLeagueWeek(array &$world): ?string
    {
        $leagueNames = array_column($world['divisions'], 'name');
        $dates = array_column(array_filter(
            $world['fixtures'],
            fn (array $fixture): bool => $fixture['home_goals'] === null
                && in_array($fixture['competition'], $leagueNames, true),
        ), 'date');
        if ($dates === []) {
            return null;
        }
        $date = min($dates);
        foreach ($world['fixtures'] as $fixtureIndex => $fixture) {
            if ($fixture['date'] !== $date || $fixture['home_goals'] !== null
                || ! in_array($fixture['competition'], $leagueNames, true)) {
                continue;
            }
            $home = (int) $fixture['home_club_key'];
            $away = (int) $fixture['away_club_key'];
            $world['active_fixture_index'] = $fixtureIndex;
            $homeSelection = $this->selection($world, $home);
            $awaySelection = $this->selection($world, $away);
            $result = $this->matches->play(
                $world, $home, $away, $homeSelection, $awaySelection,
                SeededRandom::named((int) $world['base_seed'], 'unemployed-'.$fixtureIndex)->state(),
            );
            $world['fixtures'][$fixtureIndex]['home_goals'] = $result['home_goals'];
            $world['fixtures'][$fixtureIndex]['away_goals'] = $result['away_goals'];
            $this->recordMatch($world, $fixtureIndex, $result, false);
            unset($world['active_fixture_index']);
        }
        $this->rankTables($world);

        return $date;
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<int>  $starting
     * @param  array<string, mixed>  $result
     */
    public function settleFitness(array &$world, int $clubKey, array $starting, array $result, string $side): void
    {
        $substitutesUsed = array_map(
            fn (array $substitution): int => (int) $substitution['player_key'],
            array_filter($result['substitutions'], fn (array $substitution): bool => $substitution['side'] === $side),
        );
        $participants = array_fill_keys([...$starting, ...$substitutesUsed], true);
        $newInjuries = array_fill_keys(array_map(
            fn (array $injury): int => (int) $injury['player_key'],
            array_filter($result['injuries'], fn (array $injury): bool => $injury['side'] === $side),
        ), true);

        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] !== $clubKey) {
                continue;
            }
            $playerKey = (int) $player['player_key'];
            if (isset($newInjuries[$playerKey])) {
                $player['fitness'] = max(20, (int) $player['fitness'] - 35);
                $player['injury_matches'] = max(2, (int) ($player['injury_matches'] ?? 0));

                continue;
            }
            if (($player['injury_matches'] ?? 0) > 0) {
                $player['injury_matches'] = max(0, (int) $player['injury_matches'] - 1);

                continue;
            }
            $player['fitness'] = isset($participants[$playerKey])
                ? max(20, (int) $player['fitness'] - 14)
                : min(255, (int) $player['fitness'] + 24);
        }
        unset($player);
    }

    /** @param array<string, int> $row */
    private function applyTableResult(array &$row, int $for, int $against): void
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
    }

    /** @param array<string, mixed> $world */
    private function rankTables(array &$world): void
    {
        LeagueTableRanking::assignRanks($world['tables'], $world['divisions']);
    }

    /** @param array<string, mixed> $fixture
     * @param  array<string, mixed>  $result
     */
    private function winner(array $fixture, array $result): ?int
    {
        if (! ($fixture['knockout'] ?? false)) {
            return null;
        }
        if ((int) $result['home_goals'] > (int) $result['away_goals']) {
            return (int) $fixture['home_club_key'];
        }
        if ((int) $result['away_goals'] > (int) $result['home_goals']) {
            return (int) $fixture['away_club_key'];
        }

        return ($result['penalties']['winner'] ?? null) === 'home'
            ? (int) $fixture['home_club_key']
            : (int) $fixture['away_club_key'];
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<int, int>  $participants
     */
    private function tournament(array $world, array $participants, string $competition): int
    {
        $round = 1;
        while (count($participants) > 1) {
            $next = [];
            for ($index = 0; $index < count($participants); $index += 2) {
                if (! isset($participants[$index + 1])) {
                    $next[] = $participants[$index];

                    continue;
                }
                $home = $participants[$index];
                $away = $participants[$index + 1];
                $result = $this->matches->play($world, $home, $away, $this->selection($world, $home), $this->selection($world, $away), SeededRandom::named((int) $world['base_seed'], $competition.'-'.$round.'-'.$index)->state(), true);
                $next[] = $result['home_goals'] > $result['away_goals'] || ($result['home_goals'] === $result['away_goals'] && $result['penalties']['winner'] === 'home') ? $home : $away;
            }
            $participants = $next;
            $round++;
        }

        return $participants[0];
    }
}
