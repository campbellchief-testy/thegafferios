<?php

namespace App\Domain\Football;

final class TeamStrengthCalculator
{
    private const FULL_TEAM_FITNESS = 185;

    private const MAXIMUM_TEAM_FITNESS_PENALTY_PERCENT = 8;

    public function __construct(private readonly SquadConfidence $confidence) {}

    /**
     * @param  array<string, mixed>  $world
     * @param  list<int>  $starting
     * @param  array<string, string>  $tactics
     * @param  array<int|string, array<string, string>>  $individualTactics
     * @return array{defence: int, midfield: int, attack: int, total: int, raw_total: int, average_fitness: int, fitness_modifier_percent: int, overconfident: bool, tactical_profile: array{defence: int, midfield: int, attack: int, control: int, chance_creation: int, defensive_exposure: int, coherence: int, notes: list<string>}, diagnostics: list<array<string, mixed>>}
     */
    public function calculate(array $world, array $starting, string $formation, bool $home, array $tactics = [], array $individualTactics = []): array
    {
        $players = array_column($world['players'], null, 'player_key');
        $roles = FormationRoles::for($formation);
        $tacticalProfile = TeamTactics::formationProfile($formation, $tactics);
        $units = ['defence' => [], 'midfield' => [], 'attack' => []];
        $diagnostics = [];
        $selectedPlayers = [];
        foreach ($starting as $index => $playerKey) {
            $player = $players[$playerKey];
            $selectedPlayers[] = $player;
            $role = $roles[$index];
            $unit = PositionSuitability::unit($role);
            $matchAbility = WunderKid::matchAbility($player);
            $matchSkill = WunderKid::is($player)
                ? PlayerSkill::fromRating($matchAbility)->value
                : $player['skill'];
            $suitability = PositionSuitability::assess(Position::from($player['position']), $role, $formation, $playerKey, $matchSkill);
            $proficiency = $suitability['percent'];
            $effectiveConfidence = $this->confidence->effectiveRating((int) $player['confidence']);
            $readiness = ((int) $player['fitness'] * 2 + (int) $player['form'] + $effectiveConfidence) / 4;
            $playerTactics = TeamTactics::normalize(array_merge($tactics, $individualTactics[$playerKey] ?? []));
            $tacticalModifier = TeamTactics::unitModifier($playerTactics, $unit);
            $systemModifier = match ($unit) {
                'defence' => $tacticalProfile['defence'],
                'midfield' => $tacticalProfile['midfield'],
                'attack' => $tacticalProfile['attack'],
                default => 0,
            };
            $contribution = max(1, (int) round($matchAbility * $proficiency / 100 * $readiness / 255) + $tacticalModifier + $systemModifier);
            $units[$unit][] = $contribution;
            $diagnostics[] = ['player_key' => $playerKey, 'unit' => $unit, 'assigned_role' => $role->value, 'suitability' => $suitability['label'], 'raw_ability' => $player['ability'], 'proficiency_percent' => $proficiency, 'confidence' => $player['confidence'], 'effective_confidence' => $effectiveConfidence, 'readiness' => (int) round($readiness), 'tactical_modifier' => $tacticalModifier, 'system_modifier' => $systemModifier, 'contribution' => $contribution];
        }
        $defence = $this->average($units['defence']);
        $midfield = $this->average($units['midfield']);
        $attack = $this->average($units['attack']);
        $influenceModifier = PlayerInfluence::teamRatingModifier($selectedPlayers);
        $defence = max(0, $defence + $influenceModifier);
        $midfield = max(0, $midfield + $influenceModifier);
        $attack = max(0, $attack + $influenceModifier);
        $averageFitness = $this->average(array_map(
            fn (array $player): int => (int) $player['fitness'],
            $selectedPlayers,
        ));
        $fitnessModifier = $this->fitnessModifierPercent($averageFitness);
        $defence = (int) round($defence * $fitnessModifier / 100);
        $midfield = (int) round($midfield * $fitnessModifier / 100);
        $attack = (int) round($attack * $fitnessModifier / 100);
        $rawTotal = (int) round($defence * .34 + $midfield * .36 + $attack * .30) + ($home ? 5 : 0);
        $overconfident = $this->confidence->allOverConfident($world, $starting);
        if ($overconfident) {
            $defence = (int) round($defence * .86);
            $midfield = (int) round($midfield * .86);
            $attack = (int) round($attack * .86);
        }
        $total = (int) round($defence * .34 + $midfield * .36 + $attack * .30) + ($home ? 5 : 0);

        return [
            'defence' => $defence,
            'midfield' => $midfield,
            'attack' => $attack,
            'total' => $total,
            'raw_total' => $rawTotal,
            'average_fitness' => $averageFitness,
            'fitness_modifier_percent' => $fitnessModifier,
            'overconfident' => $overconfident,
            'tactical_profile' => $tacticalProfile,
            'diagnostics' => $diagnostics,
        ];
    }

    private function fitnessModifierPercent(int $averageFitness): int
    {
        $shortfall = max(0, self::FULL_TEAM_FITNESS - $averageFitness);
        $penalty = min(
            self::MAXIMUM_TEAM_FITNESS_PENALTY_PERCENT,
            intdiv($shortfall * $shortfall + 999, 1000),
        );

        return 100 - $penalty;
    }

    /** @param list<int> $values */
    private function average(array $values): int
    {
        return $values === [] ? 0 : (int) round(array_sum($values) / count($values));
    }
}
