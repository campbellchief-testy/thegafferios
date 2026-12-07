<?php

namespace App\Domain\Football;

final class TransferDestination
{
    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    public function playerWillConsider(array $world, array $player, int $buyingClubKey): bool
    {
        $sellingClubKey = (int) $player['club_key'];
        if ((int) $player['age'] < 18
            || $buyingClubKey === $sellingClubKey
            || ! isset($world['clubs'][$sellingClubKey], $world['clubs'][$buyingClubKey])) {
            return false;
        }

        $sellingClub = $world['clubs'][$sellingClubKey];
        $buyingClub = $world['clubs'][$buyingClubKey];
        $sellingStanding = $this->reputationStanding((string) ($sellingClub['reputation'] ?? ''));
        $buyingStanding = $this->reputationStanding((string) ($buyingClub['reputation'] ?? ''));
        $ambition = max(0, min(100, (int) ($buyingClub['chairman_profile']['ambition'] ?? 50)));
        $careerExtensionMove = (int) $player['age'] >= 28;

        if (! $careerExtensionMove && $buyingStanding < $sellingStanding - 1) {
            return false;
        }
        if (! $careerExtensionMove && $buyingStanding === $sellingStanding - 1 && $ambition < 60) {
            return false;
        }

        $normalAbilityCeiling = match ($buyingStanding) {
            6 => 255,
            5 => 220,
            4 => 185,
            3 => 160,
            2 => 135,
            1 => 110,
            default => 85,
        };
        $ambitionBonus = max(0, intdiv($ambition - 40, 4));

        return (int) $player['ability'] <= min(255, $normalAbilityCeiling + $ambitionBonus);
    }

    private function reputationStanding(string $reputation): int
    {
        return match (ClubReputation::tryFrom($reputation)) {
            ClubReputation::World => 6,
            ClubReputation::Continental => 5,
            ClubReputation::National => 4,
            ClubReputation::Regional => 3,
            ClubReputation::Local => 2,
            ClubReputation::Obscure => 1,
            default => 0,
        };
    }
}
