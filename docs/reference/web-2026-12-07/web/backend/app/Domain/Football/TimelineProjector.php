<?php

namespace App\Domain\Football;

final class TimelineProjector
{
    /**
     * @param  list<array<string, mixed>>  $timeline
     * @return list<array<string, mixed>>
     */
    public function forMode(array $timeline, string $mode): array
    {
        $projected = match ($mode) {
            'full' => $timeline,
            'key-actions' => array_values(array_filter($timeline, fn (array $action): bool => in_array($action['importance'], ['promising', 'major', 'critical'], true))),
            'critical-only' => array_values(array_filter($timeline, fn (array $action): bool => $action['importance'] === 'critical')),
            'instant' => [],
            default => throw new \DomainException('Unknown match playback mode.'),
        };

        if ($mode !== 'instant' && $projected === [] && $timeline !== []) {
            return [end($timeline)];
        }

        return $projected;
    }

    /** @param array<string, mixed> $action */
    public function commentary(array $action): string
    {
        return match ($action['outcome']) {
            'goal' => $this->goalCommentary($action),
            'own-goal' => "Own goal by {$action['player_name']}!",
            'save' => "{$action['player_name']} forces a fine save{$this->chanceDescription($action)}.",
            'post' => "{$action['player_name']} hits the post{$this->chanceDescription($action)}.",
            'crossbar' => "{$action['player_name']} hits the bar{$this->chanceDescription($action)}.",
            'blocked' => "{$action['player_name']}'s effort is blocked{$this->chanceDescription($action)}.",
            'deflected' => "{$action['player_name']}'s effort is deflected{$this->chanceDescription($action)}.",
            'over' => "{$action['player_name']} sends the effort over the bar{$this->chanceDescription($action)}.",
            'wide' => "{$action['player_name']} sends the effort just wide{$this->chanceDescription($action)}.",
            'yellow-card' => "{$action['player_name']} goes into the book.",
            'red-card' => ($action['card_reason'] ?? null) === 'second-yellow'
                ? "{$action['player_name']} receives a second yellow and is sent off."
                : "{$action['player_name']} is shown a straight red card.",
            'injury' => "{$action['player_name']} needs treatment.",
            'substitution' => "{$action['club_name']} make a substitution.",
            'offside' => "{$action['club_name']} are caught offside.",
            'foul' => "Free kick to {$action['club_name']}.",
            'free-kick' => "{$action['player_name']} stands over the free kick for {$action['club_name']}.",
            'corner' => "Corner to {$action['club_name']}.",
            'stoppage' => 'The referee brings this passage to a close.',
            'extra-time-start' => 'The scores are level. Extra time begins.',
            'penalty-kick-scored' => sprintf(
                '%s scores. The shootout is %d–%d.',
                $action['player_name'],
                $action['penalties_home'],
                $action['penalties_away'],
            ),
            'penalty-kick-missed' => $this->penaltyMissCommentary($action),
            'penalty-shootout' => sprintf(
                '%s win the penalty shootout %d–%d.',
                $action['club_name'],
                $action['penalties_home'],
                $action['penalties_away'],
            ),
            'tactical-change' => "{$action['club_name']} change their approach.",
            default => "{$action['club_name']} build through {$action['zone']}.",
        };
    }

    /** @param array<string, mixed> $action */
    private function goalCommentary(array $action): string
    {
        if (($action['chance_type'] ?? null) === 'penalty') {
            return "{$action['player_name']} scores from the spot for {$action['club_name']}!";
        }
        $pattern = $action['chance_type_label'] ?? $action['goal_type_label'] ?? null;
        if (! is_string($pattern) || $pattern === '') {
            return "{$action['player_name']} scores for {$action['club_name']}!";
        }

        return sprintf(
            '%s scores for %s after %s!',
            $action['player_name'],
            $action['club_name'],
            lcfirst($pattern),
        );
    }

    /** @param array<string, mixed> $action */
    private function chanceDescription(array $action): string
    {
        if (($action['chance_type'] ?? null) === 'penalty') {
            return ' from the penalty spot';
        }
        $pattern = $action['chance_type_label'] ?? null;

        return is_string($pattern) && $pattern !== ''
            ? ' after '.lcfirst($pattern)
            : '';
    }

    /** @param array<string, mixed> $action */
    private function penaltyMissCommentary(array $action): string
    {
        $description = match ($action['penalty_miss_type'] ?? null) {
            'saved' => 'sees the penalty saved',
            'post' => 'hits the post and the ball rebounds away',
            'crossbar' => 'strikes the crossbar',
            'over' => 'sends the penalty over the bar',
            'wide' => 'puts the penalty narrowly wide',
            default => 'misses',
        };

        return sprintf(
            '%s %s. The shootout remains %d–%d.',
            $action['player_name'],
            $description,
            $action['penalties_home'],
            $action['penalties_away'],
        );
    }
}
