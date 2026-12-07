<?php

namespace App\Domain\Football;

final class TwoLegTie
{
    /**
     * Express a two-leg tie from the perspective of the second-leg home and away teams.
     *
     * @param  array{first_leg_home: int, first_leg_away: int}  $firstLeg
     * @return array{aggregate_home: int, aggregate_away: int, away_goals_home: int, away_goals_away: int, level_on_aggregate: bool, level_on_away_goals: bool, needs_decider: bool}
     */
    public static function state(array $firstLeg, int $secondLegHome, int $secondLegAway): array
    {
        $aggregateHome = $firstLeg['first_leg_away'] + $secondLegHome;
        $aggregateAway = $firstLeg['first_leg_home'] + $secondLegAway;
        $awayGoalsHome = $firstLeg['first_leg_away'];
        $awayGoalsAway = $secondLegAway;
        $levelOnAggregate = $aggregateHome === $aggregateAway;
        $levelOnAwayGoals = $awayGoalsHome === $awayGoalsAway;

        return [
            'aggregate_home' => $aggregateHome,
            'aggregate_away' => $aggregateAway,
            'away_goals_home' => $awayGoalsHome,
            'away_goals_away' => $awayGoalsAway,
            'level_on_aggregate' => $levelOnAggregate,
            'level_on_away_goals' => $levelOnAwayGoals,
            'needs_decider' => $levelOnAggregate && $levelOnAwayGoals,
        ];
    }
}
