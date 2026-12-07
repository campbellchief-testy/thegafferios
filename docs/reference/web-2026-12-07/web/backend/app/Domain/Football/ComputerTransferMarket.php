<?php

namespace App\Domain\Football;

final class ComputerTransferMarket
{
    public function __construct(private readonly TransferDestination $destinations) {}

    /**
     * @param  array<string, mixed>  $world
     * @return list<array{player_key: int, player_name: string, position: string, from_club_key: int, from_club: string, to_club_key: int, to_club: string, amount_minor_units: int}>
     */
    public function process(array &$world): array
    {
        $marketTick = (int) $world['economy']['market_tick'];
        $rng = SeededRandom::named((int) $world['base_seed'], 'computer-transfers-'.$marketTick);
        $targetCount = $rng->between(1, 3);
        $transfers = [];
        $remainingBudgets = [];

        for ($attempt = 0; $attempt < 60 && count($transfers) < $targetCount; $attempt++) {
            $candidates = $this->transferCandidates($world);
            if ($candidates === []) {
                break;
            }
            $playerIndex = $candidates[$rng->between(0, count($candidates) - 1)];
            $player = $world['players'][$playerIndex];
            $buyers = $this->eligibleBuyers($world, $player, $remainingBudgets);
            if ($buyers === []) {
                $world['players'][$playerIndex]['last_transfer_tick'] = $marketTick;

                continue;
            }

            $buyingClubKey = $buyers[$rng->between(0, count($buyers) - 1)];
            $sellingClubKey = (int) $player['club_key'];
            $amount = PlayerValuation::forPlayer($player);
            $remainingBudgets[$buyingClubKey] = ($remainingBudgets[$buyingClubKey]
                ?? ClubFinancialPackage::forClub($world, $buyingClubKey)['available_transfer_funds_minor_units']) - $amount;
            $world['players'][$playerIndex]['club_key'] = $buyingClubKey;
            $world['players'][$playerIndex]['listed'] = false;
            $world['players'][$playerIndex]['last_transfer_tick'] = $marketTick;
            $world['players'][$playerIndex]['contract']['expires_tick'] = max(
                (int) ($world['players'][$playerIndex]['contract']['expires_tick'] ?? 0),
                ContractClock::expiryAfterYears($world, 3),
            );

            $transfers[] = [
                'player_key' => (int) $player['player_key'],
                'player_name' => (string) $player['name'],
                'position' => (string) $player['position'],
                'from_club_key' => $sellingClubKey,
                'from_club' => (string) $world['clubs'][$sellingClubKey]['name'],
                'to_club_key' => $buyingClubKey,
                'to_club' => (string) $world['clubs'][$buyingClubKey]['name'],
                'amount_minor_units' => $amount,
            ];

            if ($rng->between(1, 100) <= 60) {
                $this->listDisplacedPlayer($world, $buyingClubKey, (string) $player['position'], (int) $player['player_key'], $rng);
            }
        }

        return $transfers;
    }

    /**
     * @param  array<string, mixed>  $world
     * @return list<int>
     */
    private function transferCandidates(array $world): array
    {
        $humanClubKey = (int) $world['human_club_key'];
        $marketTick = (int) $world['economy']['market_tick'];
        $squadSizes = array_count_values(array_map(
            fn (array $player): int => (int) $player['club_key'],
            $world['players'],
        ));

        return array_keys(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] !== $humanClubKey
                && (int) $player['age'] >= 18
                && (int) ($player['last_transfer_tick'] ?? -1) !== $marketTick
                && ! (($player['seeded_ai_contract_departure'] ?? false) === true
                    && (int) ($player['contract']['expires_tick'] ?? PHP_INT_MAX) <= ContractClock::GAMES_PER_YEAR)
                && ($squadSizes[(int) $player['club_key']] ?? 0) > 15,
        ));
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $player
     * @param  array<int, int>  $remainingBudgets
     * @return list<int>
     */
    private function eligibleBuyers(array $world, array $player, array $remainingBudgets): array
    {
        $humanClubKey = (int) $world['human_club_key'];
        $valuation = PlayerValuation::forPlayer($player);
        $weeklyWage = (int) ($player['contract']['weekly_wage_minor_units'] ?? PlayerWage::forPlayer($player));

        return array_values(array_map(
            'intval',
            array_filter(array_keys($world['clubs']), function (int|string $clubKey) use ($world, $player, $remainingBudgets, $humanClubKey, $valuation, $weeklyWage): bool {
                $clubKey = (int) $clubKey;
                if ($clubKey === $humanClubKey || ! $this->destinations->playerWillConsider($world, $player, $clubKey)) {
                    return false;
                }
                $finances = ClubFinancialPackage::forClub($world, $clubKey);
                $availableTransferFunds = $remainingBudgets[$clubKey] ?? $finances['available_transfer_funds_minor_units'];

                return $valuation <= $availableTransferFunds
                    && $weeklyWage <= max(0, $finances['available_wage_budget_minor_units']);
            }),
        ));
    }

    /** @param array<string, mixed> $world */
    private function listDisplacedPlayer(array &$world, int $clubKey, string $position, int $newPlayerKey, SeededRandom $rng): void
    {
        $candidates = array_keys(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === $clubKey
                && (int) $player['player_key'] !== $newPlayerKey
                && (int) $player['age'] >= 18
                && (string) $player['position'] === $position,
        ));
        if ($candidates === []) {
            return;
        }

        $world['players'][$candidates[$rng->between(0, count($candidates) - 1)]]['listed'] = true;
    }
}
