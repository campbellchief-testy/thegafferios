<?php

namespace App\Domain\Football;

final class SeasonSimulator
{
    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    public function complete(array $world): array
    {
        if (($world['calendar']['stage'] ?? null) === 'season-complete') {
            return $world;
        }
        $rng = SeededRandom::named((int) $world['base_seed'], 'season-1-results');
        $tables = $world['tables'];
        foreach ($world['fixtures'] as $index => $fixture) {
            if (! array_any($world['divisions'], fn (array $division): bool => $division['name'] === $fixture['competition'])) {
                continue;
            }
            $home = (int) $fixture['home_club_key'];
            $away = (int) $fixture['away_club_key'];
            $difference = max(-80, min(80, (int) $world['clubs'][$home]['strength'] - (int) $world['clubs'][$away]['strength']));
            $homeGoals = $this->goals($rng, 49 + intdiv($difference, 5));
            $awayGoals = $this->goals($rng, 43 - intdiv($difference, 5));
            $world['fixtures'][$index]['home_goals'] = $homeGoals;
            $world['fixtures'][$index]['away_goals'] = $awayGoals;
            $this->apply($tables[$home], $homeGoals, $awayGoals);
            $this->apply($tables[$away], $awayGoals, $homeGoals);
        }
        LeagueTableRanking::assignRanks($tables, $world['divisions']);
        $world['tables'] = $tables;
        foreach ($world['cups'] as $name => $cup) {
            $participants = [];
            foreach ($cup['entry_rounds'] as $entrants) {
                $participants = array_merge($participants, $entrants);
            }
            $world['cups'][$name]['winner'] = $this->knockoutWinner(array_values(array_unique($participants)), $world['clubs'], $rng);
        }
        foreach (['Championship' => 1, 'League One' => 2, 'League Two' => 3] as $name => $divisionIndex) {
            $keys = $world['divisions'][$divisionIndex]['clubs'];
            usort($keys, fn (int $a, int $b): int => ($tables[$a]['rank'] <=> $tables[$b]['rank']));
            $playoff = array_slice($keys, 2, 4);
            $world['playoffs'][$name] = $this->knockoutWinner($playoff, $world['clubs'], $rng);
        }
        $leagueTwo = $world['divisions'][3]['clubs'];
        usort($leagueTwo, fn (int $a, int $b): int => $tables[$a]['rank'] <=> $tables[$b]['rank']);
        $nationalClubs = array_values(array_filter(
            $world['clubs'],
            fn (array $club): bool => $club['division'] === 'English non-league',
        ));
        usort($nationalClubs, fn (array $left, array $right): int => $right['strength'] <=> $left['strength']);
        $world['national_exchange'] = ['promoted' => (int) $nationalClubs[0]['club_key'], 'relegated' => $leagueTwo[count($leagueTwo) - 1]];
        $world['calendar'] = array_merge($world['calendar'], ['tick' => 50, 'season' => 1, 'week' => 52, 'stage' => 'season-complete']);
        $world['rng_streams']['results'] = $rng->state();

        return $world;
    }

    private function goals(SeededRandom $rng, int $threshold): int
    {
        $goals = 0;
        foreach (range(1, 6) as $_) {
            $goals += ($rng->next() >> 8) < max(18, min(90, $threshold)) ? 1 : 0;
        }

        return min(15, $goals);
    }

    /** @param array<string, int> $row */
    private function apply(array &$row, int $for, int $against): void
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

    /**
     * @param  list<int>  $participants
     * @param  list<array<string, mixed>>  $clubs
     */
    private function knockoutWinner(array $participants, array $clubs, SeededRandom $rng): int
    {
        while (count($participants) > 1) {
            $next = [];
            for ($index = 0; $index < count($participants); $index += 2) {
                if (! isset($participants[$index + 1])) {
                    $next[] = $participants[$index];

                    continue;
                }
                $first = $participants[$index];
                $second = $participants[$index + 1];
                $firstScore = (int) $clubs[$first]['strength'] + $rng->between(0, 80);
                $secondScore = (int) $clubs[$second]['strength'] + $rng->between(0, 80);
                $next[] = $firstScore >= $secondScore ? $first : $second;
            }
            $participants = $next;
        }

        return $participants[0];
    }
}
