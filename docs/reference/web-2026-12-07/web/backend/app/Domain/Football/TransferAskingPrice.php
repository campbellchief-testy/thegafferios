<?php

namespace App\Domain\Football;

final class TransferAskingPrice
{
    public const MAXIMUM_OFFER_PERCENT = 300;

    /**
     * @param  array<string, mixed>  $player
     * @param  array<string, mixed>  $sellingClub
     */
    public static function forPlayer(array $player, array $sellingClub, int $contractTick): int
    {
        $valuation = PlayerValuation::forPlayer($player);
        if (($player['listed'] ?? false) === true) {
            return $valuation;
        }

        $agePremium = match (true) {
            (int) $player['age'] <= 21 => 35,
            (int) $player['age'] <= 25 => 30,
            (int) $player['age'] <= 29 => 25,
            (int) $player['age'] <= 32 => 15,
            default => 10,
        };
        $gamesRemaining = max(0, (int) ($player['contract']['expires_tick'] ?? $contractTick) - $contractTick);
        $contractYears = (int) ceil($gamesRemaining / ContractClock::GAMES_PER_YEAR);
        $contractPremium = match (true) {
            $contractYears >= 4 => 15,
            $contractYears === 3 => 10,
            $contractYears === 2 => 5,
            default => 0,
        };
        $reputationPremium = match ((string) ($sellingClub['reputation'] ?? 'Local')) {
            'World' => 15,
            'Continental' => 10,
            'National' => 5,
            default => 0,
        };

        return intdiv($valuation * (100 + $agePremium + $contractPremium + $reputationPremium), 100);
    }

    /** @param array<string, mixed> $player */
    public static function maximumOffer(array $player): int
    {
        return intdiv(
            PlayerValuation::forPlayer($player) * self::MAXIMUM_OFFER_PERCENT,
            100,
        );
    }
}
