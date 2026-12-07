<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\Position;

class ManMarkingAssignments
{
    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     */
    public function assign(array $players, array $homeTactics, array $awayTactics): void
    {
        $this->synchronise($players, $homeTactics, $awayTactics, true);
    }

    /**
     * Keep only unambiguous assignments after the match has started.
     *
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     */
    public function reconcile(array $players, array $homeTactics, array $awayTactics): void
    {
        $this->synchronise($players, $homeTactics, $awayTactics, false);
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     */
    private function synchronise(array $players, array $homeTactics, array $awayTactics, bool $assignUnmarkedPlayers): void
    {
        foreach ($players as $player) {
            if (! $player->active() || $player->assignedRole === Position::Goalkeeper) {
                $player->markingTargetKey = null;
            }
        }

        foreach (['home' => $homeTactics, 'away' => $awayTactics] as $side => $tactics) {
            $markers = array_values(array_filter(
                $players,
                fn (SpatialPlayerState $player): bool => $player->active()
                    && $player->side === $side
                    && $player->assignedRole !== Position::Goalkeeper,
            ));
            usort($markers, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => $left->playerKey <=> $right->playerKey);
            if (($tactics['marking'] ?? 'zonal') !== 'man-to-man') {
                foreach ($markers as $marker) {
                    $marker->markingTargetKey = null;
                }

                continue;
            }
            $opponent = $side === 'home' ? 'away' : 'home';
            $targets = array_values(array_filter(
                $players,
                fn (SpatialPlayerState $player): bool => $player->active()
                    && $player->side === $opponent
                    && $player->assignedRole !== Position::Goalkeeper,
            ));
            usort($targets, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => $left->playerKey <=> $right->playerKey);
            $targetsByKey = array_column($targets, null, 'playerKey');
            $goalkeeper = array_find(
                $players,
                fn (SpatialPlayerState $player): bool => $player->active()
                    && $player->side === $side
                    && $player->assignedRole === Position::Goalkeeper,
            );
            $defendingGoalX = $goalkeeper !== null && $goalkeeper->x > intdiv(Pitch::LENGTH_CM, 2)
                ? Pitch::LENGTH_CM
                : 0;
            $targetClaimCounts = [];
            foreach ($markers as $marker) {
                if ($marker->markingTargetKey !== null && isset($targetsByKey[$marker->markingTargetKey])) {
                    $targetClaimCounts[$marker->markingTargetKey] = ($targetClaimCounts[$marker->markingTargetKey] ?? 0) + 1;
                }
            }
            $usedTargetKeys = [];
            $unassignedMarkers = [];
            foreach ($markers as $marker) {
                $targetKey = $marker->markingTargetKey;
                if ($targetKey !== null
                    && isset($targetsByKey[$targetKey])
                    && ($assignUnmarkedPlayers || ($targetClaimCounts[$targetKey] ?? 0) === 1)
                    && ! isset($usedTargetKeys[$targetKey])) {
                    $usedTargetKeys[$targetKey] = true;

                    continue;
                }
                $marker->markingTargetKey = null;
                if ($assignUnmarkedPlayers) {
                    $unassignedMarkers[] = $marker;
                }
            }
            $availableTargets = array_values(array_filter(
                $targets,
                fn (SpatialPlayerState $target): bool => ! isset($usedTargetKeys[$target->playerKey]),
            ));

            while ($unassignedMarkers !== [] && $availableTargets !== []) {
                [$markerIndex, $targetIndex] = $this->closestPair($unassignedMarkers, $availableTargets, $defendingGoalX);
                $unassignedMarkers[$markerIndex]->markingTargetKey = $availableTargets[$targetIndex]->playerKey;
                array_splice($unassignedMarkers, $markerIndex, 1);
                array_splice($availableTargets, $targetIndex, 1);
            }
        }
    }

    /**
     * @param  list<SpatialPlayerState>  $markers
     * @param  list<SpatialPlayerState>  $targets
     * @return array{int, int}
     */
    private function closestPair(array $markers, array $targets, int $defendingGoalX): array
    {
        if ($markers === [] || $targets === []) {
            throw new \LogicException('A marking pair requires an available marker and opponent.');
        }
        $closest = [
            Pitch::distance($markers[0]->x, $markers[0]->y, $targets[0]->x, $targets[0]->y),
            abs($targets[0]->x - $defendingGoalX),
            $targets[0]->playerKey,
            $markers[0]->playerKey,
            0,
            0,
        ];
        foreach ($markers as $markerIndex => $marker) {
            foreach ($targets as $targetIndex => $target) {
                $candidate = [
                    Pitch::distance($marker->x, $marker->y, $target->x, $target->y),
                    abs($target->x - $defendingGoalX),
                    $target->playerKey,
                    $marker->playerKey,
                    $markerIndex,
                    $targetIndex,
                ];
                if ($candidate < $closest) {
                    $closest = $candidate;
                }
            }
        }

        return [$closest[4], $closest[5]];
    }
}
