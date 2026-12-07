<?php

namespace App\Domain\Football;

final class InternationalDuty
{
    private const INTERNATIONAL_LEAGUE_ROUNDS = [8, 18, 28];

    /** @param array<string, mixed> $fixture */
    public function isWindow(array $fixture): bool
    {
        if (in_array((string) ($fixture['competition'] ?? ''), ['FA Cup', 'League Cup'], true)) {
            return in_array((int) ($fixture['round'] ?? 0), [5, 6], true);
        }

        return ! ($fixture['knockout'] ?? false)
            && in_array((int) ($fixture['round'] ?? 0), self::INTERNATIONAL_LEAGUE_ROUNDS, true);
    }

    /**
     * @param  array<string, mixed>  $world
     * @return list<int>
     */
    public function playerKeysForFixture(array $world, int $fixtureIndex): array
    {
        $fixture = $world['fixtures'][$fixtureIndex] ?? null;
        if (! is_array($fixture) || ! $this->isWindow($fixture)) {
            return [];
        }

        $humanClubKey = (int) ($world['human_club_key'] ?? -1);
        if (! in_array($humanClubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)) {
            return [];
        }

        $calledUp = [];
        foreach ([$humanClubKey] as $clubKey) {
            $clubCountry = (string) ($world['clubs'][$clubKey]['country'] ?? 'England');
            $callUpLimit = SeededRandom::named(
                (int) $world['base_seed'],
                'international-duty-limit-'.($world['calendar']['season'] ?? 1).'-'.$fixtureIndex.'-'.$clubKey,
            )->between(4, 6);
            $registered = array_values(array_filter(
                $world['players'],
                fn (array $player): bool => (int) $player['club_key'] === $clubKey && ($player['registered'] ?? true),
            ));
            $selectable = array_values(array_filter($registered, fn (array $player): bool => ($player['injury_matches'] ?? 0) === 0 && ($player['suspension_matches'] ?? 0) === 0));
            $goalkeepersRemaining = count(array_filter($selectable, fn (array $player): bool => $player['position'] === Position::Goalkeeper->value));
            $outfieldRemaining = count($selectable) - $goalkeepersRemaining;
            $eligible = array_values(array_filter($selectable, fn (array $player): bool => $this->isEligible($player, $clubCountry)));
            usort($eligible, fn (array $left, array $right): int => [
                -(int) $left['ability'], (int) $left['player_key'],
            ] <=> [
                -(int) $right['ability'], (int) $right['player_key'],
            ]);

            foreach ($eligible as $player) {
                $isGoalkeeper = $player['position'] === Position::Goalkeeper->value;
                if (($isGoalkeeper && $goalkeepersRemaining <= 1) || (! $isGoalkeeper && $outfieldRemaining <= 10)) {
                    continue;
                }
                $calledUp[] = (int) $player['player_key'];
                $isGoalkeeper ? $goalkeepersRemaining-- : $outfieldRemaining--;
                if (count($calledUp) >= $callUpLimit) {
                    break;
                }
            }
        }

        return $calledUp;
    }

    /** @param array<string, mixed> $world */
    public function isCalledUp(array $world, int $playerKey): bool
    {
        $fixtureIndex = $world['active_fixture_index'] ?? null;

        return is_int($fixtureIndex)
            && in_array($playerKey, $this->playerKeysForFixture($world, $fixtureIndex), true);
    }

    /** @param array<string, mixed> $player */
    private function isEligible(array $player, string $clubCountry): bool
    {
        if (strcasecmp((string) ($player['country'] ?? $clubCountry), $clubCountry) === 0) {
            return false;
        }

        return in_array((string) ($player['skill'] ?? ''), [
            PlayerSkill::Excellent->value,
            PlayerSkill::Superb->value,
            PlayerSkill::Supremo->value,
            PlayerSkill::Ace->value,
        ], true);
    }
}
