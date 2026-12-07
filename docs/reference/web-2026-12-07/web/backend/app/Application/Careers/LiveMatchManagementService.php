<?php

namespace App\Application\Careers;

use App\Domain\Football\FormationRoles;
use App\Domain\Football\Match\FormationShape;
use App\Domain\Football\Match\Pitch;
use App\Domain\Football\PlayerDevelopmentPlans;
use App\Domain\Football\Position;
use App\Domain\Football\PositionSuitability;
use App\Domain\Football\TeamTactics;
use App\Models\Career;
use Illuminate\Support\Facades\DB;

final class LiveMatchManagementService
{
    public function __construct(
        private readonly SnapshotService $snapshots,
        private readonly FormationShape $formations,
    ) {}

    /** @param array<string, mixed> $command
     * @return array<string, mixed>
     */
    public function update(Career $career, array $command): array
    {
        return DB::transaction(function () use ($career, $command): array {
            $state = $this->snapshots->load($career);
            $world = &$state['football'];
            $fixtureIndex = (int) $command['fixture_index'];
            $report = &$this->report($world, $fixtureIndex);
            $management = &$report['live_management'];
            if (! is_array($management ?? null)) {
                throw new \DomainException('This match does not have an active managed-team state.');
            }

            $lineup = array_values(array_map('intval', $command['lineup']));
            $this->assertManagedLineup($world, $lineup, (string) $command['formation']);
            $operation = (string) $command['operation'];
            if ($operation === 'substitution') {
                $this->applySubstitution($management, $lineup, $command);
                PlayerDevelopmentPlans::recordSubstitution($world, $fixtureIndex,
                    (int) ($management['season'] ?? $world['calendar']['season']),
                    (int) $command['minute'], ($report['extra_time'] ?? false) ? 120 : 90,
                    (int) $command['outgoing_player_key'], (int) $command['incoming_player_key']);
            } else {
                $this->assertSamePlayers($management['lineup'], $lineup);
            }

            $tactics = TeamTactics::normalize($command['tactics'] ?? $management['tactics'] ?? []);
            $management['formation'] = (string) $command['formation'];
            $management['lineup'] = $lineup;
            $management['tactics'] = $tactics;
            $management['adjustments'][] = array_filter([
                'operation' => $operation,
                'minute' => (int) $command['minute'],
                'formation' => (string) $command['formation'],
                'lineup' => $lineup,
                'outgoing_player_key' => isset($command['outgoing_player_key']) ? (int) $command['outgoing_player_key'] : null,
                'incoming_player_key' => isset($command['incoming_player_key']) ? (int) $command['incoming_player_key'] : null,
            ], fn (mixed $value): bool => $value !== null);
            $management['adjustments'] = array_slice($management['adjustments'], -20);

            $this->snapshots->commit(
                $career,
                $state,
                'autosave',
                (int) $command['expected_version'],
                'live-match-'.$command['operation_id'],
            );

            return [
                'fixture_index' => $fixtureIndex,
                'version' => (int) $command['expected_version'] + 1,
                'formation' => $management['formation'],
                'tactics' => $management['tactics'],
                'substitutions_used' => (int) ($management['substitutions_used'] ?? 0),
                'lineup' => $this->publicLineup($world, $management),
            ];
        }, 3);
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    private function &report(array &$world, int $fixtureIndex): array
    {
        if ($fixtureIndex < 0) {
            $friendlySlot = $fixtureIndex + 4;
            if (! is_array($world['calendar']['friendly_match_reports'][$friendlySlot] ?? null)) {
                throw new \DomainException('The selected friendly match report does not exist.');
            }

            return $world['calendar']['friendly_match_reports'][$friendlySlot];
        }
        if (! is_array($world['match_reports'][$fixtureIndex] ?? null)) {
            throw new \DomainException('The selected match report does not exist.');
        }

        return $world['match_reports'][$fixtureIndex];
    }

    /** @param array<string, mixed> $world
     * @param  list<int>  $lineup
     */
    private function assertManagedLineup(array $world, array $lineup, string $formation): void
    {
        if (count($lineup) !== 11 || count(array_unique($lineup)) !== 11) {
            throw new \DomainException('The live formation must contain eleven distinct players.');
        }
        $players = array_column($world['players'], null, 'player_key');
        $humanClubKey = (int) $world['human_club_key'];
        $roles = FormationRoles::for($formation);
        foreach ($lineup as $index => $playerKey) {
            $player = $players[$playerKey] ?? null;
            if (! is_array($player) || (int) $player['club_key'] !== $humanClubKey) {
                throw new \DomainException('Every live-match player must belong to your club.');
            }
            if (($player['position'] ?? null) === Position::Goalkeeper->value && $roles[$index] !== Position::Goalkeeper) {
                throw new \DomainException("{$player['name']} is a goalkeeper and can only play in goal.");
            }
        }
    }

    /** @param array<string, mixed> $management
     * @param  list<int>  $lineup
     * @param  array<string, mixed>  $command
     */
    private function applySubstitution(array &$management, array $lineup, array $command): void
    {
        if ((int) ($management['substitutions_used'] ?? 0) >= 3) {
            throw new \DomainException('All three substitutions have already been used.');
        }
        $outgoing = (int) $command['outgoing_player_key'];
        $incoming = (int) $command['incoming_player_key'];
        if (! in_array($outgoing, $management['lineup'], true) || ! in_array($incoming, $management['bench'], true)) {
            throw new \DomainException('Choose an active player and an unused substitute.');
        }
        $expectedPlayers = array_values(array_map(
            fn (int $playerKey): int => $playerKey === $outgoing ? $incoming : $playerKey,
            $management['lineup'],
        ));
        $this->assertSamePlayers($expectedPlayers, $lineup);
        $management['bench'] = array_values(array_diff($management['bench'], [$incoming]));
        $management['engine_names'][$incoming] = $management['engine_names'][$outgoing] ?? null;
        unset($management['engine_names'][$outgoing]);
        $management['substitutions_used'] = (int) ($management['substitutions_used'] ?? 0) + 1;
    }

    /** @param list<int> $expected
     * @param  list<int>  $actual
     */
    private function assertSamePlayers(array $expected, array $actual): void
    {
        sort($expected);
        sort($actual);
        if ($expected !== $actual) {
            throw new \DomainException('The live formation may only rearrange players currently on the pitch.');
        }
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $management
     * @return list<array<string, mixed>>
     */
    private function publicLineup(array $world, array $management): array
    {
        $players = array_column($world['players'], null, 'player_key');
        $roles = FormationRoles::for((string) $management['formation']);
        $occurrences = [];
        $lineup = [];
        $managedLineup = array_map('intval', $management['lineup']);

        foreach ($managedLineup as $index => $playerKey) {
            $player = $players[$playerKey];
            $role = $roles[$index];
            $occurrence = $occurrences[$role->value] ?? 0;
            $occurrences[$role->value] = $occurrence + 1;
            $anchor = $this->formations->anchor(
                $role,
                $occurrence,
                (string) $management['side'],
                false,
                $management['tactics'],
            );
            $naturalPosition = Position::from((string) $player['position']);

            $lineup[] = [
                'selection_key' => $playerKey,
                'name' => (string) $player['name'],
                'engine_name' => (string) ($management['engine_names'][$playerKey] ?? $player['name']),
                'position' => $naturalPosition->value,
                'assigned_role' => $role->value,
                'suitability' => PositionSuitability::assess(
                    $naturalPosition,
                    $role,
                    (string) $management['formation'],
                    $playerKey,
                    (string) $player['skill'],
                )['label'],
                'skill' => (string) $player['skill'],
                'frame_anchor' => [
                    'x' => Pitch::percentX($anchor['x']),
                    'y' => Pitch::percentY($anchor['y']),
                ],
            ];
        }

        return $lineup;
    }
}
