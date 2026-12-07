<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\PlayerSkillProfile;
use App\Domain\Football\Position;
use App\Domain\Football\SeededRandom;

final class SpatialPossessionResolver
{
    public function __construct(
        private readonly ActionSelector $actions,
        private readonly ContestResolver $contests,
    ) {}

    /**
     * @param  array<int, SpatialPlayerState>  $livePlayers
     * @param  array<int, array<string, mixed>>  $persistentPlayers
     * @param  array<string, string>  $tactics
     * @param  array<string, string>  $opponentTactics
     * @return array{action: OpenPlayAction, target_player_key: int|null, target_x: int, target_y: int, retained: bool, opponent_player_key: int|null, tempo: string, release_delay_ticks: int, pressure: string}
     */
    public function resolve(SpatialPlayerState $actor, array $livePlayers, array $persistentPlayers, array $tactics, array $opponentTactics, int $attackDirection, SeededRandom $rng): array
    {
        $profile = PlayerSkillProfile::forPlayer($persistentPlayers[$actor->playerKey]);
        $distanceToGoal = $attackDirection === 1 ? Pitch::LENGTH_CM - $actor->x : $actor->x;
        $legal = [OpenPlayAction::ShortPass, OpenPlayAction::LongPass, OpenPlayAction::Run];
        if ($actor->y < 1700 || $actor->y > 5100) {
            $legal[] = OpenPlayAction::Cross;
        }
        if ($distanceToGoal < 3300) {
            $legal[] = OpenPlayAction::Attempt;
        }
        if ($distanceToGoal > 7200) {
            $legal[] = OpenPlayAction::Clearance;
        }
        $strengths = [
            OpenPlayAction::ShortPass->value => $this->skill($profile, 'Short passing'),
            OpenPlayAction::LongPass->value => $this->skill($profile, 'Long passing'),
            OpenPlayAction::HighBall->value => $this->skill($profile, 'Long passing'),
            OpenPlayAction::Cross->value => $this->skill($profile, 'Crossing'),
            OpenPlayAction::Run->value => $this->skill($profile, 'Dribbling'),
            OpenPlayAction::Clearance->value => $this->skill($profile, 'Clearing'),
            OpenPlayAction::Attempt->value => $this->skill($profile, 'Shooting accuracy') + $this->skill($profile, 'Shooting power'),
        ];
        $quickPassing = ($tactics['possession'] ?? 'keep-ball') === 'pass-quickly';
        $pushingForward = ($tactics['positioning'] ?? 'stay-back') === 'push-forward';
        $weights = [
            OpenPlayAction::ShortPass->value => (($tactics['passing'] ?? 'short-passes') === 'short-passes' ? 7 : 2) + ($quickPassing ? 3 : 0),
            OpenPlayAction::LongPass->value => (($tactics['passing'] ?? 'short-passes') === 'long-passes' ? 7 : 2) + ($quickPassing ? 2 : 0),
            OpenPlayAction::Run->value => $quickPassing ? 1 : 6,
            OpenPlayAction::Cross->value => 3 + (int) $pushingForward,
            OpenPlayAction::Clearance->value => $pushingForward ? 2 : 5,
            OpenPlayAction::Attempt->value => $pushingForward ? 7 : 4,
        ];
        $action = $this->actions->select($weights, $strengths, $legal, $rng);
        $target = $this->target($actor, $livePlayers, $action, $attackDirection);
        $opponent = $target === null ? null : $this->nearestOpponent($target, $livePlayers);
        $retained = true;
        if ($target !== null && $opponent !== null) {
            $targetProfile = PlayerSkillProfile::forPlayer($persistentPlayers[$target->playerKey]);
            $opponentProfile = PlayerSkillProfile::forPlayer($persistentPlayers[$opponent->playerKey]);
            $receivingStrength = $this->skill($targetProfile, 'First touch')
                + $this->skill($targetProfile, 'Finding space')
                + intdiv($target->energy, 16);
            $defendingStrength = $this->skill($opponentProfile, 'Marking')
                + $this->skill($opponentProfile, 'Tackling')
                + intdiv($opponent->energy, 16);
            $isAssignedMarker = $opponent->markingTargetKey === $target->playerKey;
            if (($opponentTactics['marking'] ?? 'zonal') === 'man-to-man' && $isAssignedMarker) {
                $defendingStrength += $quickPassing ? 8 : 22;
            }
            if (($opponentTactics['defence'] ?? 'half-pitch') === 'full-pitch') {
                $defendingStrength += 12;
            }
            if (($opponentTactics['aggression'] ?? 'avoid-injury') === 'go-in-hard') {
                $defendingStrength += 10;
            }
            $retained = $this->contests->attackerWins($receivingStrength, $defendingStrength, $rng);
        }
        $targetX = $target === null ? $this->territorialTargetX($actor, $action, $attackDirection) : $target->x;
        $targetY = $target === null ? $actor->y : $target->y;

        return [
            'action' => $action,
            'target_player_key' => $target?->playerKey,
            'target_x' => $targetX,
            'target_y' => $targetY,
            'retained' => $retained,
            'opponent_player_key' => $opponent?->playerKey,
            'tempo' => $quickPassing ? 'one-touch' : 'controlled',
            'release_delay_ticks' => $quickPassing ? 2 : 14,
            'pressure' => ($opponentTactics['defence'] ?? 'half-pitch') === 'full-pitch' ? 'full-pitch' : 'half-pitch',
        ];
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function target(SpatialPlayerState $actor, array $players, OpenPlayAction $action, int $attackDirection): ?SpatialPlayerState
    {
        if (in_array($action, [OpenPlayAction::Run, OpenPlayAction::Attempt, OpenPlayAction::Clearance], true)) {
            return null;
        }
        $teamMates = array_values(array_filter($players, fn (SpatialPlayerState $player): bool => $player->side === $actor->side && $player->playerKey !== $actor->playerKey && $player->active()));
        usort($teamMates, function (SpatialPlayerState $left, SpatialPlayerState $right) use ($actor, $action, $attackDirection): int {
            $leftDistance = Pitch::distance($actor->x, $actor->y, $left->x, $left->y);
            $rightDistance = Pitch::distance($actor->x, $actor->y, $right->x, $right->y);
            if (in_array($action, [OpenPlayAction::LongPass, OpenPlayAction::HighBall, OpenPlayAction::Cross], true)) {
                $leftProgress = ($left->x - $actor->x) * $attackDirection;
                $rightProgress = ($right->x - $actor->x) * $attackDirection;
                $leftWidthPenalty = $action === OpenPlayAction::Cross ? abs($left->y - intdiv(Pitch::WIDTH_CM, 2)) : 0;
                $rightWidthPenalty = $action === OpenPlayAction::Cross ? abs($right->y - intdiv(Pitch::WIDTH_CM, 2)) : 0;

                return [$rightProgress - $rightWidthPenalty, $rightDistance, -$right->playerKey]
                    <=> [$leftProgress - $leftWidthPenalty, $leftDistance, -$left->playerKey];
            }

            return [$leftDistance, $left->playerKey] <=> [$rightDistance, $right->playerKey];
        });

        return $teamMates[0] ?? null;
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function nearestOpponent(SpatialPlayerState $target, array $players): ?SpatialPlayerState
    {
        $opponents = array_values(array_filter(
            $players,
            fn (SpatialPlayerState $player): bool => $player->side !== $target->side
                && $player->active()
                && $player->assignedRole !== Position::Goalkeeper,
        ));
        usort($opponents, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [Pitch::distance($target->x, $target->y, $left->x, $left->y), $left->playerKey] <=> [Pitch::distance($target->x, $target->y, $right->x, $right->y), $right->playerKey]);

        return $opponents[0] ?? null;
    }

    private function territorialTargetX(SpatialPlayerState $actor, OpenPlayAction $action, int $attackDirection): int
    {
        $distance = match ($action) {
            OpenPlayAction::Run => 900,
            OpenPlayAction::Clearance => 3200,
            OpenPlayAction::Attempt => 4000,
            default => 1500,
        };

        return Pitch::clampX($actor->x + $attackDirection * $distance);
    }

    /** @param array<string, string> $profile */
    private function skill(array $profile, string $name): int
    {
        return match ($profile[$name] ?? 'None') {
            'Ace' => 100,
            'Supremo' => 90,
            'Superb' => 80,
            'Excellent' => 70,
            'Very good' => 60,
            'Good' => 50,
            'Not bad' => 40,
            'Bad' => 30,
            'Terrible' => 20,
            default => 10,
        };
    }
}
