<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\Position;

final class GoalSequencePlanner
{
    /**
     * @param  array<string, mixed>  $action
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array{x: int, y: int, inside_box: bool}  $origin
     * @return array{type: string, label: string, positions: array<int, array{x: int, y: int}>, steps: list<array{action: string, from_player_key: int, to_player_key: int|null, target_x: int, target_y: int, duration: int, height: int}>, wall: array{x: int, y: int}|null}
     */
    public function plan(array $action, array $players, array $origin, int $attackDirection): array
    {
        $type = GoalType::tryFrom((string) ($action['chance_type'] ?? $action['goal_type'] ?? '')) ?? GoalType::Interplay;
        $scorerKey = (int) $action['player_key'];
        $side = (string) $action['side'];
        $assistKey = isset($action['assist_player_key']) ? (int) $action['assist_player_key'] : null;
        $goalX = $attackDirection === 1 ? Pitch::LENGTH_CM : 0;
        $leftY = $attackDirection === 1 ? 800 : Pitch::WIDTH_CM - 800;
        $rightY = Pitch::WIDTH_CM - $leftY;
        $centreY = 3400;
        $positions = [$scorerKey => ['x' => $origin['x'], 'y' => $origin['y']]];
        $steps = [];
        $wall = null;

        $addPass = function (string $pass, int $from, int $to, array $target, int $duration, int $height = 0) use (&$steps): void {
            $steps[] = [
                'action' => $pass,
                'from_player_key' => $from,
                'to_player_key' => $to,
                'target_x' => $target['x'],
                'target_y' => $target['y'],
                'duration' => $duration,
                'height' => $height,
            ];
        };
        $addRun = function (int $playerKey, array $target) use (&$steps): void {
            $steps[] = [
                'action' => OpenPlayAction::Run->value,
                'from_player_key' => $playerKey,
                'to_player_key' => $playerKey,
                'target_x' => $target['x'],
                'target_y' => $target['y'],
                'duration' => 24,
                'height' => 0,
            ];
        };
        $playerFor = fn (array $roles, array $excluded = []): int => $this->playerForRoles(
            $players,
            $side,
            $roles,
            $excluded,
            $assistKey,
        );
        $wideY = in_array($type, [GoalType::CrossFromLeft, GoalType::LeftWingOverlap], true) ? $leftY : $rightY;

        if (in_array($type, [GoalType::CrossFromLeft, GoalType::CrossFromRight], true)) {
            $wideRoles = $type === GoalType::CrossFromLeft
                ? [Position::LeftWing, Position::LeftMidfield, Position::LeftBack]
                : [Position::RightWing, Position::RightMidfield, Position::RightBack];
            $crosser = $playerFor($wideRoles, [$scorerKey]);
            $positions[$crosser] = ['x' => $this->fromGoal(1550, $attackDirection), 'y' => $wideY];
            $addPass(OpenPlayAction::Cross->value, $crosser, $scorerKey, $origin, 18, 240);
        } elseif ($type === GoalType::RunAndShot) {
            $positions[$scorerKey] = ['x' => Pitch::clampX($origin['x'] - $attackDirection * 900), 'y' => $origin['y']];
            $addRun($scorerKey, $origin);
        } elseif (in_array($type, [GoalType::LeftWingOverlap, GoalType::RightWingOverlap], true)) {
            $left = $type === GoalType::LeftWingOverlap;
            $fullBack = $playerFor([$left ? Position::LeftBack : Position::RightBack], [$scorerKey]);
            $widePlayer = $playerFor(
                $left ? [Position::LeftWing, Position::LeftMidfield] : [Position::RightWing, Position::RightMidfield],
                [$scorerKey, $fullBack],
            );
            $positions[$fullBack] = ['x' => $this->fromGoal(3600, $attackDirection), 'y' => $wideY];
            $positions[$widePlayer] = ['x' => $this->fromGoal(1750, $attackDirection), 'y' => $wideY];
            $addPass(OpenPlayAction::ShortPass->value, $fullBack, $widePlayer, $positions[$widePlayer], 14);
            $addPass(OpenPlayAction::Cross->value, $widePlayer, $scorerKey, $origin, 18, 240);
        } elseif (in_array($type, [GoalType::CentralCombinationRun, GoalType::CentralCombinationShot], true)) {
            $defender = $playerFor([Position::CentreBack, Position::LeftBack, Position::RightBack], [$scorerKey]);
            $midfielder = $playerFor([Position::CentreMidfield, Position::DefensiveMidfield, Position::AttackingMidfield], [$scorerKey, $defender]);
            $positions[$defender] = ['x' => $this->fromGoal(5600, $attackDirection), 'y' => $centreY];
            $positions[$midfielder] = ['x' => $this->fromGoal(3300, $attackDirection), 'y' => $centreY];
            $scorerStart = $type === GoalType::CentralCombinationRun
                ? ['x' => Pitch::clampX($origin['x'] - $attackDirection * 700), 'y' => $origin['y']]
                : ['x' => $origin['x'], 'y' => $origin['y']];
            $positions[$scorerKey] = $scorerStart;
            $addPass(OpenPlayAction::ShortPass->value, $defender, $midfielder, $positions[$midfielder], 15);
            $addPass(OpenPlayAction::ShortPass->value, $midfielder, $scorerKey, $scorerStart, 14);
            if ($type === GoalType::CentralCombinationRun) {
                $addRun($scorerKey, $origin);
            }
        } elseif ($type === GoalType::LongBall) {
            $defender = $playerFor([Position::CentreBack, Position::LeftBack, Position::RightBack, Position::Goalkeeper], [$scorerKey]);
            $positions[$defender] = ['x' => $this->fromGoal(6500, $attackDirection), 'y' => $players[$defender]->y];
            $addPass(OpenPlayAction::HighBall->value, $defender, $scorerKey, $origin, 28, 330);
        } elseif ($type->isDirectFreeKick()) {
            $wall = [
                'x' => Pitch::clampX($origin['x'] + $attackDirection * 700),
                'y' => $origin['y'],
            ];
        } elseif ($type !== GoalType::Penalty) {
            $first = $playerFor([Position::CentreMidfield, Position::DefensiveMidfield], [$scorerKey]);
            $second = $playerFor([Position::AttackingMidfield, Position::CentreForward, Position::LeftMidfield, Position::RightMidfield], [$scorerKey, $first]);
            $positions[$first] = ['x' => $this->fromGoal(4200, $attackDirection), 'y' => $centreY - 700];
            $positions[$second] = ['x' => $this->fromGoal(2500, $attackDirection), 'y' => $centreY + 650];
            $addPass(OpenPlayAction::ShortPass->value, $first, $second, $positions[$second], 14);
            $addPass(OpenPlayAction::ShortPass->value, $second, $scorerKey, $origin, 14);
        }

        $attemptTarget = $this->attemptTarget($action, $origin, $goalX, $attackDirection);
        $saveKeeperKey = (string) ($action['outcome'] ?? '') === AttemptOutcome::Saved->value
            ? $this->defendingGoalkeeper($players, $side)
            : null;
        if ($saveKeeperKey !== null) {
            $positions[$saveKeeperKey] = ['x' => $attemptTarget['x'], 'y' => $attemptTarget['y']];
        }
        $steps[] = [
            'action' => $type->isDirectFreeKick() ? 'free-kick' : ($type === GoalType::Penalty ? 'penalty' : 'shot'),
            'from_player_key' => $scorerKey,
            'to_player_key' => $saveKeeperKey,
            'target_x' => $attemptTarget['x'],
            'target_y' => $attemptTarget['y'],
            'duration' => 16,
            'height' => max($attemptTarget['height'], $type->isDirectFreeKick() ? 180 : 0),
        ];

        return [
            'type' => $type->value,
            'label' => $type->label(),
            'positions' => $positions,
            'steps' => $steps,
            'wall' => $wall,
        ];
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<int, Position>  $roles
     * @param  array<int, int>  $excluded
     */
    private function playerForRoles(array $players, string $side, array $roles, array $excluded, ?int $preferredKey): int
    {
        $eligible = array_values(array_filter(
            $players,
            fn (SpatialPlayerState $player): bool => $player->active()
                && $player->side === $side
                && ! in_array($player->playerKey, $excluded, true)
                && $player->assignedRole !== Position::Goalkeeper,
        ));
        $preferred = array_values(array_filter(
            $eligible,
            fn (SpatialPlayerState $player): bool => in_array($player->assignedRole, $roles, true),
        ));
        $candidates = $preferred === [] ? $eligible : $preferred;
        usort($candidates, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [
            $left->playerKey === $preferredKey ? 0 : 1,
            $left->playerKey,
        ] <=> [
            $right->playerKey === $preferredKey ? 0 : 1,
            $right->playerKey,
        ]);
        if ($candidates === []) {
            throw new \LogicException('A goal sequence requires an available attacking player.');
        }

        return $candidates[0]->playerKey;
    }

    private function fromGoal(int $distance, int $attackDirection): int
    {
        return $attackDirection === 1 ? Pitch::LENGTH_CM - $distance : $distance;
    }

    /**
     * @param  array<string, mixed>  $action
     * @param  array{x: int, y: int}  $origin
     * @return array{x: int, y: int, height: int}
     */
    private function attemptTarget(array $action, array $origin, int $goalX, int $attackDirection): array
    {
        $outcome = AttemptOutcome::tryFrom((string) ($action['outcome'] ?? '')) ?? AttemptOutcome::Goal;
        $sequence = (int) preg_replace('/\D+/', '', (string) ($action['action_id'] ?? ''));
        $upperTarget = $sequence % 2 === 0;

        return match ($outcome) {
            AttemptOutcome::Wide => [
                'x' => $goalX,
                'y' => $upperTarget ? 2350 : 4450,
                'height' => 90,
            ],
            AttemptOutcome::Over => ['x' => $goalX, 'y' => 3400, 'height' => 520],
            AttemptOutcome::Post => [
                'x' => $goalX,
                'y' => $upperTarget ? 3040 : 3760,
                'height' => 80,
            ],
            AttemptOutcome::Crossbar => ['x' => $goalX, 'y' => 3400, 'height' => 260],
            AttemptOutcome::Blocked => [
                'x' => Pitch::clampX($origin['x'] + $attackDirection * 750),
                'y' => Pitch::clampY($origin['y'] + ($upperTarget ? -180 : 180)),
                'height' => 70,
            ],
            AttemptOutcome::Deflected => [
                'x' => $goalX,
                'y' => $upperTarget ? 3150 : 3650,
                'height' => 150,
            ],
            AttemptOutcome::Saved => [
                'x' => Pitch::clampX($goalX - $attackDirection * 250),
                'y' => $upperTarget ? 3250 : 3550,
                'height' => 120,
            ],
            AttemptOutcome::Goal, AttemptOutcome::OwnGoal => [
                'x' => $goalX,
                'y' => $upperTarget ? 3250 : 3550,
                'height' => 80,
            ],
        };
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function defendingGoalkeeper(array $players, string $attackingSide): ?int
    {
        $goalkeeper = array_find(
            $players,
            fn (SpatialPlayerState $player): bool => $player->active()
                && $player->side !== $attackingSide
                && $player->assignedRole === Position::Goalkeeper,
        );

        return $goalkeeper?->playerKey;
    }
}
