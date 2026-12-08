<?php

declare(strict_types=1);

/** Development capture only: no installed-game PHP dependency. */
const MATCH_ORACLE_COMMIT = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const WORLD_CAPTURE_SHA = '4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99';

function matchProcess(array $command): string
{
    $process = proc_open($command, [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
    if (! is_resource($process)) {
        throw new RuntimeException('Cannot start controlled oracle process.');
    }
    fclose($pipes[0]);
    $stdout = stream_get_contents($pipes[1]);
    stream_get_contents($pipes[2]);
    fclose($pipes[1]);
    fclose($pipes[2]);
    if (proc_close($process) !== 0 || ! is_string($stdout)) {
        throw new RuntimeException('Controlled oracle process failed; no trace/body emitted.');
    }

    return trim($stdout);
}

function matchHash(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec): string
{
    return hash('sha256', $codec->canonicalBytes(['value' => $value]));
}

/** @return list<array{path:string,php_type:string,ieee754_be_hex:string,canonical:string}> */
function matchFloatPaths(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec, string $path = ''): array
{
    if (is_float($value)) {
        return [['path' => $path, 'php_type' => 'float', 'ieee754_be_hex' => bin2hex(pack('E', $value)), 'canonical' => $codec->canonicalBytes(['value' => $value])]];
    }
    $found = [];
    if (is_array($value)) {
        foreach ($value as $key => $child) {
            $found = [...$found, ...matchFloatPaths($child, $codec, $path.'/'.str_replace(['~', '/'], ['~0', '~1'], (string) $key))];
        }
    }

    return $found;
}

/** @return list<array<string,mixed>> */
function matchNumericCases(array $reports, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $numbers = [];
    foreach ([0.0, -0.0, 0.5, 1.5, 2.5, -0.5, -1.5, -2.5, 1.005, 2.675, -2.675, 0.1 + 0.2, 1.0e-7, 1.0e-6, 1.0e20, 1.0e21] as $index => $value) {
        $numbers[] = ['id' => 'literal-'.$index, 'value' => $value, 'source' => null];
    }
    $seen = [];
    foreach ($reports as $caseId => $outputs) {
        foreach ($outputs as $output => $report) {
            foreach (matchFloatPaths($report, $codec) as $row) {
                if (isset($seen[$row['ieee754_be_hex']])) {
                    continue;
                }
                $seen[$row['ieee754_be_hex']] = true;
                $numbers[] = ['id' => 'report-'.count($seen), 'value' => unpack('Evalue', hex2bin($row['ieee754_be_hex']))['value'], 'source' => ['case_id' => $caseId, 'output' => $output, 'path' => $row['path']]];
            }
        }
    }
    $captured = [];
    foreach ($numbers as $number) {
        $value = $number['value'];
        $rounds = [];
        foreach ([0, 1, 2] as $precision) {
            $rounded = round($value, $precision);
            $rounds[] = ['precision' => $precision, 'result_ieee754_be_hex' => bin2hex(pack('E', $rounded)), 'expected_canonical' => $codec->canonicalBytes(['value' => $rounded]), 'expected_int' => $precision === 0 && abs($rounded) < 1.0e15 ? (int) $rounded : null];
        }
        $captured[] = ['id' => $number['id'], 'input_php_type' => 'float', 'input_ieee754_be_hex' => bin2hex(pack('E', $value)), 'source' => $number['source'], 'expected_canonical' => $codec->canonicalBytes(['value' => $value]), 'rounds' => $rounds];
    }

    return $captured;
}

/** @return list<array<string,mixed>> */
function matchHelpers(array $world, string $worldId, array $home, array $away, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $rows = [];
    $add = function (string $kind, array $input, mixed $expected) use (&$rows): void {
        $rows[] = ['kind' => $kind, 'id' => $kind.'-'.count($rows), 'input' => $input, 'expected' => $expected];
    };
    $defaults = App\Domain\Football\TeamTactics::defaults();
    $tactics = [$defaults, ['positioning' => 'push-forward', 'possession' => 'pass-quickly', 'passing' => 'long-passes', 'aggression' => 'go-in-hard', 'defence' => 'full-pitch', 'offside' => 'offside-trap', 'marking' => 'man-to-man'], ['positioning' => 'push-forward'], ['possession' => 'pass-quickly'], ['passing' => 'long-passes', 'marking' => 'man-to-man'], ['aggression' => 'go-in-hard', 'offside' => 'offside-trap'], ['defence' => 'full-pitch']];
    foreach (App\Domain\Football\FormationRoles::SUPPORTED as $formation) {
        foreach ($tactics as $input) {
            $normalized = App\Domain\Football\TeamTactics::normalize($input);
            $add('formation_tactics', ['formation' => $formation, 'tactics' => $input], ['roles' => array_map(fn ($role): string => $role->value, App\Domain\Football\FormationRoles::for($formation)), 'normalized' => $normalized, 'units' => array_combine(['defence', 'midfield', 'attack'], array_map(fn (string $unit): int => App\Domain\Football\TeamTactics::unitModifier($normalized, $unit), ['defence', 'midfield', 'attack'])), 'mentality' => App\Domain\Football\TeamTactics::mentality($normalized), 'profile' => App\Domain\Football\TeamTactics::formationProfile($formation, $normalized)]);
        }
    }
    $players = array_column($world['players'], null, 'player_key');
    foreach (array_unique([...$home['starting'], ...$home['bench'], ...$away['starting'], ...$away['bench']]) as $key) {
        $player = $players[$key];
        $add('player_skills', ['player' => $player], ['attributes' => App\Domain\Football\PlayerAttributes::forPlayer($player), 'profile' => App\Domain\Football\PlayerSkillProfile::forPlayer($player), 'experience' => App\Domain\Football\PlayerInfluence::experience($player), 'leadership' => App\Domain\Football\PlayerInfluence::leadership($player), 'match_ability' => App\Domain\Football\WunderKid::matchAbility($player)]);
    }
    foreach (App\Domain\Football\Position::cases() as $natural) {
        foreach (App\Domain\Football\Position::cases() as $assigned) {
            $add('suitability', ['natural' => $natural->value, 'assigned' => $assigned->value, 'formation' => '4-4-2-standard', 'player_key' => 0, 'skill' => 'Good'], ['assessment' => App\Domain\Football\PositionSuitability::assess($natural, $assigned, '4-4-2-standard', 0, 'Good'), 'unit' => App\Domain\Football\PositionSuitability::unit($assigned)]);
        }
    }
    $confidence = new App\Domain\Football\SquadConfidence;
    foreach ([-1, 0, 114, 115, 184, 185, 204, 229, 230, 254, 255, 256] as $rating) {
        $add('confidence', ['confidence' => $rating], $confidence->effectiveRating($rating));
    }
    $strengths = new App\Domain\Football\TeamStrengthCalculator($confidence);
    foreach ([[$home, true], [$away, false]] as [$selection, $isHome]) {
        $input = ['world_id' => $worldId, 'starting' => $selection['starting'], 'formation' => $selection['formation'], 'home' => $isHome, 'tactics' => $selection['tactics'], 'individual_tactics' => $selection['individual_tactics']];
        $add('strength', $input, $strengths->calculate($world, $selection['starting'], $selection['formation'], $isHome, $selection['tactics'], $selection['individual_tactics']));
    }
    $validator = new App\Domain\Football\LineupValidator(new App\Domain\Football\InternationalDuty);
    $human = $world['human_club_key'];
    $variants = [
        ['starting' => $home['starting'], 'bench' => $home['bench'], 'formation' => $home['formation'], 'player_mutations' => []],
        ['starting' => array_slice($home['starting'], 0, 10)],
        ['starting' => [$home['starting'][0], ...array_slice($home['starting'], 0, 10)]],
        ['starting' => [$away['starting'][0], ...array_slice($home['starting'], 1)]],
        ['formation' => 'unsupported-formation'],
        ['bench' => [...$home['bench'], array_find(array_keys($players), fn (int $key): bool => $players[$key]['club_key'] === $human && ! in_array($key, [...$home['starting'], ...$home['bench']], true))]],
        ['starting' => [$home['starting'][1], $home['starting'][0], ...array_slice($home['starting'], 2)]],
        ['player_mutations' => [['player_key' => $home['starting'][1], 'fields' => ['injury_matches' => 1]]]],
        ['player_mutations' => [['player_key' => $home['starting'][1], 'fields' => ['registered' => false]]]],
        ['player_mutations' => [['player_key' => $home['starting'][1], 'fields' => ['squad_status' => 'reserve']]]],
    ];
    foreach ($variants as $variant) {
        $input = ['world_id' => $worldId, 'club_key' => $human, 'starting' => $variant['starting'] ?? $home['starting'], 'bench' => $variant['bench'] ?? $home['bench'], 'formation' => $variant['formation'] ?? $home['formation'], 'player_mutations' => $variant['player_mutations'] ?? []];
        $probe = $world;
        foreach ($input['player_mutations'] as $mutation) {
            $index = array_find_key($probe['players'], fn (array $player): bool => $player['player_key'] === $mutation['player_key']);
            $probe['players'][$index] = [...$probe['players'][$index], ...$mutation['fields']];
        }
        $before = matchHash($probe, $codec);
        $error = null;
        $message = null;
        try {
            $validator->validate($probe, $human, $input['starting'], $input['bench'], $input['formation']);
        } catch (DomainException $exception) {
            $error = $exception::class;
            $message = $exception->getMessage();
        }
        $add('validation', $input, ['error_class' => $error, 'error_message' => $message, 'world_unchanged' => $before === matchHash($probe, $codec)]);
    }
    $contests = new App\Domain\Football\Match\ContestResolver;
    $attempts = new App\Domain\Football\Match\AttemptResolver($contests);
    foreach ([0, 1, 65535] as $initial) {
        $rng = new App\Domain\Football\SeededRandom($initial);
        foreach ([[120, 90, 110, 100, true, false], [1, 255, 255, 1, true, true], [255, 1, 1, 255, true, false], [0, 0, 0, 0, false, true], [120, 90, 110, 100, false, true], [255, 1, 255, 1, true, true], [0, 255, 0, 255, true, true], [255, 0, 255, 0, false, false]] as [$a, $b, $accuracy, $keeper, $valid, $own]) {
            $input = ['seed' => $rng->state(), 'attempt_strength' => $a, 'block_strength' => $b, 'accuracy_strength' => $accuracy, 'goalkeeper_strength' => $keeper, 'valid' => $valid, 'deflection_can_be_own_goal' => $own];
            $outcome = $attempts->resolve($a, $b, $accuracy, $keeper, $rng, $valid, $own);
            $add('attempt', $input, ['outcome' => $outcome->value, 'final_state' => $rng->state()]);
        }
    }
    $patterns = new App\Domain\Football\Match\GoalPatternResolver;
    foreach (App\Domain\Football\FormationRoles::SUPPORTED as $formation) {
        foreach ($tactics as $index => $inputTactics) {
            $rng = new App\Domain\Football\SeededRandom($index * 97);
            $input = ['seed' => $rng->state(), 'tactics' => App\Domain\Football\TeamTactics::normalize($inputTactics), 'formation' => $formation, 'player_keys' => $home['starting'], 'scorer_key' => $home['starting'][10]];
            $roles = array_combine($home['starting'], App\Domain\Football\FormationRoles::for($formation));
            $type = $patterns->select($input['tactics'], $roles, $rng);
            $assist = $patterns->assistPlayerKey($type, $home['starting'], $roles, $input['scorer_key'], $rng);
            $add('goal_pattern', $input, ['type' => $type->value, 'assist_player_key' => $assist, 'final_state' => $rng->state()]);
        }
    }

    return $rows;
}

/** @return array<string,mixed> */
function captureMatches(string $root): array
{
    if (PHP_INT_SIZE !== 8 || ini_get('memory_limit') !== '512M') {
        throw new RuntimeException('Requires64-bit PHP with memory_limit=512M.');
    }
    $worldTool = __DIR__.'/capture_local_world_oracles.php';
    if (! hash_equals(WORLD_CAPTURE_SHA, hash_file('sha256', $worldTool))) {
        throw new RuntimeException('The approved B world capture source changed.');
    }
    $scratch = tempnam(sys_get_temp_dir(), 'gaffer-match-world-');
    if ($scratch === false) {
        throw new RuntimeException('Cannot allocate controlled world scratch file.');
    }
    try {
        matchProcess([PHP_BINARY, '-d', 'memory_limit=512M', $worldTool, '--oracle-root='.$root, '--output='.$scratch]);
        $generated = json_decode(file_get_contents($scratch), true, flags: JSON_THROW_ON_ERROR);
    } finally {
        unlink($scratch);
    }
    if ($generated['oracle']['commit'] !== MATCH_ORACLE_COMMIT) {
        throw new RuntimeException('Unexpected oracle commit.');
    }
    $worlds = [];
    $worldMetadata = [];
    foreach (array_slice($generated['cases'], 0, 2) as $case) {
        $worlds[$case['id']] = $case['expected_world'];
        $worldMetadata[] = ['id' => $case['id'], 'input' => $case['input'], 'canonical_sha256' => $case['canonical_sha256']];
    }
    $oracle = $generated['oracle'];
    unset($generated);
    require $root.'/web/backend/vendor/autoload.php';
    date_default_timezone_set('UTC');
    ini_set('serialize_precision', '-1');
    $codec = new App\Infrastructure\Persistence\SnapshotCodec;
    $container = new Illuminate\Container\Container;
    $selector = $container->make(App\Domain\Football\SeasonEngine::class);
    $compatibility = $container->make(App\Domain\Football\MatchEngine::class);
    $spatial = $container->make(App\Domain\Football\Match\SpatialMatchEngine::class);
    $validator = $container->make(App\Domain\Football\LineupValidator::class);
    $reflection = new ReflectionClass(App\Application\Careers\PlayMatchService::class);
    $projector = $reflection->newInstanceWithoutConstructor();
    $reflection->getProperty('projector')->setValue($projector, new App\Domain\Football\TimelineProjector);
    $invoke = fn (string $method, array $args): mixed => $reflection->getMethod($method)->invokeArgs($projector, $args);
    $plans = [
        ['id' => 'first-friendly-custom-packed', 'world_id' => 'custom-seed0', 'friendly' => true, 'packed' => true],
        ['id' => 'first-friendly-nonzero-planned-individual-unpacked', 'world_id' => 'existing-division-0', 'friendly' => true, 'packed' => false],
        ...array_map(fn (int $seed): array => ['id' => 'kernel-seed'.$seed.'-knockout-packed', 'world_id' => 'custom-seed0', 'friendly' => false, 'packed' => true, 'seed' => $seed], [1, 2, 16]),
    ];
    $cases = [];
    $floatSources = [];
    $helpers = null;
    foreach ($plans as $plan) {
        $world = $worlds[$plan['world_id']];
        $before = hash('sha256', $codec->canonicalBytes($world));
        $fixture = $plan['friendly'] ? $invoke('friendlyFixture', [$world, -4]) : null;
        $homeClub = $fixture['home_club_key'] ?? 0;
        $awayClub = $fixture['away_club_key'] ?? 19;
        $home = $selector->selection($world, $homeClub);
        $away = $selector->selection($world, $awayClub);
        $home['compact_frames'] = $away['compact_frames'] = $plan['packed'];
        $home['user_controlled'] = $plan['friendly'];
        $away['user_controlled'] = false;
        if ($plan['id'] === 'first-friendly-nonzero-planned-individual-unpacked') {
            $players = array_column($world['players'], null, 'player_key');
            $incoming = array_find($home['bench'], fn (int $key): bool => $players[$key]['position'] !== App\Domain\Football\Position::Goalkeeper->value);
            if (! is_int($incoming)) {
                throw new RuntimeException('No legal outfield bench player.');
            }
            $home['planned_substitutions'] = [['outgoing_player_key' => $home['starting'][10], 'incoming_player_key' => $incoming, 'earliest_minute' => 60]];
            $home['individual_tactics'] = [$home['starting'][10] => ['passing' => 'long-passes', 'possession' => 'pass-quickly']];
        }
        $validator->validate($world, $homeClub, $home['starting'], $home['bench'], $home['formation']);
        $validator->validate($world, $awayClub, $away['starting'], $away['bench'], $away['formation']);
        if ($helpers === null) {
            $helpers = matchHelpers($world, $plan['world_id'], $home, $away, $codec);
        }
        $seed = $plan['seed'] ?? App\Application\Careers\SeededMatchKey::forFriendly($world['base_seed'], 0);
        $legacy = $compatibility->play($world, $homeClub, $awayClub, $home, $away, $seed, ! $plan['friendly']);
        $result = $spatial->play($world, $homeClub, $awayClub, $home, $away, $seed, ! $plan['friendly']);
        if ([$legacy['home_goals'], $legacy['away_goals']] !== [$result['home_goals'], $result['away_goals']] || count($result['goals']) !== $result['home_goals'] + $result['away_goals']) {
            throw new RuntimeException('Compatibility/spatial accepted scores diverged.');
        }
        $public = null;
        $compact = null;
        if ($fixture !== null) {
            $copy = $result;
            $copy['stadium'] = (new App\Domain\Football\Match\StadiumPresentation)->forMatch($world['clubs'][$homeClub], $fixture);
            $deferred = $invoke('deferReplayFrames', [&$copy]);
            $compact = $invoke('storedReport', [$copy, -4, $fixture]);
            $public = $invoke('publicResult', [&$copy, 'full']);
            $public['frames'] = $invoke('restorePublicFrames', [$deferred]);
            $public['lineups'] = ['home' => $invoke('publicLineup', [$world, $home['starting'], $home['formation']]), 'away' => $invoke('publicLineup', [$world, $away['starting'], $away['formation']])];
            $public['formations'] = ['home' => $home['formation'], 'away' => $away['formation']];
            $public['tactics'] = ['home' => $home['tactics'], 'away' => $away['tactics']];
            $public['playback_mode'] = 'full';
            $public['fixture_index'] = -4;
            $public['fixture_date'] = $fixture['date'];
            $public['competition'] = $fixture['competition'];
            $public['competition_round'] = $fixture['round'];
            unset($copy, $deferred);
        }
        $outputs = ['compatibility' => $legacy, 'spatial' => $result, 'public' => $public, 'compact' => $compact];
        $floats = array_map(fn ($output): array => matchFloatPaths($output, $codec), $outputs);
        $floatSources[$plan['id']] = $outputs;
        $cases[] = ['id' => $plan['id'], 'scenario_kind' => $plan['friendly'] ? 'actual-first-friendly-kernel-and-pure-viewer-projection' : 'kernel-branch-probe-not-owned-calendar-fixture', 'world_id' => $plan['world_id'], 'world_sha256_before_selection' => $before, 'world_sha256_after_selection' => hash('sha256', $codec->canonicalBytes($world)), 'home_club_key' => $homeClub, 'away_club_key' => $awayClub, 'match_seed' => $seed, 'knockout' => ! $plan['friendly'], 'two_leg_context' => null, 'home_selection' => $home, 'away_selection' => $away, 'compact_frames' => $plan['packed'], 'expected_compatibility' => $legacy, 'expected_spatial' => $result, 'compatibility_sha256' => hash('sha256', $codec->canonicalBytes($legacy)), 'spatial_sha256' => hash('sha256', $codec->canonicalBytes($result)), 'expected_public' => $public, 'expected_compact' => $compact, 'public_sha256' => $public === null ? null : hash('sha256', $codec->canonicalBytes($public)), 'compact_sha256' => $compact === null ? null : hash('sha256', $codec->canonicalBytes($compact)), 'float_paths' => $floats, 'observed_features' => ['score' => [$result['home_goals'], $result['away_goals']], 'actions' => count($result['timeline']), 'frames' => count($result['frames']), 'injuries' => count($result['injuries']), 'cards' => count($result['cards']), 'substitutions' => count($result['substitutions']), 'extra_time' => $result['extra_time'], 'penalties' => $result['penalties'], 'compatibility_final_seed' => $legacy['final_seed'], 'spatial_initial_seed' => $legacy['final_seed'], 'spatial_final_seed' => $result['final_seed']]];
        unset($world, $legacy, $result, $public, $compact, $outputs);
    }
    $numeric = matchNumericCases([...$floatSources, 'helpers' => ['helper_cases' => $helpers]], $codec);
    unset($floatSources, $worlds);
    foreach (get_declared_classes() as $class) {
        if (! str_starts_with($class, 'App\\')) {
            continue;
        }
        $file = realpath((new ReflectionClass($class))->getFileName());
        if (! is_string($file) || ! str_starts_with($file, $root.'/web/backend/app/')) {
            throw new RuntimeException('App class resolved outside the pinned oracle.');
        }
        $oracle['source_pins'][substr($file, strlen($root) + 1)] = hash_file('sha256', $file);
    }
    ksort($oracle['source_pins'], SORT_STRING);
    $oracle['world_capture_source_sha256'] = WORLD_CAPTURE_SHA;
    $oracle['capture_boundary'] = 'Fresh synchronous actual B WorldFactory CLI, then actual compatibility and spatial methods; no gameplay API/receipt/state persistence';
    $oracle['serialize_precision'] = ini_get('serialize_precision');
    $oracle['number_policy'] = 'Exact PHP types/IEEE754 bits and actual canonical bytes. No broad tolerance or output normalization.';
    $oracle['canonical_hash_format'] = 'Full result hashes are actual SnapshotCodec.canonicalBytes(result); helper scalar hashes use {value:...} where stated.';
    if (matchProcess(['git', '--no-optional-locks', '-C', $root, 'rev-parse', 'HEAD']) !== MATCH_ORACLE_COMMIT || matchProcess(['git', '--no-optional-locks', '-C', $root, 'status', '--porcelain', '--untracked-files=no']) !== '') {
        throw new RuntimeException('Oracle revision/clean fence changed.');
    }

    return ['schema_version' => 1, 'oracle' => $oracle, 'worlds' => $worldMetadata, 'helper_cases' => $helpers, 'numeric_cases' => $numeric, 'cases' => $cases];
}

try {
    $options = getopt('', ['oracle-root:', 'output:', 'verify']);
    $root = isset($options['oracle-root']) ? realpath($options['oracle-root']) : false;
    if ($root === false || ! is_dir($root)) {
        throw new InvalidArgumentException('Usage: php -d memory_limit=512M capture_local_match_oracles.php --oracle-root=/path/to/pinned/thegafferweb [--output=/path/to/fixture.json] [--verify]');
    }
    $output = $options['output'] ?? dirname(__DIR__, 2).'/fixtures/local-match003/match-kernel-v1.json';
    $fixture = captureMatches($root);
    $bytes = json_encode($fixture, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR)."\n";
    if (array_key_exists('verify', $options)) {
        if (! is_file($output) || ! hash_equals(hash('sha256', $bytes), hash_file('sha256', $output))) {
            throw new RuntimeException('Match fixture differs from actual PHP capture.');
        }
    } elseif (! is_dir(dirname($output)) || file_put_contents($output, $bytes) !== strlen($bytes)) {
        throw new RuntimeException('Cannot write requested match fixture.');
    }
    echo json_encode(['result' => array_key_exists('verify', $options) ? 'verified' : 'captured', 'fixture_sha256' => hash('sha256', $bytes), 'bytes' => strlen($bytes), 'cases' => count($fixture['cases']), 'helper_cases' => count($fixture['helper_cases']), 'numeric_cases' => count($fixture['numeric_cases']), 'float_paths' => array_map(fn (array $case): int => array_sum(array_map('count', $case['float_paths'])), $fixture['cases']), 'peak_memory_bytes' => memory_get_peak_usage(true)], JSON_THROW_ON_ERROR)."\n";
} catch (Throwable $exception) {
    fwrite(STDERR, $exception::class.': '.$exception->getMessage()."\n");
    exit(1);
}
