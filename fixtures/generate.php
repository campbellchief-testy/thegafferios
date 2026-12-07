<?php

declare(strict_types=1);

// Replay fixture adapter: no HTTP bootstrap, .env, account, database or production save.
$backend = realpath($argv[1] ?? '/Users/lukecampbell/GitHub/thegafferweb/web/backend');
if ($backend === false || ! is_file($backend.'/vendor/autoload.php')) {
    throw new RuntimeException('Pass the inspected web/backend directory with installed Composer dependencies.');
}
$sourceManifest = json_decode(file_get_contents(dirname(__DIR__).'/docs/reference/web-2026-12-07/manifest.json'), true, flags: JSON_THROW_ON_ERROR);
foreach ($sourceManifest['files'] as $entry) {
    $sourceFile = dirname($backend, 2).'/'.$entry['path'];
    if (! is_file($sourceFile) || hash_file('sha256', $sourceFile) !== $entry['sha256']) {
        throw new RuntimeException('Source differs from captured baseline: '.$entry['path']);
    }
}
require $backend.'/vendor/autoload.php';
$app = new Illuminate\Foundation\Application($backend);
Illuminate\Support\Facades\Facade::setFacadeApplication($app);
Illuminate\Support\Facades\Schema::swap(new class {
    public function hasTable(string $name): bool { return false; }
});
$world = $app->make(App\Domain\Football\WorldFactory::class)->create(0x4741, 'Fixture FC');
$selector = $app->make(App\Domain\Football\SeasonEngine::class);
$home = $selector->selection($world, 0);
$away = $selector->selection($world, 19);
$home['compact_frames'] = $away['compact_frames'] = true;
$home['tactics']['aggression'] = $away['tactics']['aggression'] = 'go-in-hard';
$home['user_controlled'] = true;
$away['user_controlled'] = false;
$legacy = $app->make(App\Domain\Football\MatchEngine::class);
$spatial = $app->make(App\Domain\Football\Match\SpatialMatchEngine::class);
// Reuse the exact current public projection, without constructing persistence services.
$reflection = new ReflectionClass(App\Application\Careers\PlayMatchService::class);
$projection = $reflection->newInstanceWithoutConstructor();
$reflection->getProperty('projector')->setValue($projection, new App\Domain\Football\TimelineProjector);
$invoke = static fn (string $method, array $args): mixed => $reflection->getMethod($method)->invokeArgs($projection, $args);
$needed = ['injury-home', 'injury-away', 'penalty-saved', 'penalty-post', 'penalty-crossbar', 'penalty-over', 'penalty-wide'];
$selected = [0x9020 => ['goal']];
for ($seed = 1; $seed <= 1000 && $needed !== []; $seed++) {
    $candidate = $legacy->play($world, 0, 19, $home, $away, $seed, true);
    $features = [];
    foreach ($candidate['timeline'] as $action) {
        if ($action['outcome'] === 'injury') {
            $features[] = 'injury-'.$action['side'];
        }
        if (isset($action['penalty_miss_type'])) {
            $features[] = 'penalty-'.$action['penalty_miss_type'];
        }
    }
    $new = array_values(array_intersect($needed, array_unique($features)));
    if ($new !== []) {
        $selected[$seed] = $new;
        $needed = array_values(array_diff($needed, $new));
    }
}
$entries = [];
$verify = in_array('--verify', $argv, true);
$buildReport = static function (array $matchWorld, int $homeClub, int $awayClub, array $homeSelection, array $awaySelection, int $seed, bool $knockout, string $date) use ($spatial, $invoke): array {
    $result = $spatial->play($matchWorld, $homeClub, $awayClub, $homeSelection, $awaySelection, $seed, $knockout);
    if (count($result['goals']) !== $result['home_goals'] + $result['away_goals']) {
        throw new RuntimeException('Engine goals fail score reconciliation.');
    }
    $deferred = $invoke('deferReplayFrames', [&$result]);
    $report = $invoke('publicResult', [&$result, 'full']);
    $report['frames'] = $invoke('restorePublicFrames', [$deferred]);
    $report['lineups'] = [
        'home' => $invoke('publicLineup', [$matchWorld, $homeSelection['starting'], $homeSelection['formation']]),
        'away' => $invoke('publicLineup', [$matchWorld, $awaySelection['starting'], $awaySelection['formation']]),
    ];
    $report['formations'] = ['home' => $homeSelection['formation'], 'away' => $awaySelection['formation']];
    $report['tactics'] = ['home' => $homeSelection['tactics'], 'away' => $awaySelection['tactics']];
    $report['fixture_index'] = $knockout ? 0 : -4;
    $report['competition'] = $knockout ? 'Fixture knockout' : 'Pre-season friendly';
    $report['competition_round'] = 1;
    $report['fixture_date'] = $date;
    $report['playback_mode'] = 'full';
    $report['stadium'] = (new App\Domain\Football\Match\StadiumPresentation)->forMatch($matchWorld['clubs'][$homeClub], ['date' => $date]);
    return $report;
};
$saveReport = static function (string $id, string $path, array $report, array $inputs, array $features, string $kind = 'authoritative-domain-replay', ?array $derivation = null) use (&$entries, $verify): void {
    $bytes = json_encode($report, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE)."\n";
    if ($verify) {
        if (! is_file(__DIR__.'/'.$path) || file_get_contents(__DIR__.'/'.$path) !== $bytes) {
            throw new RuntimeException('Fixture differs: '.$path);
        }
    } else {
        file_put_contents(__DIR__.'/'.$path, $bytes);
    }
    $highlights = [];
    foreach ($report['timeline'] as $action) {
        if (in_array($action['outcome'], ['goal', 'own-goal', 'injury', 'save', 'penalty-kick-scored', 'penalty-kick-missed'], true) || isset($action['penalty_miss_type'])) {
            $highlights[] = ['action_id' => $action['action_id'], 'outcome' => $action['outcome'], 'side' => $action['side'], 'penalty_miss_type' => $action['penalty_miss_type'] ?? null];
        }
    }
    $entries[] = ['fixture_id' => $id, 'path' => $path, 'sha256' => hash('sha256', $bytes), 'world_seed' => 0x4741, 'match_seed' => $inputs['match_seed'], 'knockout' => $inputs['knockout'], 'candidate_features' => $features, 'engine_version' => $report['engine_version'], 'ruleset' => $report['ruleset'], 'score' => [$report['home_goals'], $report['away_goals']], 'penalties' => $report['penalties'], 'frames' => count($report['frames'] ?? []), 'highlights' => $highlights, 'generation_kind' => $kind, 'inputs' => $inputs, 'derivation' => $derivation, 'stadium' => $report['stadium'], 'resolved_strips' => ['home' => $report['team_colours']['home']['strip'], 'away' => $report['team_colours']['away']['strip']]];
    echo ($verify ? 'Verified ' : 'Generated ').$path.' ('.strlen($bytes).' bytes)'.PHP_EOL;
};
$original = null;
foreach ($selected as $seed => $features) {
    $knockout = $seed !== 0x9020;
    $report = $buildReport($world, 0, 19, $home, $away, $seed, $knockout, '2026-11-07');
    $saveReport('REPLAY-'.$seed, 'reports/seed-'.$seed.'.json', $report, ['home_club_key' => 0, 'away_club_key' => 19, 'home_selection' => $home, 'away_selection' => $away, 'match_seed' => $seed, 'knockout' => $knockout, 'fixture_date' => '2026-11-07'], $features);
    if ($seed === 0x9020) {
        $original = $report;
    }
}
foreach ([['small-day', 62, 19, 'small', '2026-07-08'], ['small-night', 62, 19, 'small', '2026-11-07'], ['medium-day', 30, 19, 'medium', '2026-07-08'], ['medium-night', 30, 19, 'medium', '2026-11-07'], ['large-day-clash', 0, 7, 'large', '2026-07-08']] as [$name, $homeClub, $awayClub, $size, $date]) {
    $homeSelection = $selector->selection($world, $homeClub);
    $awaySelection = $selector->selection($world, $awayClub);
    $homeSelection['compact_frames'] = $awaySelection['compact_frames'] = true;
    $homeSelection['user_controlled'] = true;
    $awaySelection['user_controlled'] = false;
    $report = $buildReport($world, $homeClub, $awayClub, $homeSelection, $awaySelection, 0x9020, false, $date);
    if ($report['stadium']['size'] !== $size || $report['stadium']['night'] !== str_contains($name, 'night')) {
        throw new RuntimeException('Requested stadium coverage not produced by source: '.$name);
    }
    if ($name === 'large-day-clash' && $report['team_colours']['away']['strip'] === 'home') {
        throw new RuntimeException('Source did not resolve the intended primary-strip clash.');
    }
    $saveReport('RENDERER-'.$name, 'reports/'.$name.'.json', $report, ['home_club_key' => $homeClub, 'away_club_key' => $awayClub, 'home_selection' => $homeSelection, 'away_selection' => $awaySelection, 'match_seed' => 0x9020, 'knockout' => false, 'fixture_date' => $date], [$name]);
}
$compact = $original;
$invoke('compactHistoricalMatchReport', [&$compact]);
unset($compact['frame_player_identities']);
$saveReport('DERIVED-compact-legacy', 'reports/compact-legacy.json', $compact, ['match_seed' => 0x9020, 'knockout' => false], ['legacy-no-frames'], 'derived-compatibility-report', ['source_fixture_id' => 'REPLAY-36896', 'transformation' => 'Current source compactHistoricalMatchReport applied to the real report; remove unused frame identity table. Not a historical save export.']);
$blue = ['primary' => '#2457C5', 'secondary' => '#2457C5', 'shorts' => '#2457C5', 'accent' => '#FFFFFF', 'goalkeeper' => '#F6C945', 'pattern' => 'solid', 'source' => 'generated'];
$blockedAlternatives = [...$blue, 'away_kit' => $blue, 'third_kit' => $blue];
$fallback = $original;
$fallback['team_colours'] = (new App\Domain\Football\ClubColourResolver)->forMatch($blue, $blockedAlternatives);
if ($fallback['team_colours']['away']['strip'] !== 'generated') {
    throw new RuntimeException('Source colour resolver did not generate a fallback.');
}
$saveReport('DERIVED-generated-kit-fallback', 'reports/generated-kit-fallback.json', $fallback, ['match_seed' => 0x9020, 'knockout' => false, 'home_kit' => $blue, 'away_kit' => $blockedAlternatives], ['generated-kit-fallback'], 'derived-presentation-report', ['source_fixture_id' => 'REPLAY-36896', 'transformation' => 'Replace only team_colours using actual source ClubColourResolver with explicit synthetic same-colour home/away/third inputs; all result/events unchanged.']);
$manifest = ['schema_version' => 2, 'source_head' => '3b755533297da1ef0e521a8fcea5e05cf6e9a49c', 'data_bundle_sha256' => hash_file('sha256', $backend.'/resources/game-data/next-world-v1.json'), 'purpose' => 'Deterministic renderer fixtures; not a career/API transaction or evidence of live settlement.', 'inputs' => ['home_club_key' => 0, 'away_club_key' => 19, 'human_club_name' => 'Fixture FC', 'home_selection' => $home, 'away_selection' => $away, 'fixture_date' => '2026-11-07'], 'state_effects' => ['career_version' => null, 'ledger' => null, 'credits' => 0, 'database_touched' => false], 'reports' => $entries, 'unresolved_generated_features' => $needed, 'pending_fixtures' => ['real saved-career happy/decisions/unknown-write transactions', 'substitutions exhausted interruption', 'transfer eligibility and budget boundary states', 'European legs/groups and season rollover']];
$bytes = json_encode($manifest, JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE)."\n";
if ($verify) {
    if (file_get_contents(__DIR__.'/manifest.json') !== $bytes) {
        throw new RuntimeException('Manifest differs.');
    }
} else {
    file_put_contents(__DIR__.'/manifest.json', $bytes);
}
