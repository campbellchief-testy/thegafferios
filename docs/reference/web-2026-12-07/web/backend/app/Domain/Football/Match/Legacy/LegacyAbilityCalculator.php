<?php

namespace App\Domain\Football\Match\Legacy;

final class LegacyAbilityCalculator
{
    public function abilityLimit(
        int $playerAbilityComponent,
        int $teamByte33,
        int $teamByte36,
        int $referencedPlayerRuntimeByte5,
    ): int {
        $effectiveTeamByte36 = $teamByte36 === 0 ? $referencedPlayerRuntimeByte5 : $teamByte36;
        $teamContext = 193 - $teamByte33 - $effectiveTeamByte36;

        return min($playerAbilityComponent + 1, $teamContext + 80);
    }

    public function effectiveActionStrength(
        int $baseAttribute,
        int $abilityLimit,
        int $contextualFactor,
        bool $impaired = false,
        int $liveBonus = 0,
        bool $bonusEnabledForAction = false,
        bool $firstSideBoost = false,
    ): int {
        $raw = ($baseAttribute * $abilityLimit) >> 5;
        if ($impaired) {
            $raw >>= 1;
        }

        $effective = (($contextualFactor * $raw) >> 8) + ($raw >> 2);
        if ($bonusEnabledForAction) {
            $effective += $liveBonus;
        }
        if ($firstSideBoost) {
            $effective += $effective >> 4;
        }

        return max($effective, 1);
    }
}
