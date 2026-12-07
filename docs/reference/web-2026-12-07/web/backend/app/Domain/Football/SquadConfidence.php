<?php

namespace App\Domain\Football;

final class SquadConfidence
{
    /**
     * Confidence above the ideal band becomes complacency rather than extra readiness.
     */
    public function effectiveRating(int $confidence): int
    {
        $confidence = max(0, min(255, $confidence));

        return $confidence >= 230 ? max(185, 460 - $confidence) : $confidence;
    }

    /** @param array<string, mixed> $world
     * @param  list<int>  $starting
     */
    public function allOverConfident(array $world, array $starting): bool
    {
        $players = array_column($world['players'], null, 'player_key');

        return $starting !== [] && array_all(
            $starting,
            fn (int $playerKey): bool => (int) $players[$playerKey]['confidence'] >= 230,
        );
    }

    /**
     * Respond to a manager dropping a previous starter to the bench.
     *
     * @param  array<string, mixed>  $world
     * @param  array{starting: list<int>, bench: list<int>}  $selection
     */
    public function applySelectionResponse(array &$world, int $clubKey, array $selection): void
    {
        $previous = $world['last_managed_selection'] ?? null;
        if (! is_array($previous)) {
            return;
        }

        $previousStarters = $previous['starting'] ?? [];
        $previousRatings = $previous['ratings'] ?? [];
        foreach ($world['players'] as &$player) {
            $playerKey = (int) $player['player_key'];
            $wasDropped = (int) $player['club_key'] === $clubKey
                && in_array($playerKey, $previousStarters, true)
                && in_array($playerKey, $selection['bench'], true);
            if (! $wasDropped) {
                continue;
            }

            $confidence = (int) $player['confidence'];
            $previousRating = $previousRatings[$playerKey] ?? null;
            if ($confidence >= 230) {
                $player['confidence'] = min(204, $confidence - 35);
            } elseif ($confidence < 115 && is_int($previousRating) && $previousRating < 60) {
                $player['confidence'] = min(159, $confidence + 15);
            } else {
                continue;
            }

            $player['skill'] = PlayerSkill::fromRating(PlayerSkill::observedRating(
                (int) $player['ability'],
                (int) $player['assessment_seed'],
                0,
                (int) $player['form'],
                (int) $player['confidence'],
            ))->value;
        }
        unset($player);
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $result
     */
    public function applyResult(array &$world, int $homeClubKey, int $awayClubKey, array $result): void
    {
        $homeGoals = (int) $result['home_goals'];
        $awayGoals = (int) $result['away_goals'];
        $isShock = ($result['shock_result'] ?? false) === true;

        foreach ([
            [$homeClubKey, $homeGoals <=> $awayGoals],
            [$awayClubKey, $awayGoals <=> $homeGoals],
        ] as [$clubKey, $outcome]) {
            $previousRun = (int) ($world['confidence_runs'][$clubKey] ?? 0);
            $run = match (true) {
                $outcome > 0 => max(1, $previousRun + 1),
                $outcome < 0 => min(-1, $previousRun - 1),
                default => 0,
            };
            $world['confidence_runs'][$clubKey] = $run;
            $change = match (true) {
                $outcome > 0 && $isShock => 45,
                $outcome < 0 && $isShock => -24,
                $outcome > 0 && $run >= 5 => 18,
                $outcome > 0 => 12,
                $outcome < 0 && $previousRun >= 3 => -20,
                $outcome < 0 => -12,
                default => 1,
            };

            foreach ($world['players'] as &$player) {
                if ((int) $player['club_key'] !== $clubKey) {
                    continue;
                }
                $individualChange = PlayerInfluence::confidenceChange(
                    $player,
                    $change + ((int) $player['player_key'] % 5) - 2,
                );
                $player['confidence'] = max(20, min(255, (int) $player['confidence'] + $individualChange));
                $player['skill'] = PlayerSkill::fromRating(PlayerSkill::observedRating(
                    (int) $player['ability'],
                    (int) $player['assessment_seed'],
                    0,
                    (int) $player['form'],
                    (int) $player['confidence'],
                ))->value;
            }
            unset($player);
        }
    }
}
