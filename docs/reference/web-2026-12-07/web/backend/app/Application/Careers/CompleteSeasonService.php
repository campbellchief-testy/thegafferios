<?php

namespace App\Application\Careers;

use App\Domain\Football\SeasonEngine;
use App\Models\Career;
use Illuminate\Support\Facades\DB;

final class CompleteSeasonService
{
    public function __construct(
        private readonly SnapshotService $snapshots,
        private readonly SeasonEngine $seasons,
    ) {}

    /** @return array<string, mixed> */
    public function complete(Career $career, int $expectedVersion): array
    {
        return DB::transaction(function () use ($career, $expectedVersion): array {
            $state = $this->snapshots->load($career);
            $state['football'] = $this->seasons->complete($state['football']);
            $career->forceFill(['game_week' => 52])->save();
            $this->snapshots->commit($career, $state, 'autosave', $expectedVersion, 'season-complete-'.$career->season);
            $world = $state['football'];

            return [
                'season' => (int) $career->season, 'stage' => $world['calendar']['stage'],
                'matches_completed' => count($world['match_reports']),
                'fa_cup_winner' => $world['clubs'][$world['cups']['FA Cup']['winner']]['name'],
                'league_cup_winner' => $world['clubs'][$world['cups']['League Cup']['winner']]['name'],
                'national_league_promoted' => $world['clubs'][$world['national_exchange']['promoted']]['name'],
                'league_two_relegated' => $world['clubs'][$world['national_exchange']['relegated']]['name'],
            ];
        }, 3);
    }
}
