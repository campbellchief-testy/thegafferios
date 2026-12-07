<?php

namespace App\Domain\Football;

use App\Infrastructure\GameData\GameDataRepository;

final class WorldFactory
{
    private const SEASON_ONE_EXPIRING_CONTRACTS = 25;

    private const POSITIONS = [Position::Goalkeeper, Position::Goalkeeper, Position::LeftBack, Position::LeftBack, Position::RightBack, Position::RightBack, Position::CentreBack, Position::CentreBack, Position::CentreBack, Position::LeftMidfield, Position::DefensiveMidfield, Position::CentreMidfield, Position::CentreMidfield, Position::RightMidfield, Position::AttackingMidfield, Position::LeftWing, Position::RightWing, Position::CentreForward, Position::Striker, Position::Striker];

    private const DIVISIONS = ['Premier League', 'Championship', 'League One', 'League Two', 'Euro Super League'];

    public function __construct(
        private readonly GameDataRepository $repository,
        private readonly CupScheduler $cups,
        private readonly EuropeanCompetitionScheduler $europe,
    ) {}

    /** @return array<string, mixed> */
    public function create(int $baseSeed, string $humanClubName = 'My Club', string $country = 'England'): array
    {
        $bundle = $this->repository->current();
        $clubNames = [];
        foreach (self::DIVISIONS as $division) {
            foreach ($bundle['clubs'][$division] as $sourceName) {
                $clubNames[] = [$sourceName, (string) ($bundle['club_metadata'][$sourceName]['admin_name'] ?? $sourceName), $division];
            }
        }
        foreach ($bundle['non_league']['England'] as $sourceName) {
            $clubNames[] = [$sourceName, (string) ($bundle['club_metadata'][$sourceName]['admin_name'] ?? $sourceName), 'English non-league'];
        }
        foreach ($bundle['non_league']['Europe'] as $sourceName) {
            $clubNames[] = [$sourceName, (string) ($bundle['club_metadata'][$sourceName]['admin_name'] ?? $sourceName), 'European non-league'];
        }
        $humanClubKey = array_search($humanClubName, array_column($clubNames, 1), true);
        $usesCustomClubName = $humanClubKey === false;
        $humanClubKey = $usesCustomClubName ? 0 : (int) $humanClubKey;
        $seasonOneExpiryPlan = $this->seasonOneExpiryPlan(
            $baseSeed,
            $clubNames,
            $bundle['squads'],
        );

        $clubs = [];
        $players = [];
        foreach ($clubNames as $clubKey => [$sourceName, $displayName, $division]) {
            $divisionIndex = array_search($division, [...self::DIVISIONS, 'English non-league', 'European non-league'], true);
            $position = $this->divisionPosition($clubs, $division);
            $sourceSquad = $bundle['squads'][$sourceName];
            $startingAbilities = array_column(array_slice($sourceSquad, 0, 11), 'maximum_ability');
            $strength = max(32, min(240, intdiv(array_sum($startingAbilities), count($startingAbilities))));
            $name = $usesCustomClubName && $clubKey === $humanClubKey ? $humanClubName : $displayName;
            $clubCountry = ClubCountry::resolve(
                (string) $bundle['club_metadata'][$sourceName]['country'],
                $sourceSquad,
            );
            $reputation = (string) ($bundle['club_metadata'][$sourceName]['admin_reputation']
                ?? ClubReputation::initial($sourceName, $division, $position, $strength)->value);
            $stadiumCapacity = match ($sourceName) {
                'Rangers' => 50000,
                'Celtic' => 60000,
                default => max(2500, 42000 - min((int) $divisionIndex, 4) * 7000 - $position * 275),
            };
            $clubs[] = [
                'club_key' => $clubKey, 'name' => $name, 'source_name' => $sourceName,
                'country' => $clubCountry, 'division' => $division, 'reputation' => $reputation,
                'strength' => $strength, 'stadium_capacity' => $stadiumCapacity,
                'chairman_profile' => ChairmanProfile::forClub($sourceName, $reputation, $clubKey),
                'default_formation' => (string) ($bundle['club_metadata'][$sourceName]['default_formation'] ?? '4-4-2-standard'),
                'default_tactics' => TeamTactics::normalize($bundle['club_metadata'][$sourceName]['default_tactics'] ?? []),
                'opening_transfer_budget_minor_units' => $bundle['club_metadata'][$sourceName]['admin_opening_transfer_budget_minor_units'] ?? null,
            ];
            $seasonOneExpiry = $seasonOneExpiryPlan[$clubKey] ?? null;
            foreach ($sourceSquad as $slot => $sourcePlayer) {
                $playerKey = $clubKey * 20 + $slot;
                $rng = new SeededRandom(0x1337 + $playerKey * 97);
                $ability = (int) $sourcePlayer['maximum_ability'];
                $positionValue = Position::tryFrom((string) ($sourcePlayer['seed_position'] ?? ''))
                    ?? self::POSITIONS[$slot];
                $assessmentSeed = (int) $sourcePlayer['database_code'];
                $player = [
                    'player_key' => $playerKey, 'club_key' => $clubKey,
                    'source_player_id' => (int) $sourcePlayer['source_player_id'],
                    'name' => (string) $sourcePlayer['name'], 'source_name' => (string) $sourcePlayer['source_name'],
                    'country' => (string) $sourcePlayer['country'],
                    'position' => $positionValue->value,
                    'proficiency' => PlayerProficiency::Natural->value,
                    'preferred_foot' => in_array($positionValue, [Position::LeftBack, Position::LeftMidfield, Position::LeftWing], true) ? PreferredFoot::Left->value : PreferredFoot::Right->value,
                    'age' => (int) $sourcePlayer['age'], 'ability' => $ability,
                    'maximum_ability' => $ability,
                    'database_code' => (int) $sourcePlayer['database_code'],
                    'skill_tier' => (int) $sourcePlayer['skill_tier'],
                    'skill_variant' => (int) $sourcePlayer['skill_variant'],
                    'legacy_profile_selector' => (int) $sourcePlayer['skill_variant'] + 1,
                    'development_code' => (int) $sourcePlayer['development_code'],
                    'inferred_ability' => (bool) $sourcePlayer['inferred_ability'],
                    'skill' => PlayerSkill::fromRating(PlayerSkill::observedRating($ability, $assessmentSeed, 0, 128 + $slot % 17, 124 + $slot % 13))->value,
                    'potential' => max($ability, min(255, (int) ($sourcePlayer['potential_ability'] ?? $ability + ((int) $sourcePlayer['development_code'] % 16)))),
                    'fitness' => 210 + $slot % 46, 'form' => 128 + $slot % 17,
                    'confidence' => 124 + $slot % 13, 'registered' => true,
                    'assessment_seed' => $assessmentSeed,
                    'contract' => [
                        'expires_tick' => $this->initialContractExpiryTick(
                            $clubKey,
                            $slot,
                            $seasonOneExpiry['slot'] ?? null,
                        ),
                        'weekly_wage_minor_units' => PlayerWage::forPlayer([
                            'age' => (int) $sourcePlayer['age'],
                            'ability' => $ability,
                            'skill' => PlayerSkill::fromRating(PlayerSkill::observedRating($ability, $assessmentSeed, 0, 128 + $slot % 17, 124 + $slot % 13))->value,
                        ]),
                        'promised_role' => $slot < 11 ? 'First team' : 'Squad player',
                        'renewal_cooldown_until_tick' => null,
                        ...((int) $sourcePlayer['age'] < 18 ? ['youth_contract' => true] : []),
                    ],
                    'listed' => $clubKey !== $humanClubKey && $playerKey % 7 === 0,
                    'last_transfer_tick' => null,
                    ...($seasonOneExpiry !== null
                        && $slot === $seasonOneExpiry['slot']
                        && $seasonOneExpiry['will_leave']
                            ? ['seeded_ai_contract_departure' => true]
                            : []),
                ];
                $player['attributes'] = is_array($sourcePlayer['attributes'] ?? null)
                    ? PlayerAttributes::compactProfile($sourcePlayer['attributes'])
                    : PlayerAttributes::compact($player);
                $players[] = $player;
            }
        }

        $divisions = [];
        $fixtures = [];
        foreach (self::DIVISIONS as $divisionName) {
            $keys = array_values(array_map(
                fn (array $club): int => (int) $club['club_key'],
                array_filter($clubs, fn (array $club): bool => $club['division'] === $divisionName),
            ));
            $divisionCountry = $divisionName === 'Euro Super League' ? 'Europe' : 'England';
            $divisions[] = ['name' => $divisionName, 'country' => $divisionCountry, 'clubs' => $keys];
            $fixtures = array_merge($fixtures, $this->fixtures($divisionName, $keys));
        }
        $friendlyPool = array_values(array_filter(array_keys($clubs), fn (int $clubKey): bool => $clubKey !== $humanClubKey));
        $friendlyRng = SeededRandom::named($baseSeed, 'friendlies');
        $friendlies = [];
        while (count($friendlies) < 4) {
            $candidate = $friendlyPool[$friendlyRng->between(0, count($friendlyPool) - 1)];
            if (! in_array($candidate, $friendlies, true)) {
                $friendlies[] = $candidate;
            }
        }
        $humanStrength = $clubs[$humanClubKey]['strength'];
        $replacementPool = array_values(array_map(
            fn (array $club): int => $club['club_key'],
            array_filter($clubs, fn (array $club): bool => $club['club_key'] !== $humanClubKey && $club['strength'] <= $humanStrength),
        ));
        $humanDivisionIndex = array_find_key($divisions, fn (array $division): bool => in_array($humanClubKey, $division['clubs'], true));
        if (! is_int($humanDivisionIndex)) {
            throw new \UnexpectedValueException('The managed club must belong to a playable division.');
        }
        $divisionClubKeys = $divisions[$humanDivisionIndex]['clubs'];
        $divisionPosition = ClubFinancialPackage::initialDivisionRank(
            $clubs,
            $humanClubKey,
            (string) $divisions[$humanDivisionIndex]['name'],
        ) - 1;
        $overallPosition = ClubFinancialPackage::initialOverallRank($clubs, $humanClubKey) - 1;
        $transferBudget = is_int($clubs[$humanClubKey]['opening_transfer_budget_minor_units'])
            ? $clubs[$humanClubKey]['opening_transfer_budget_minor_units']
            : $this->openingTransferBudget(
                (string) $divisions[$humanDivisionIndex]['name'],
                $divisionPosition + 1,
                count($divisionClubKeys),
                $overallPosition + 1,
                count($clubs),
            );
        $openingCash = intdiv($transferBudget * 3, 2);
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) $player['contract']['weekly_wage_minor_units'],
            array_filter($players, fn (array $player): bool => (int) $player['club_key'] === $humanClubKey),
        ));
        $wageBudget = intdiv($weeklyPayroll * 23, 20);
        $overdraftLimit = ClubOverdraft::limitForClub([
            'base_seed' => $baseSeed,
            'clubs' => $clubs,
        ], $humanClubKey);

        $world = [
            'game_data_version' => $bundle['version'], 'game_data_checksum' => $bundle['checksum'],
            'match_ruleset' => 'legacy_reconstructed_v1',
            'country' => $country,
            'base_seed' => $baseSeed, 'rng_streams' => [
                'world' => SeededRandom::named($baseSeed, 'world')->state(),
                'fixtures' => SeededRandom::named($baseSeed, 'fixtures')->state(),
                'results' => SeededRandom::named($baseSeed, 'results')->state(),
            ],
            'calendar' => ['tick' => 0, 'contract_tick' => 0, 'season' => 1, 'week' => 1, 'stage' => 'pre-season', 'friendly_club_key' => $humanClubKey, 'friendly_opponents' => $friendlies, 'friendly_results' => [], 'replacement_friendly_pool' => $replacementPool],
            'human_club_key' => $humanClubKey, 'clubs' => $clubs, 'players' => $players,
            'divisions' => $divisions, 'fixtures' => $fixtures,
            'tables' => array_map(fn (int $clubKey): array => ['club_key' => $clubKey, 'played' => 0, 'won' => 0, 'drawn' => 0, 'lost' => 0, 'goals_for' => 0, 'goals_against' => 0, 'points' => 0], array_merge(...array_column($divisions, 'clubs'))),
            'cups' => [
                'FA Cup' => ['entry_rounds' => [$this->clubKeysForDivision($clubs, 'English non-league'), $divisions[3]['clubs'], $divisions[2]['clubs'], $divisions[1]['clubs'], $divisions[0]['clubs']], 'winner' => null],
                'League Cup' => ['entry_rounds' => [$divisions[3]['clubs'], $divisions[2]['clubs'], $divisions[1]['clubs'], $divisions[0]['clubs']], 'winner' => null],
            ],
            'playoffs' => ['Championship' => null, 'League One' => null, 'League Two' => null],
            'national_exchange' => ['promoted' => null, 'relegated' => null],
            'economy' => [
                'financial_model_version' => 2,
                'cash_minor_units' => $openingCash,
                'transfer_budget_minor_units' => $transferBudget,
                'base_wage_budget_minor_units' => $wageBudget,
                'wage_budget_minor_units' => $wageBudget,
                'overdraft_limit_minor_units' => $overdraftLimit,
                'embargo' => false,
                'overdraft_review' => [
                    'active' => false,
                    'listed_player_count' => 0,
                    'warning' => null,
                ],
                'registration_limit' => 25,
                'market_tick' => 0,
                'pending_bids' => [],
                'incoming_offers' => [[
                    'offer_key' => 'opening-offer', 'player_key' => $humanClubKey * 20 + 19,
                    'club_key' => $humanClubKey === 0 ? 1 : 0,
                    'amount_minor_units' => 360000000, 'status' => 'pending',
                ]],
                'free_agents' => [[
                    'free_agent_key' => 'fa-1', 'name' => 'Jamie Mercer', 'country' => 'England', 'position' => Position::CentreMidfield->value,
                    'age' => 25, 'skill' => PlayerSkill::Good->value, 'ability' => 142,
                    'former_club_reputation' => 'National',
                    'weekly_wage_minor_units' => 1250000, 'compensation_minor_units' => 0,
                ], [
                    'free_agent_key' => 'fa-2', 'name' => 'Robin Vale', 'country' => 'England', 'position' => Position::CentreBack->value,
                    'age' => 21, 'skill' => PlayerSkill::VeryGood->value, 'ability' => 166,
                    'former_club_reputation' => 'Continental',
                    'weekly_wage_minor_units' => 1900000, 'compensation_minor_units' => 35000000,
                ]],
                'ledger' => [[
                    'tick' => 0, 'category' => 'opening-balance', 'amount_minor_units' => $openingCash,
                    'balance_minor_units' => $openingCash, 'description' => 'Opening club balance',
                ]],
                'transfer_history' => [],
            ],
        ];
        foreach ($world['economy']['free_agents'] as $index => &$freeAgent) {
            $freeAgent['assessment_seed'] = 200 + $index;
            $freeAgent['skill_variant'] = $freeAgent['assessment_seed'] & 15;
            $freeAgent['attributes'] = PlayerAttributes::compact($freeAgent);
        }
        unset($freeAgent);
        $this->cups->ensureInitialDraws($world);
        $this->europe->initialize($world);

        return $world;
    }

    private function openingTransferBudget(string $division, int $position, int $divisionSize, int $overallPosition, int $overallSize): int
    {
        return ClubFinancialPackage::openingTransferBudget(
            $division,
            $position,
            $divisionSize,
            $overallPosition,
            $overallSize,
        );
    }

    private function initialContractExpiry(int $clubKey, int $slot, ?int $seasonOneSlot): int
    {
        if ($slot === $seasonOneSlot) {
            return 1;
        }

        $seasonTwoCount = 1 + (($clubKey * 3 + 1) % 4);
        $seasonTwoSlot = $slot - ($seasonOneSlot !== null && $slot > $seasonOneSlot ? 1 : 0);

        return match (true) {
            $seasonTwoSlot < $seasonTwoCount => 2,
            default => 3 + (($clubKey + $slot) % 3),
        };
    }

    /**
     * @param  list<array{0: string, 1: string, 2: string}>  $clubNames
     * @param  array<string, list<array<string, mixed>>>  $squads
     * @return array<int, array{slot: int, will_leave: bool}>
     */
    private function seasonOneExpiryPlan(int $baseSeed, array $clubNames, array $squads): array
    {
        $selectedClubKeys = array_map(
            fn (int $index): int => (int) round($index * (count($clubNames) - 1) / (self::SEASON_ONE_EXPIRING_CONTRACTS - 1)),
            range(0, self::SEASON_ONE_EXPIRING_CONTRACTS - 1),
        );
        $positions = Position::cases();
        $repeatedPositions = $positions;
        $random = SeededRandom::named($baseSeed, 'season-one-contract-expiries');
        array_splice($repeatedPositions, $random->between(0, count($repeatedPositions) - 1), 1);
        $profiles = [];
        foreach ($positions as $index => $position) {
            $profiles[] = [
                'position' => $position,
                'ability_band' => $index % 3,
                'will_leave' => true,
            ];
        }
        foreach ($repeatedPositions as $index => $position) {
            $profiles[] = [
                'position' => $position,
                'ability_band' => ($index + 1) % 3,
                'will_leave' => false,
            ];
        }
        for ($index = count($profiles) - 1; $index > 0; $index--) {
            $swapIndex = $random->between(0, $index);
            [$profiles[$index], $profiles[$swapIndex]] = [$profiles[$swapIndex], $profiles[$index]];
        }

        $plan = [];
        foreach ($selectedClubKeys as $index => $clubKey) {
            $sourceName = (string) $clubNames[$clubKey][0];
            $profile = $profiles[$index];
            $plan[$clubKey] = [
                'slot' => $this->seasonOneExpirySlotForProfile(
                    $squads[$sourceName],
                    $profile['position'],
                    $profile['ability_band'],
                    $random,
                ),
                'will_leave' => $profile['will_leave'],
            ];
        }

        return $plan;
    }

    /**
     * @param  list<array<string, mixed>>  $sourceSquad
     */
    private function seasonOneExpirySlotForProfile(
        array $sourceSquad,
        Position $targetPosition,
        int $abilityBand,
        SeededRandom $random,
    ): int {
        $adultCandidates = [];
        foreach ($sourceSquad as $slot => $sourcePlayer) {
            if ((int) $sourcePlayer['age'] < 18) {
                continue;
            }
            $position = Position::tryFrom((string) ($sourcePlayer['seed_position'] ?? ''))
                ?? self::POSITIONS[$slot];
            $adultCandidates[] = [
                'slot' => $slot,
                'position' => $position,
                'ability' => (int) $sourcePlayer['maximum_ability'],
            ];
        }
        $candidates = array_values(array_filter(
            $adultCandidates,
            fn (array $candidate): bool => $candidate['position'] === $targetPosition,
        ));
        if ($candidates === []) {
            $targetFamily = $this->positionFamily($targetPosition);
            $candidates = array_values(array_filter(
                $adultCandidates,
                fn (array $candidate): bool => $this->positionFamily($candidate['position']) === $targetFamily,
            ));
        }
        if ($candidates === []) {
            $candidates = $adultCandidates;
        }
        usort($candidates, fn (array $left, array $right): int => $left['ability'] <=> $right['ability']);
        $bandStart = (int) floor(count($candidates) * $abilityBand / 3);
        $bandEnd = max($bandStart + 1, (int) ceil(count($candidates) * ($abilityBand + 1) / 3));
        $bandCandidates = array_slice($candidates, $bandStart, $bandEnd - $bandStart);
        $selected = $bandCandidates[$random->between(0, count($bandCandidates) - 1)];

        return (int) $selected['slot'];
    }

    private function positionFamily(Position $position): string
    {
        return match ($position) {
            Position::Goalkeeper => 'goalkeeper',
            Position::LeftBack, Position::RightBack => 'full-back',
            Position::CentreBack => 'centre-back',
            Position::LeftMidfield, Position::RightMidfield, Position::LeftWing, Position::RightWing => 'wide',
            Position::CentreMidfield, Position::DefensiveMidfield, Position::AttackingMidfield => 'midfield',
            Position::CentreForward, Position::Striker => 'forward',
        };
    }

    private function initialContractExpiryTick(int $clubKey, int $slot, ?int $seasonOneSlot): int
    {
        $season = $this->initialContractExpiry($clubKey, $slot, $seasonOneSlot);

        return ($season - 1) * ContractClock::GAMES_PER_YEAR + 12 + (($clubKey * 13 + $slot * 7) % 40);
    }

    /** @param list<array<string, mixed>> $clubs */
    private function divisionPosition(array $clubs, string $division): int
    {
        return count(array_filter($clubs, fn (array $club): bool => $club['division'] === $division)) + 1;
    }

    /** @param list<array<string, mixed>> $clubs
     * @return list<int>
     */
    private function clubKeysForDivision(array $clubs, string $division): array
    {
        return array_values(array_map(
            fn (array $club): int => (int) $club['club_key'],
            array_filter($clubs, fn (array $club): bool => $club['division'] === $division),
        ));
    }

    /** @param list<int> $teamKeys
     * @return list<array<string, mixed>>
     */
    private function fixtures(string $competition, array $teamKeys): array
    {
        $rotation = $teamKeys;
        $rounds = [];
        for ($round = 0; $round < count($rotation) - 1; $round++) {
            for ($match = 0; $match < count($rotation) / 2; $match++) {
                $left = $rotation[$match];
                $right = $rotation[count($rotation) - 1 - $match];
                if (($round + $match) % 2 === 1) {
                    [$left, $right] = [$right, $left];
                }
                $rounds[] = ['competition' => $competition, 'round' => $round + 1, 'date' => (new \DateTimeImmutable('2026-08-08'))->modify("+{$round} weeks")->format('Y-m-d'), 'home_club_key' => $left, 'away_club_key' => $right, 'home_goals' => null, 'away_goals' => null];
            }
            $rotation = [$rotation[0], $rotation[count($rotation) - 1], ...array_slice($rotation, 1, -1)];
        }
        $return = [];
        $roundCount = count($teamKeys) - 1;
        foreach ($rounds as $fixture) {
            $return[] = $fixture;
            $return[] = array_merge($fixture, ['round' => $fixture['round'] + $roundCount, 'date' => (new \DateTimeImmutable($fixture['date']))->modify("+{$roundCount} weeks")->format('Y-m-d'), 'home_club_key' => $fixture['away_club_key'], 'away_club_key' => $fixture['home_club_key']]);
        }

        return $return;
    }
}
