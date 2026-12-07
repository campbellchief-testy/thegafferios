<?php

namespace App\Domain\Football;

final class ClubRecords
{
    /** @param array<string, mixed> $world */
    public function ensure(array &$world): void
    {
        $world['club_records'] ??= [];
        foreach ($world['clubs'] as $club) {
            $key = (int) $club['club_key'];
            $world['club_records'][$key] ??= [
                'league_wins' => 0, 'fa_cup_wins' => 0, 'league_cup_wins' => 0,
                'longest_winning_run' => 0, 'longest_unbeaten_run' => 0,
                'longest_winless_run' => 0, 'longest_losing_run' => 0,
                'most_goals_scored' => 0, 'most_goals_conceded' => 0,
                'current_winning_run' => 0, 'current_unbeaten_run' => 0,
                'current_winless_run' => 0, 'current_losing_run' => 0,
                'honours' => [], 'season_history' => [],
            ];
            $world['club_records'][$key]['season_history'] ??= [];
        }
    }

    /** @param array<string, mixed> $world */
    public function recordSeason(array &$world): void
    {
        $this->ensure($world);
        $season = (int) $world['calendar']['season'];
        foreach ($world['divisions'] as $division) {
            $ordered = LeagueTableRanking::orderedClubKeys($division['clubs'], $world['tables']);
            foreach ($ordered as $index => $clubKey) {
                if (array_any(
                    $world['club_records'][$clubKey]['season_history'],
                    fn (array $entry): bool => (int) $entry['season'] === $season,
                )) {
                    continue;
                }
                $history = &$world['club_records'][$clubKey]['season_history'];
                $record = [
                    'season' => $season,
                    'division' => $division['name'],
                    'position' => $index + 1,
                    'points' => (int) $world['tables'][$clubKey]['points'],
                    'fa_cup' => $this->cupPerformance($world, 'FA Cup', $clubKey),
                    'league_cup' => $this->cupPerformance($world, 'League Cup', $clubKey),
                ];
                $history[] = $record;
                $current = (string) $world['clubs'][$clubKey]['reputation'];
                $recent = array_values(array_filter(array_slice($history, -3), 'is_array'));
                $updated = $this->seasonReputation($world, $clubKey, count($ordered), $recent);
                if ($updated !== $current) {
                    $world['clubs'][$clubKey]['reputation'] = $updated;
                    $history[array_key_last($history)]['reputation_change'] = ['from' => $current, 'to' => $updated];
                }
                $history = array_slice($history, -100);
                unset($history);
            }
        }
    }

    /** @param array<string, mixed> $world
     * @param  list<array<array-key, mixed>>  $recent
     */
    private function seasonReputation(array $world, int $clubKey, int $divisionSize, array $recent): string
    {
        $tiers = array_reverse(array_column(ClubReputation::cases(), 'value'));
        $current = (string) $world['clubs'][$clubKey]['reputation'];
        $tier = array_search($current, $tiers, true);
        if ($tier === false || $recent === []) {
            return $current;
        }

        $latest = $recent[array_key_last($recent)];
        $division = (string) $latest['division'];
        $baseline = $this->divisionReputationTier($division);
        $season = (int) $latest['season'];
        $podiums = count(array_filter($recent, fn (array $entry): bool => $entry['division'] === $division
            && (int) $entry['season'] >= $season - 2 && (int) $entry['position'] <= 3));
        $wonDomesticCup = ($latest['fa_cup']['result'] ?? null) === 'winner'
            || ($latest['league_cup']['result'] ?? null) === 'winner';
        $cupTier = match (true) {
            ($world['european_competitions'][EuropeanCompetitionScheduler::EuropeanCup]['winner'] ?? null) === $clubKey => 6,
            ($world['european_competitions'][EuropeanCompetitionScheduler::CupWinnersCup]['winner'] ?? null) === $clubKey,
            ($world['european_competitions'][EuropeanCompetitionScheduler::UefaCup]['winner'] ?? null) === $clubKey => 5,
            $wonDomesticCup => 4,
            default => 0,
        };
        $leagueTier = match (true) {
            (int) $latest['position'] === 1 => $baseline + 1,
            $podiums >= 2 => $baseline,
            default => 0,
        };
        $earned = max($cupTier, $leagueTier);
        if ($earned > $tier) {
            return $tiers[$tier + 1] ?? $current;
        }
        if ($earned > 0 || count($recent) < 2) {
            return $current;
        }

        $previous = $recent[count($recent) - 2];
        if ((int) $previous['season'] !== $season - 1
            || ($previous['fa_cup']['result'] ?? null) === 'winner'
            || ($previous['league_cup']['result'] ?? null) === 'winner') {
            return $current;
        }
        $bottomQuarter = intdiv($divisionSize * 3, 4);
        $poorFinishes = $previous['division'] === $division && $tier > $baseline
            && (int) $latest['position'] > $bottomQuarter && (int) $previous['position'] > $bottomQuarter;
        $belowStanding = $tier > $baseline + 1 && $tier > $this->divisionReputationTier((string) $previous['division']) + 1
            && (int) $latest['position'] > 3 && (int) $previous['position'] > 3;

        return $poorFinishes || $belowStanding ? ($tiers[$tier - 1] ?? $current) : $current;
    }

    private function divisionReputationTier(string $division): int
    {
        return match ($division) {
            'Euro Super League' => 5,
            'Premier League' => 4,
            'Championship' => 3,
            'League One' => 2,
            'League Two' => 1,
            default => 0,
        };
    }

    /** @param array<string, mixed> $world */
    public function recordMatch(array &$world, int $homeClubKey, int $awayClubKey, int $homeGoals, int $awayGoals): void
    {
        $this->ensure($world);
        $this->recordClubResult($world['club_records'][$homeClubKey], $homeGoals, $awayGoals);
        $this->recordClubResult($world['club_records'][$awayClubKey], $awayGoals, $homeGoals);
    }

    /** @param array<string, mixed> $world */
    public function recordCupWinner(array &$world, string $competition, int $clubKey): void
    {
        $this->ensure($world);
        $honourKey = (int) $world['calendar']['season'].':'.$competition;
        if (in_array($honourKey, $world['club_records'][$clubKey]['honours'], true)) {
            return;
        }
        $field = $competition === 'FA Cup' ? 'fa_cup_wins' : 'league_cup_wins';
        $world['club_records'][$clubKey][$field]++;
        $world['club_records'][$clubKey]['honours'][] = $honourKey;
    }

    /** @param array<string, mixed> $world */
    public function recordLeagueWinner(array &$world, string $division, int $clubKey): void
    {
        $this->ensure($world);
        $honourKey = (int) $world['calendar']['season'].':'.$division;
        if (in_array($honourKey, $world['club_records'][$clubKey]['honours'], true)) {
            return;
        }
        $world['club_records'][$clubKey]['league_wins']++;
        $world['club_records'][$clubKey]['honours'][] = $honourKey;
    }

    /** @param array<string, mixed> $record */
    private function recordClubResult(array &$record, int $goalsFor, int $goalsAgainst): void
    {
        $won = $goalsFor > $goalsAgainst;
        $lost = $goalsFor < $goalsAgainst;
        $record['current_winning_run'] = $won ? $record['current_winning_run'] + 1 : 0;
        $record['current_losing_run'] = $lost ? $record['current_losing_run'] + 1 : 0;
        $record['current_unbeaten_run'] = $lost ? 0 : $record['current_unbeaten_run'] + 1;
        $record['current_winless_run'] = $won ? 0 : $record['current_winless_run'] + 1;
        foreach ([
            'longest_winning_run' => 'current_winning_run',
            'longest_losing_run' => 'current_losing_run',
            'longest_unbeaten_run' => 'current_unbeaten_run',
            'longest_winless_run' => 'current_winless_run',
        ] as $longest => $current) {
            $record[$longest] = max($record[$longest], $record[$current]);
        }
        $record['most_goals_scored'] = max($record['most_goals_scored'], $goalsFor);
        $record['most_goals_conceded'] = max($record['most_goals_conceded'], $goalsAgainst);
    }

    /** @param array<string, mixed> $world
     * @return array{result: string, round: int|null}
     */
    private function cupPerformance(array $world, string $competition, int $clubKey): array
    {
        if (($world['cups'][$competition]['winner'] ?? null) === $clubKey) {
            return ['result' => 'winner', 'round' => null];
        }
        $round = null;
        foreach ($world['fixtures'] as $fixture) {
            if (($fixture['competition'] ?? null) !== $competition
                || ! in_array($clubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)) {
                continue;
            }
            $round = max((int) ($round ?? 0), (int) $fixture['round']);
        }

        return ['result' => $round === null ? 'did-not-enter' : 'eliminated', 'round' => $round];
    }
}
