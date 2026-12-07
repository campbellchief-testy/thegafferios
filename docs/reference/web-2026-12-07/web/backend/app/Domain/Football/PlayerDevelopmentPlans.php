<?php

namespace App\Domain\Football;

final class PlayerDevelopmentPlans
{
    /** @param array<string, mixed> $world */
    public static function set(array &$world, int $playerKey, string $role, int $minutesGoal): void
    {
        $human = (int) $world['human_club_key'];
        $player = array_find($world['players'], fn (array $candidate): bool => (int) $candidate['player_key'] === $playerKey);
        if (($world['living']['manager']['status'] ?? 'employed') !== 'employed'
            || ! is_array($player) || (int) $player['club_key'] !== $human || (int) $player['age'] > 23) {
            throw new \DomainException('Development plans are available for players aged 23 or younger at your current club.');
        }
        if (Position::tryFrom($role) === null || $minutesGoal < 90 || $minutesGoal > 6000
            || (($player['position'] === 'Goalkeeper') !== ($role === 'Goalkeeper'))) {
            throw new \DomainException('Choose a suitable outfield or goalkeeper role and a target from 90 to 6000 competitive minutes.');
        }
        $key = $human.'-'.$playerKey;
        $season = (int) $world['calendar']['season'];
        $previous = $world['living']['development_plans'][$key] ?? [];
        $plan = ($previous['season'] ?? null) === $season ? $previous : [
            'player_key' => $playerKey, 'club_key' => $human, 'season' => $season,
            'minutes' => 0, 'matches_reviewed' => 0, 'baseline_skill' => (string) $player['skill'],
            'feedback' => 'Plan saved. Your assistant will review progress after four competitive club matches.',
        ];
        $world['living']['development_plans'][$key] = [...$plan, 'role' => $role, 'minutes_goal' => $minutesGoal];
        $world['living']['development_plans'] = array_slice($world['living']['development_plans'], -100, null, true);
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $result
     */
    public static function recordMatch(array &$world, array $result, int $fixtureIndex): void
    {
        $participants = array_fill_keys(array_column($result['ratings'], 'player_key'), true);
        $duration = ($result['extra_time'] ?? false) ? 120 : 90;
        foreach ($world['living']['development_plans'] ?? [] as $key => $plan) {
            if ((int) $plan['club_key'] !== (int) $world['human_club_key']
                || (int) $plan['season'] !== (int) $world['calendar']['season']
                || ($plan['last_fixture_index'] ?? null) === $fixtureIndex) {
                continue;
            }
            $playerKey = (int) $plan['player_key'];
            $player = array_find($world['players'], fn (array $candidate): bool => (int) $candidate['player_key'] === $playerKey);
            if (! is_array($player) || (int) $player['club_key'] !== (int) $plan['club_key']) {
                continue;
            }
            $entry = 0;
            $exit = $duration;
            foreach ($result['substitutions'] ?? [] as $substitution) {
                if ((int) $substitution['player_key'] === $playerKey) {
                    $entry = (int) $substitution['minute'];
                }
                if (($substitution['replaced_player_key'] ?? null) === $playerKey) {
                    $exit = min($exit, (int) $substitution['minute']);
                }
            }
            foreach ($result['cards'] ?? [] as $card) {
                if ((int) $card['player_key'] === $playerKey && ($card['outcome'] ?? null) === 'red-card') {
                    $exit = min($exit, (int) $card['minute']);
                }
            }
            $minutes = isset($participants[$playerKey]) ? max(0, min($duration, $exit) - $entry) : 0;
            $plan['minutes'] += $minutes;
            $plan['matches_reviewed']++;
            $plan['last_fixture_index'] = $fixtureIndex;
            $plan['last_match_minutes'] = $minutes;
            $plan['last_entry_minute'] = $entry;
            self::review($plan);
            $world['living']['development_plans'][$key] = $plan;
        }
    }

    /** @param array<string, mixed> $world */
    public static function recordSubstitution(array &$world, int $fixtureIndex, int $season, int $minute, int $duration, int $outgoing, int $incoming): void
    {
        if ($fixtureIndex < 0) {
            return;
        }
        foreach ($world['living']['development_plans'] ?? [] as $key => $plan) {
            if ((int) $plan['club_key'] !== (int) $world['human_club_key'] || (int) $plan['season'] !== $season
                || ($plan['last_fixture_index'] ?? null) !== $fixtureIndex) {
                continue;
            }
            $playerKey = (int) $plan['player_key'];
            if (! in_array($playerKey, [$outgoing, $incoming], true)) {
                continue;
            }
            $minutes = $playerKey === $incoming ? max(0, $duration - $minute) : max(0, $minute - (int) $plan['last_entry_minute']);
            $plan['minutes'] += $minutes - (int) $plan['last_match_minutes'];
            $plan['last_match_minutes'] = $minutes;
            if ($playerKey === $incoming) {
                $plan['last_entry_minute'] = $minute;
            }
            self::review($plan);
            $world['living']['development_plans'][$key] = $plan;
        }
    }

    /** @param array<string, mixed> $plan */
    private static function review(array &$plan): void
    {
        if ((int) $plan['matches_reviewed'] % 4 === 0) {
            $plan['feedback'] = "After {$plan['matches_reviewed']} competitive club matches: {$plan['minutes']} minutes towards the {$plan['minutes_goal']}-minute target. Review the next few team selections with this role focus in mind.";
        }
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    public static function view(array $world): array
    {
        $human = (int) $world['human_club_key'];
        $owned = array_column(array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human), null, 'player_key');
        $candidates = [];
        $plans = [];
        if (($world['living']['manager']['status'] ?? 'employed') === 'employed') {
            foreach ($owned as $player) {
                if ((int) $player['age'] <= 23) {
                    $candidates[] = ['player_key' => (int) $player['player_key'], 'name' => $player['name'], 'position' => $player['position']];
                }
            }
            foreach ($world['living']['development_plans'] ?? [] as $plan) {
                $player = $owned[$plan['player_key']] ?? null;
                if (! is_array($player) || (int) $plan['club_key'] !== $human) {
                    continue;
                }
                $plans[] = [
                    'player_key' => (int) $plan['player_key'], 'name' => $player['name'], 'role' => $plan['role'],
                    'season' => (int) $plan['season'], 'minutes' => (int) $plan['minutes'], 'minutes_goal' => (int) $plan['minutes_goal'],
                    'completed' => (int) $plan['season'] < (int) $world['calendar']['season'],
                    'target_met' => (int) $plan['minutes'] >= (int) $plan['minutes_goal'], 'feedback' => $plan['feedback'],
                    'baseline_skill' => (int) $player['age'] >= 18 ? $plan['baseline_skill'] : null,
                    'current_skill' => (int) $player['age'] >= 18 ? $player['skill'] : null,
                ];
            }
        }

        return ['candidates' => $candidates, 'plans' => $plans, 'role_options' => array_column(Position::cases(), 'value')];
    }
}
