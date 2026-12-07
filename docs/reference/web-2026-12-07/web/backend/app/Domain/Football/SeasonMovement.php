<?php

namespace App\Domain\Football;

final class SeasonMovement
{
    private const EUROPEAN_COMPETITIONS = [
        EuropeanCompetitionScheduler::EuropeanCup,
        EuropeanCompetitionScheduler::CupWinnersCup,
        EuropeanCompetitionScheduler::UefaCup,
    ];

    /** @param array<string, mixed> $world */
    public function prepareSuperLeagueExchange(array &$world): void
    {
        $superLeagueIndex = $this->divisionIndex($world, 'Euro Super League');
        $superLeagueClubs = $world['divisions'][$superLeagueIndex]['clubs'];
        $finalists = [];
        foreach ($world['fixtures'] as $fixture) {
            if (! ($fixture['is_final'] ?? false)
                || ! in_array($fixture['competition'] ?? null, self::EUROPEAN_COMPETITIONS, true)) {
                continue;
            }
            $finalists[] = (int) $fixture['home_club_key'];
            $finalists[] = (int) $fixture['away_club_key'];
        }
        $finalists = array_values(array_unique($finalists));
        $promoted = array_values(array_filter(
            $finalists,
            fn (int $clubKey): bool => ! in_array($clubKey, $superLeagueClubs, true),
        ));
        $orderedSuperLeague = LeagueTableRanking::orderedClubKeys($superLeagueClubs, $world['tables']);
        $relegated = $promoted === [] ? [] : array_slice($orderedSuperLeague, -count($promoted));

        $world['super_league_exchange'] = [
            'finalists' => $finalists,
            'promoted' => $promoted,
            'relegated' => $relegated,
            'english_promoted' => count(array_filter($promoted, fn (int $clubKey): bool => $this->isEnglish($world, $clubKey))),
            'english_relegated' => count(array_filter($relegated, fn (int $clubKey): bool => $this->isEnglish($world, $clubKey))),
        ];
    }

    /** @param array<string, mixed> $world */
    public function apply(array &$world): void
    {
        $previousDivisions = [];
        foreach ($world['clubs'] as $club) {
            $previousDivisions[(int) $club['club_key']] = (string) $club['division'];
        }
        if (! isset($world['super_league_exchange'])) {
            $this->prepareSuperLeagueExchange($world);
        }
        $exchange = $world['super_league_exchange'];
        $promotedToSuperLeague = array_values(array_map('intval', $exchange['promoted'] ?? []));
        $relegatedFromSuperLeague = array_values(array_map('intval', $exchange['relegated'] ?? []));
        $divisionIndexes = [
            $this->divisionIndex($world, 'Premier League'),
            $this->divisionIndex($world, 'Championship'),
            $this->divisionIndex($world, 'League One'),
            $this->divisionIndex($world, 'League Two'),
        ];
        $superLeagueIndex = $this->divisionIndex($world, 'Euro Super League');
        $targetSizes = array_map(fn (int $index): int => count($world['divisions'][$index]['clubs']), $divisionIndexes);
        $ordered = array_map(
            fn (int $index): array => LeagueTableRanking::orderedClubKeys($world['divisions'][$index]['clubs'], $world['tables']),
            $divisionIndexes,
        );
        $domestic = array_map(
            fn (array $clubs): array => array_values(array_diff($clubs, $promotedToSuperLeague)),
            $ordered,
        );
        $englishSuperLeagueRelegations = array_values(array_filter(
            $relegatedFromSuperLeague,
            fn (int $clubKey): bool => $this->isEnglish($world, $clubKey),
        ));
        array_push($domestic[0], ...$englishSuperLeagueRelegations);

        $playoffNames = ['Championship', 'League One', 'League Two'];
        foreach (range(0, 2) as $level) {
            $sizeDifference = count($domestic[$level]) - $targetSizes[$level];
            $promotionCount = max(0, min(3, 3 - max(0, $sizeDifference)));
            $relegationCount = max(0, min(3, 3 + min(0, $sizeDifference)));
            $promotionCandidates = $this->promotionCandidates(
                $ordered[$level + 1],
                (int) ($world['playoffs'][$playoffNames[$level]] ?? $ordered[$level + 1][2]),
            );
            $promotions = array_slice(array_values(array_filter(
                $promotionCandidates,
                fn (int $clubKey): bool => in_array($clubKey, $domestic[$level + 1], true),
            )), 0, $promotionCount);
            $relegations = $this->bottomClubs(array_values(array_filter(
                $ordered[$level],
                fn (int $clubKey): bool => in_array($clubKey, $domestic[$level], true),
            )), $relegationCount);

            $domestic[$level] = array_merge(array_diff($domestic[$level], $relegations), $promotions);
            $domestic[$level + 1] = array_merge(array_diff($domestic[$level + 1], $promotions), $relegations);
        }

        $leagueTwoDifference = count($domestic[3]) - $targetSizes[3];
        $nationalPromotionCount = $leagueTwoDifference < 0 ? -$leagueTwoDifference : ($leagueTwoDifference === 0 ? 1 : 0);
        $nationalRelegationCount = $leagueTwoDifference > 0 ? $leagueTwoDifference : ($leagueTwoDifference === 0 ? 1 : 0);
        $nationalPromotions = $this->nationalPromotions($world, $nationalPromotionCount, $promotedToSuperLeague);
        $nationalRelegations = $this->bottomClubs(array_values(array_filter(
            $ordered[3],
            fn (int $clubKey): bool => in_array($clubKey, $domestic[3], true),
        )), $nationalRelegationCount);
        $domestic[3] = array_merge(array_diff($domestic[3], $nationalRelegations), $nationalPromotions);

        $world['divisions'][$superLeagueIndex]['clubs'] = array_values(array_merge(
            array_diff($world['divisions'][$superLeagueIndex]['clubs'], $relegatedFromSuperLeague),
            $promotedToSuperLeague,
        ));
        foreach ($divisionIndexes as $level => $divisionIndex) {
            $world['divisions'][$divisionIndex]['clubs'] = $domestic[$level];
        }
        foreach ($world['divisions'] as $division) {
            foreach ($division['clubs'] as $clubKey) {
                $world['clubs'][$clubKey]['division'] = $division['name'];
                $world['tables'][$clubKey] ??= [
                    'club_key' => $clubKey,
                    'played' => 0,
                    'won' => 0,
                    'drawn' => 0,
                    'lost' => 0,
                    'goals_for' => 0,
                    'goals_against' => 0,
                    'points' => 0,
                ];
            }
        }
        foreach ($relegatedFromSuperLeague as $clubKey) {
            if (! $this->isEnglish($world, $clubKey)) {
                $world['clubs'][$clubKey]['division'] = 'European non-league';
            }
        }
        foreach ($nationalRelegations as $clubKey) {
            $world['clubs'][$clubKey]['division'] = 'English non-league';
        }
        $world['national_exchange'] = [
            'promoted' => $nationalPromotions[0] ?? null,
            'relegated' => $nationalRelegations[0] ?? null,
            'promoted_clubs' => $nationalPromotions,
            'relegated_clubs' => $nationalRelegations,
        ];
        $world['last_season_movement'] = [
            'season' => (int) $world['calendar']['season'],
            'divisions' => $this->movementReport($world, $previousDivisions),
        ];
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<int, string>  $previousDivisions
     * @return list<array{division: string, promoted: list<array{club_name: string, destination: string}>, relegated: list<array{club_name: string, destination: string}>}>
     */
    private function movementReport(array $world, array $previousDivisions): array
    {
        $divisionOrder = [
            'Euro Super League',
            'Premier League',
            'Championship',
            'League One',
            'League Two',
            'English non-league',
            'European non-league',
        ];
        $divisionRank = array_flip($divisionOrder);
        $report = [];
        foreach ($divisionOrder as $division) {
            $report[$division] = [
                'division' => $division,
                'promoted' => [],
                'relegated' => [],
            ];
        }

        foreach ($world['clubs'] as $club) {
            $clubKey = (int) $club['club_key'];
            $from = $previousDivisions[$clubKey] ?? (string) $club['division'];
            $destination = (string) $club['division'];
            if ($from === $destination || ! isset($report[$from])) {
                continue;
            }
            $movement = ($divisionRank[$destination] ?? PHP_INT_MAX) < $divisionRank[$from]
                ? 'promoted'
                : 'relegated';
            $report[$from][$movement][] = [
                'club_name' => (string) $club['name'],
                'destination' => $destination,
            ];
        }

        foreach ($report as &$division) {
            usort($division['promoted'], fn (array $left, array $right): int => $left['club_name'] <=> $right['club_name']);
            usort($division['relegated'], fn (array $left, array $right): int => $left['club_name'] <=> $right['club_name']);
        }
        unset($division);

        return array_values($report);
    }

    /**
     * @param  list<int>  $ordered
     * @return list<int>
     */
    private function promotionCandidates(array $ordered, int $playoffWinner): array
    {
        return array_values(array_unique([$ordered[0], $ordered[1], $playoffWinner]));
    }

    /**
     * @param  list<int>  $ordered
     * @return list<int>
     */
    private function bottomClubs(array $ordered, int $count): array
    {
        return $count === 0 ? [] : array_slice($ordered, -$count);
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<int>  $excluded
     * @return list<int>
     */
    private function nationalPromotions(array $world, int $count, array $excluded): array
    {
        $pool = array_values(array_filter(
            $world['clubs'],
            fn (array $club): bool => ($club['division'] ?? null) === 'English non-league'
                && ! in_array((int) $club['club_key'], $excluded, true),
        ));
        $random = SeededRandom::named(
            (int) $world['base_seed'],
            'season-'.$world['calendar']['season'].'-national-promotions',
        );
        $promotions = [];
        while (count($promotions) < $count && $pool !== []) {
            $index = $random->between(0, count($pool) - 1);
            $promotions[] = (int) $pool[$index]['club_key'];
            array_splice($pool, $index, 1);
        }

        return $promotions;
    }

    /** @param array<string, mixed> $world */
    private function divisionIndex(array $world, string $name): int
    {
        $index = array_find_key($world['divisions'], fn (array $division): bool => $division['name'] === $name);
        if (! is_int($index)) {
            throw new \DomainException("The {$name} division is unavailable.");
        }

        return $index;
    }

    /** @param array<string, mixed> $world */
    private function isEnglish(array $world, int $clubKey): bool
    {
        return ($world['clubs'][$clubKey]['country'] ?? null) === 'England';
    }
}
