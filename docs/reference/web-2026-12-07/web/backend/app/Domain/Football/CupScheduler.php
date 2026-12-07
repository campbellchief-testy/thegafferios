<?php

namespace App\Domain\Football;

final class CupScheduler
{
    private const ROUND_DATES = [
        'FA Cup' => ['10-14', '11-04', '12-02', '12-23', '01-13', '02-10', '03-06'],
        'League Cup' => ['08-12', '08-19', '09-09', '09-30', '10-21', '11-11', '11-25'],
    ];

    public function __construct(private readonly ClubRecords $records) {}

    /** @param array<string, mixed> $world */
    public function ensureInitialDraws(array &$world): void
    {
        $this->refreshEntryRounds($world);

        foreach (array_keys($world['cups']) as $competitionKey) {
            $competition = (string) $competitionKey;
            if (isset($world['cups'][$competition]['fixture_indexes'])) {
                $this->repairUnplayedOpeningDraw($world, $competition);
                $this->repairLegacyFinalRound($world, $competition);
                $this->repairActiveRoundDates($world, $competition);

                continue;
            }

            $participants = array_values(array_unique(array_merge(...$world['cups'][$competition]['entry_rounds'])));
            $participants = $this->seededOrder($participants, (int) $world['base_seed'], $competition);
            $targetSize = 1;
            while ($targetSize * 2 < count($participants)) {
                $targetSize *= 2;
            }
            $matchesRequired = count($participants) - $targetSize;
            $playing = array_slice($participants, 0, $matchesRequired * 2);
            $byes = array_slice($participants, $matchesRequired * 2);
            $roundsRequired = 0;
            for ($remaining = count($participants); $remaining > 1; $remaining = intdiv($remaining + 1, 2)) {
                $roundsRequired++;
            }
            $openingRound = count(self::ROUND_DATES[$competition]) - $roundsRequired + 1;

            $this->scheduleRound($world, $competition, $openingRound, $playing, $byes);
        }
    }

    /** @param array<string, mixed> $world */
    public function refreshEntryRounds(array &$world): void
    {
        $divisionClubs = [];
        foreach ($world['divisions'] as $division) {
            $divisionClubs[(string) $division['name']] = array_values(array_map('intval', $division['clubs']));
        }

        $englishNonLeague = array_values(array_map(
            fn (array $club): int => (int) $club['club_key'],
            array_filter(
                $world['clubs'],
                fn (array $club): bool => ($club['division'] ?? null) === 'English non-league',
            ),
        ));
        $englishSuperLeague = array_values(array_filter(
            $divisionClubs['Euro Super League'] ?? [],
            fn (int $clubKey): bool => ($world['clubs'][$clubKey]['country'] ?? null) === 'England',
        ));
        $premierLeague = $divisionClubs['Premier League'] ?? [];

        $world['cups']['FA Cup']['entry_rounds'] = [
            $englishNonLeague,
            $divisionClubs['League Two'] ?? [],
            $divisionClubs['League One'] ?? [],
            $divisionClubs['Championship'] ?? [],
            array_values(array_unique([...$premierLeague, ...$englishSuperLeague])),
        ];
        $world['cups']['League Cup']['entry_rounds'] = [
            $divisionClubs['League Two'] ?? [],
            $divisionClubs['League One'] ?? [],
            $divisionClubs['Championship'] ?? [],
            $premierLeague,
        ];
    }

    /** @param array<string, mixed> $world */
    private function repairUnplayedOpeningDraw(array &$world, string $competition): void
    {
        $cup = $world['cups'][$competition];
        $fixtureIndexes = $cup['fixture_indexes'];
        if ($fixtureIndexes === [] || array_any(
            $fixtureIndexes,
            fn (int $fixtureIndex): bool => $world['fixtures'][$fixtureIndex]['home_goals'] !== null,
        )) {
            return;
        }

        $participants = array_values(array_unique(array_merge(...$cup['entry_rounds'])));
        $participants = $this->seededOrder($participants, (int) $world['base_seed'], $competition);
        $targetSize = 1;
        while ($targetSize * 2 < count($participants)) {
            $targetSize *= 2;
        }
        $matchesRequired = count($participants) - $targetSize;
        $playing = array_slice($participants, 0, $matchesRequired * 2);
        $byes = array_slice($participants, $matchesRequired * 2);
        $roundsRequired = 0;
        for ($remaining = count($participants); $remaining > 1; $remaining = intdiv($remaining + 1, 2)) {
            $roundsRequired++;
        }
        $openingRound = count(self::ROUND_DATES[$competition]) - $roundsRequired + 1;
        if ((int) ($cup['current_round'] ?? 0) !== $openingRound
            || count($fixtureIndexes) !== intdiv(count($playing), 2)) {
            return;
        }

        $currentParticipants = $cup['byes'] ?? [];
        foreach ($fixtureIndexes as $fixtureIndex) {
            $currentParticipants[] = (int) $world['fixtures'][$fixtureIndex]['home_club_key'];
            $currentParticipants[] = (int) $world['fixtures'][$fixtureIndex]['away_club_key'];
        }
        sort($currentParticipants);
        $expectedParticipants = $participants;
        sort($expectedParticipants);
        if ($currentParticipants === $expectedParticipants) {
            return;
        }

        foreach ($fixtureIndexes as $index => $fixtureIndex) {
            $world['fixtures'][$fixtureIndex]['home_club_key'] = $playing[$index * 2];
            $world['fixtures'][$fixtureIndex]['away_club_key'] = $playing[$index * 2 + 1];
        }
        $world['cups'][$competition]['byes'] = $byes;
    }

    /** @param array<string, mixed> $world */
    private function repairLegacyFinalRound(array &$world, string $competition): void
    {
        $finalRound = count(self::ROUND_DATES[$competition]);
        $cup = $world['cups'][$competition];
        $fixtureIndexes = $cup['fixture_indexes'];
        if ((int) ($cup['current_round'] ?? 0) !== $finalRound - 1 || count($fixtureIndexes) !== 1) {
            return;
        }

        $fixtureIndex = (int) $fixtureIndexes[0];
        $fixture = $world['fixtures'][$fixtureIndex];
        if (($fixture['is_final'] ?? false) !== true || $fixture['home_goals'] !== null) {
            return;
        }

        $world['fixtures'][$fixtureIndex]['round'] = $finalRound;
        $world['fixtures'][$fixtureIndex]['date'] = $this->roundDate($world, $competition, $finalRound);
        $world['cups'][$competition]['current_round'] = $finalRound;
        unset($world['cups'][$competition]['rounds'][$finalRound - 1]);
        $world['cups'][$competition]['rounds'][$finalRound] = [$fixtureIndex];
    }

    /** @param array<string, mixed> $world */
    private function repairActiveRoundDates(array &$world, string $competition): void
    {
        $cup = $world['cups'][$competition];
        $fixtureIndexes = $cup['fixture_indexes'];
        if ($fixtureIndexes === [] || ! array_any(
            $fixtureIndexes,
            fn (int $fixtureIndex): bool => $world['fixtures'][$fixtureIndex]['home_goals'] === null,
        )) {
            return;
        }

        $date = $this->roundDate($world, $competition, (int) $cup['current_round']);
        foreach ($fixtureIndexes as $fixtureIndex) {
            $world['fixtures'][$fixtureIndex]['date'] = $date;
        }
    }

    /** @param array<string, mixed> $world */
    public function advanceCompletedRounds(array &$world): void
    {
        $this->ensureInitialDraws($world);
        foreach (array_keys($world['cups']) as $competitionKey) {
            $competition = (string) $competitionKey;
            $cup = $world['cups'][$competition];
            if (($cup['winner'] ?? null) !== null || $cup['fixture_indexes'] === []) {
                continue;
            }
            $fixtures = array_map(fn (int $index): array => $world['fixtures'][$index], $cup['fixture_indexes']);
            if (array_any($fixtures, fn (array $fixture): bool => $fixture['home_goals'] === null)) {
                continue;
            }

            $participants = [];
            foreach ($fixtures as $fixture) {
                $participants[] = (int) $fixture['winner_club_key'];
            }
            foreach ($cup['byes'] as $bye) {
                $participants[] = (int) $bye;
            }
            if (count($participants) === 1) {
                $world['cups'][$competition]['winner'] = $participants[0];
                $world['cups'][$competition]['fixture_indexes'] = [];
                $this->records->recordCupWinner($world, $competition, $participants[0]);

                continue;
            }

            $this->scheduleRound($world, $competition, (int) $cup['current_round'] + 1, $participants, []);
        }
    }

    /** @param array<string, mixed> $fixture */
    public function isFinal(array $fixture): bool
    {
        $competition = (string) ($fixture['competition'] ?? '');

        if (in_array($competition, [EuropeanCompetitionScheduler::EuropeanCup, EuropeanCompetitionScheduler::CupWinnersCup, EuropeanCompetitionScheduler::UefaCup], true)) {
            return ($fixture['is_final'] ?? false) === true;
        }

        return isset(self::ROUND_DATES[$competition])
            && (int) ($fixture['round'] ?? 0) === count(self::ROUND_DATES[$competition])
            && ($fixture['is_final'] ?? false) === true;
    }

    /** @param array<string, mixed> $fixture */
    public function isWatchableFinal(array $fixture): bool
    {
        $competition = (string) ($fixture['competition'] ?? '');

        return $this->isFinal($fixture)
            && ! in_array($competition, [EuropeanCompetitionScheduler::CupWinnersCup, EuropeanCompetitionScheduler::UefaCup], true);
    }

    /**
     * @param  array<string, mixed>  $world
     * @return list<array{round: int, date: string}>
     */
    public function reservedRounds(array $world, string $competition): array
    {
        if (! isset(self::ROUND_DATES[$competition])) {
            return [];
        }

        return array_map(
            fn (int $round): array => [
                'round' => $round,
                'date' => $this->roundDate($world, $competition, $round),
            ],
            range(1, count(self::ROUND_DATES[$competition])),
        );
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<int>  $participants
     * @param  list<int>  $byes
     */
    private function scheduleRound(array &$world, string $competition, int $round, array $participants, array $byes): void
    {
        $fixtureIndexes = [];
        $isFinal = $round === count(self::ROUND_DATES[$competition])
            && count($participants) === 2
            && $byes === [];
        for ($index = 0; $index < count($participants); $index += 2) {
            $fixtureIndexes[] = count($world['fixtures']);
            $world['fixtures'][] = [
                'competition' => $competition,
                'round' => $round,
                'date' => $this->roundDate($world, $competition, $round),
                'home_club_key' => $participants[$index],
                'away_club_key' => $participants[$index + 1],
                'home_goals' => null,
                'away_goals' => null,
                'winner_club_key' => null,
                'knockout' => true,
                'is_final' => $isFinal,
            ];
        }

        $world['cups'][$competition]['current_round'] = $round;
        $world['cups'][$competition]['fixture_indexes'] = $fixtureIndexes;
        $world['cups'][$competition]['byes'] = $byes;
        $world['cups'][$competition]['rounds'][$round] = $fixtureIndexes;
    }

    /** @param array<string, mixed> $world */
    private function roundDate(array $world, string $competition, int $round): string
    {
        $season = (int) ($world['calendar']['season'] ?? 1);
        $monthDay = self::ROUND_DATES[$competition][$round - 1];
        $year = (int) substr($monthDay, 0, 2) < 7 ? 2026 + $season : 2025 + $season;

        return $year.'-'.$monthDay;
    }

    /** @param list<int> $participants
     * @return list<int>
     */
    private function seededOrder(array $participants, int $baseSeed, string $competition): array
    {
        $random = SeededRandom::named($baseSeed, 'cup-draw-'.$competition);
        for ($index = count($participants) - 1; $index > 0; $index--) {
            $swap = $random->between(0, $index);
            [$participants[$index], $participants[$swap]] = [$participants[$swap], $participants[$index]];
        }

        return array_values($participants);
    }
}
