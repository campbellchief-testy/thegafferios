<?php

namespace App\Domain\Football;

final class LeagueTableRanking
{
    /** @param  list<int>  $clubKeys
     * @param  array<int, array<string, int>>  $tables
     * @return list<int>
     */
    public static function orderedClubKeys(array $clubKeys, array $tables): array
    {
        usort($clubKeys, fn (int $left, int $right): int => self::compare(
            $tables[$left],
            $left,
            $tables[$right],
            $right,
        ));

        return $clubKeys;
    }

    /** @param  array<int, array<string, int>>  $tables
     * @param  list<array{clubs: list<int>}>  $divisions
     */
    public static function assignRanks(array &$tables, array $divisions): void
    {
        foreach ($divisions as $division) {
            foreach (self::orderedClubKeys($division['clubs'], $tables) as $rank => $clubKey) {
                $tables[$clubKey]['rank'] = $rank + 1;
            }
        }
    }

    /** @param  array<string, int>  $left
     * @param  array<string, int>  $right
     */
    private static function compare(array $left, int $leftKey, array $right, int $rightKey): int
    {
        return [
            $right['points'],
            $right['goals_for'] - $right['goals_against'],
            $right['goals_for'],
            -$rightKey,
        ] <=> [
            $left['points'],
            $left['goals_for'] - $left['goals_against'],
            $left['goals_for'],
            -$leftKey,
        ];
    }
}
