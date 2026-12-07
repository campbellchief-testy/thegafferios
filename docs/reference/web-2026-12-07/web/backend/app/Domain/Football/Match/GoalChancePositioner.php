<?php

namespace App\Domain\Football\Match;

final class GoalChancePositioner
{
    private const PENALTY_AREA_DEPTH_CM = 1650;

    private const PENALTY_AREA_MIN_Y_CM = 1380;

    private const PENALTY_AREA_MAX_Y_CM = 5420;

    /**
     * @param  array<string, mixed>  $action
     * @return array{x: int, y: int, inside_box: bool}
     */
    public function origin(array $action, int $attackDirection): array
    {
        $actionId = (string) ($action['action_id'] ?? '');
        $playerName = (string) ($action['player_name'] ?? '');
        $goalType = GoalType::tryFrom((string) ($action['chance_type'] ?? $action['goal_type'] ?? ''));
        if ($goalType === GoalType::Penalty) {
            return [
                'x' => $attackDirection === 1 ? Pitch::LENGTH_CM - 1100 : 1100,
                'y' => 3400,
                'inside_box' => true,
            ];
        }
        if ($goalType?->isDirectFreeKick()) {
            $leftY = $attackDirection === 1 ? 1850 : Pitch::WIDTH_CM - 1850;
            $rightY = Pitch::WIDTH_CM - $leftY;
            $y = match ($goalType) {
                GoalType::DirectFreeKickLeft => $leftY,
                GoalType::DirectFreeKickRight => $rightY,
                default => 3400,
            };

            return [
                'x' => $attackDirection === 1 ? Pitch::LENGTH_CM - 2050 : 2050,
                'y' => $y,
                'inside_box' => false,
            ];
        }
        $sequence = (int) preg_replace('/\D+/', '', $actionId);
        $distributionSlot = $sequence > 0
            ? $sequence % 5
            : $this->unsignedHash($actionId) % 5;
        $insideBox = $distributionSlot !== 0;
        $variation = $this->unsignedHash($actionId.'|'.$playerName);
        if (in_array($goalType, [
            GoalType::CrossFromLeft,
            GoalType::CrossFromRight,
            GoalType::LeftWingOverlap,
            GoalType::RightWingOverlap,
            GoalType::LongBall,
        ], true)) {
            $insideBox = true;
        }
        $distanceFromGoal = $insideBox
            ? 650 + ($variation % 900)
            : 1900 + ($variation % 1400);
        $y = $insideBox
            ? 1500 + (intdiv($variation, 11) % 3800)
            : 1050 + (intdiv($variation, 11) % 4700);

        return [
            'x' => $attackDirection === 1 ? Pitch::LENGTH_CM - $distanceFromGoal : $distanceFromGoal,
            'y' => Pitch::clampY($y),
            'inside_box' => $insideBox,
        ];
    }

    /** @param array{x: int, y: int} $position */
    public function isInsidePenaltyArea(array $position, int $attackDirection): bool
    {
        $insideDepth = $attackDirection === 1
            ? $position['x'] >= Pitch::LENGTH_CM - self::PENALTY_AREA_DEPTH_CM
            : $position['x'] <= self::PENALTY_AREA_DEPTH_CM;

        return $insideDepth
            && $position['y'] >= self::PENALTY_AREA_MIN_Y_CM
            && $position['y'] <= self::PENALTY_AREA_MAX_Y_CM;
    }

    private function unsignedHash(string $value): int
    {
        return (int) sprintf('%u', crc32($value));
    }
}
