<?php

declare(strict_types=1);

/** Development-only actual service oracle; never called by the installed game. */
const AFTERMATH_ORACLE_COMMIT = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const AFTERMATH_WORLD_TOOL_SHA = '4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99';

function aftermathProcess(array $arguments): string
{
    $process = proc_open($arguments, [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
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

function aftermathHash(array $value, App\Infrastructure\Persistence\SnapshotCodec $codec): string
{
    return hash('sha256', $codec->canonicalBytes($value));
}

/** Actual Eloquent/DB only for unkeyed service execution; no account/wallet tables. */
function aftermathDatabase(): array
{
    $container = new Illuminate\Container\Container;
    $container->instance('config', new Illuminate\Config\Repository(['database' => ['connections' => []]]));
    Illuminate\Container\Container::setInstance($container);
    Illuminate\Support\Facades\Facade::clearResolvedInstances();
    Illuminate\Support\Facades\Facade::setFacadeApplication($container);
    $database = new Illuminate\Database\Capsule\Manager($container);
    $database->addConnection(['driver' => 'sqlite', 'database' => ':memory:', 'prefix' => '', 'foreign_key_constraints' => true]);
    $database->setAsGlobal();
    $database->bootEloquent();
    $connection = $database->getConnection();
    if ($connection->getConfig('database') !== ':memory:' || $connection->getPdo()->getAttribute(PDO::ATTR_DRIVER_NAME) !== 'sqlite') {
        throw new RuntimeException('Oracle requires fresh SQLite :memory: only.');
    }
    foreach ($connection->select('PRAGMA database_list') as $entry) {
        if ($entry->file !== '') {
            throw new RuntimeException('Filesystem-backed database forbidden.');
        }
    }
    $container->instance('db', $database->getDatabaseManager());
    $schema = $connection->getSchemaBuilder();
    $schema->create('careers', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->id();
        $table->unsignedBigInteger('user_id'); // Synthetic control identifier; no account exists.
        $table->string('name');
        $table->string('club_name');
        $table->integer('season')->default(1);
        $table->integer('game_week')->default(1);
        $table->bigInteger('balance_minor')->default(0);
        $table->integer('save_schema_version')->default(1);
        $table->unsignedBigInteger('optimistic_version')->default(0);
        $table->string('game_data_version');
        $table->bigInteger('base_seed');
        $table->timestamp('last_played_at')->nullable();
        $table->timestamps();
    });
    $schema->create('career_snapshots', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->id();
        $table->unsignedBigInteger('career_id');
        $table->string('kind');
        $table->unsignedBigInteger('generation');
        $table->integer('schema_version');
        $table->string('compression');
        $table->unsignedBigInteger('uncompressed_length');
        $table->string('checksum');
        $table->binary('payload');
        $table->string('idempotency_key')->nullable();
        $table->timestamp('created_at')->nullable();
        $table->unique(['career_id', 'generation']);
        $table->unique(['career_id', 'idempotency_key']);
    });
    $schema->create('career_heads', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->unsignedBigInteger('career_id')->primary();
        $table->unsignedBigInteger('current_snapshot_id')->nullable();
        $table->unsignedBigInteger('previous_snapshot_id')->nullable();
        $table->unsignedBigInteger('optimistic_version')->default(0);
        $table->string('recovery_status')->default('healthy');
        $table->timestamps();
    });
    $names = array_values(array_filter(array_map(fn ($entry): string => $entry->name, $connection->select("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name")), fn (string $name): bool => ! str_starts_with($name, 'sqlite_')));
    if ($names !== ['career_heads', 'career_snapshots', 'careers']) {
        throw new RuntimeException('Unexpected oracle database table.');
    }

    return [$container, $database];
}

/** @return App\Application\Careers\PlayMatchService Actual unkeyed method, no business replacement. */
function aftermathService(Illuminate\Container\Container $container, App\Application\Careers\SnapshotService $snapshots): App\Application\Careers\PlayMatchService
{
    $container->instance(App\Application\Careers\SnapshotService::class, $snapshots);
    $reflection = new ReflectionClass(App\Application\Careers\PlayMatchService::class);
    $service = $reflection->newInstanceWithoutConstructor();
    foreach ([
        'snapshots' => $snapshots,
        'matches' => $container->make(App\Domain\Football\Match\SpatialMatchEngine::class),
        'seasons' => $container->make(App\Domain\Football\SeasonEngine::class),
        'projector' => new App\Domain\Football\TimelineProjector,
        'living' => $container->make(App\Domain\Football\LivingCareerEngine::class),
        'cups' => $container->make(App\Domain\Football\CupScheduler::class),
        'europe' => new App\Domain\Football\EuropeanCompetitionScheduler,
        'confidence' => new App\Domain\Football\SquadConfidence,
        'economy' => $container->make(App\Application\Careers\EconomyService::class),
        'development' => new App\Domain\Football\Match\PostMatchDevelopment,
        'stadiums' => new App\Domain\Football\Match\StadiumPresentation,
    ] as $property => $dependency) {
        $reflection->getProperty($property)->setValue($service, $dependency);
    }
    // The unkeyed branch must never touch the deliberately uninitialized protocol dependencies.
    return $service;
}

function aftermathSectionHashes(array $world, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $hashes = [];
    foreach ($world as $key => $value) {
        $hashes[$key] = aftermathHash(['value' => $value], $codec);
    }

    return $hashes;
}

/** Actual component calls on declared pre-service inputs; full closure states remain normative. */
function aftermathHelpers(array $world, array $selection, array $stored, string $caseId, App\Domain\Football\SeasonEngine $season, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $result = [
        'ratings' => $stored['ratings'],
        'injuries' => array_values(array_filter($stored['timeline'], fn (array $action): bool => $action['outcome'] === 'injury')),
        'substitutions' => array_values(array_filter($stored['timeline'], fn (array $action): bool => $action['outcome'] === 'substitution')),
    ];
    $rows = [];
    foreach (['contract_clock', 'u18_development', 'fitness'] as $kind) {
        $probe = $world;
        $returned = null;
        if ($kind === 'contract_clock') {
            $returned = App\Domain\Football\ContractClock::advance($probe);
        } elseif ($kind === 'u18_development') {
            (new App\Domain\Football\Match\PostMatchDevelopment)->apply($probe, $result, true);
        } else {
            $season->settleFitness($probe, $world['human_club_key'], $selection['starting'], $result, 'home');
        }
        $before = array_column($world['players'], null, 'player_key');
        $changed = array_values(array_filter($probe['players'], fn (array $player): bool => $before[$player['player_key']] !== $player));
        $rows[] = ['kind' => $kind, 'id' => $caseId.'-'.$kind, 'input' => ['case_id' => $caseId, 'world_boundary' => 'declared pre-service football world', 'selection' => $selection, 'result_projection' => $result, 'club_key' => $world['human_club_key'], 'side' => 'home', 'friendly' => true], 'expected' => ['return_value' => $returned, 'calendar' => $probe['calendar'], 'players_sha256' => aftermathHash(['players' => $probe['players']], $codec), 'changed_players' => $changed]];
    }

    return $rows;
}

/** Preserve integral PHP floats without normalizing expected outputs. */
function aftermathFloats(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec, array $path = []): array
{
    if (is_float($value)) {
        return [['path' => $path, 'php_type' => 'float', 'ieee754_be_hex' => bin2hex(pack('E', $value)), 'canonical' => $codec->canonicalBytes(['value' => $value])]];
    }
    $rows = [];
    if (is_array($value)) {
        foreach ($value as $key => $child) {
            $rows = [...$rows, ...aftermathFloats($child, $codec, [...$path, $key])];
        }
    }
    return $rows;
}

/** Labelled derived component inputs; actual complete career transitions stay unchanged. */
function aftermathDerivedHelpers(array $source, App\Infrastructure\Persistence\SnapshotCodec $codec, App\Domain\Football\SeasonEngine $season): array
{
    $rows = [];
    foreach ([
        ['id' => 'derived-u18-friendly-refresh', 'friendly' => true, 'ages' => [17, 17, 18], 'maximums' => [140, 150, 145], 'potentials' => [255, 153, 255]],
        ['id' => 'derived-gk19-adult-age-curve', 'friendly' => false, 'ages' => [19, 22, 35], 'maximums' => [180, 160, 170], 'potentials' => [190, 255, 255]],
    ] as $plan) {
        $players = array_slice($source['players'], 0, 3);
        foreach ($players as $index => &$player) {
            $player['age'] = $plan['ages'][$index];
            $player['maximum_ability'] = $plan['maximums'][$index];
            $player['ability'] = 100;
            $player['potential'] = $plan['potentials'][$index];
            $player['peak_age'] = $index === 0 ? 28 : 26;
            $player['position'] = $index === 0 ? 'Goalkeeper' : 'Centre midfield';
        }
        unset($player);
        $world = ['players' => $players];
        $result = ['ratings' => array_map(fn (array $player): array => ['player_key' => $player['player_key']], $players)];
        $expected = $world;
        (new App\Domain\Football\Match\PostMatchDevelopment)->apply($expected, $result, $plan['friendly']);
        $before = array_column($players, null, 'player_key');
        $rows[] = ['kind' => 'u18_development', 'id' => $plan['id'], 'input' => ['derived' => true, 'world' => $world, 'result_projection' => $result, 'friendly' => $plan['friendly']], 'expected' => ['return_value' => null, 'world' => $expected, 'players_sha256' => aftermathHash(['players' => $expected['players']], $codec), 'changed_players' => array_values(array_filter($expected['players'], fn (array $player): bool => $before[$player['player_key']] !== $player))]];
    }
    $world = ['calendar' => ['season' => 3, 'week' => 7], 'players' => [
        ['player_key' => 5, 'contract' => ['expires_season' => 4]],
        ['player_key' => 7],
        ['player_key' => 8, 'contract' => ['expires_tick' => 99, 'expires_season' => 8]],
    ]];
    $expected = $world;
    App\Domain\Football\ContractClock::ensure($expected);
    $rows[] = ['kind' => 'contract_ensure', 'id' => 'derived-legacy-clock-ensure', 'input' => ['derived' => true, 'world' => $world], 'expected' => ['return_value' => null, 'world' => $expected, 'calendar' => $expected['calendar'], 'players_sha256' => aftermathHash(['players' => $expected['players']], $codec), 'changed_players' => $expected['players']]];
    $players = array_slice($source['players'], 0, 6);
    foreach ($players as $index => &$player) {
        $player['fitness'] = [30, 90, 25, 250, 100, 80][$index];
        $player['injury_matches'] = $index === 1 ? 2 : 0;
    }
    unset($player);
    $world = ['players' => $players];
    $result = ['injuries' => [['side' => 'away', 'player_key' => $players[0]['player_key']]], 'substitutions' => [['side' => 'away', 'player_key' => $players[2]['player_key']], ['side' => 'home', 'player_key' => $players[4]['player_key']]]];
    $starting = [$players[0]['player_key'], $players[5]['player_key']];
    $expected = $world;
    $season->settleFitness($expected, $players[0]['club_key'], $starting, $result, 'away');
    $rows[] = ['kind' => 'fitness', 'id' => 'derived-fitness-injury-substitute-recovery', 'input' => ['derived' => true, 'world' => $world, 'club_key' => $players[0]['club_key'], 'starting' => $starting, 'result_projection' => $result, 'side' => 'away'], 'expected' => ['return_value' => null, 'world' => $expected, 'players_sha256' => aftermathHash(['players' => $expected['players']], $codec), 'changed_players' => $expected['players']]];
    return $rows;
}

function captureAftermath(string $root): array
{
    if (PHP_INT_SIZE !== 8 || ini_get('memory_limit') !== '512M') {
        throw new RuntimeException('Requires64-bit PHP with memory_limit=512M.');
    }
    $worldTool = __DIR__.'/capture_local_world_oracles.php';
    if (! hash_equals(AFTERMATH_WORLD_TOOL_SHA, hash_file('sha256', $worldTool))) {
        throw new RuntimeException('Reviewed B world capture source changed.');
    }
    $temporary = tempnam(sys_get_temp_dir(), 'gaffer-aftermath-world-');
    if ($temporary === false) {
        throw new RuntimeException('Cannot allocate controlled world scratch.');
    }
    try {
        aftermathProcess([PHP_BINARY, '-d', 'memory_limit=512M', $worldTool, '--oracle-root='.$root, '--output='.$temporary]);
        $generated = json_decode(file_get_contents($temporary), true, flags: JSON_THROW_ON_ERROR);
    } finally {
        unlink($temporary);
    }
    if ($generated['oracle']['commit'] !== AFTERMATH_ORACLE_COMMIT) {
        throw new RuntimeException('Unexpected world source revision.');
    }
    $worldCases = array_slice($generated['cases'], 0, 2);
    $oracle = $generated['oracle'];
    unset($generated);
    require $root.'/web/backend/vendor/autoload.php';
    date_default_timezone_set('UTC');
    ini_set('serialize_precision', '-1');
    if (! extension_loaded('intl')) {
        throw new RuntimeException('Actual source CountryCatalog requires intl.');
    }
    $codec = new App\Infrastructure\Persistence\SnapshotCodec;
    $countries = (new App\Domain\Football\CountryCatalog)->all();
    $catalogue = ['ordered_countries' => $countries, 'canonical_sha256' => aftermathHash($countries, $codec), 'icu_version' => INTL_ICU_VERSION, 'icu_data_version' => defined('INTL_ICU_DATA_VERSION') ? INTL_ICU_DATA_VERSION : null];
    $plans = [
        ['id' => 'custom-seed0-first-friendly-and-weekly', 'world_case' => 0, 'derived' => false],
        ['id' => 'existing-nonzero-premier-first-friendly-and-weekly', 'world_case' => 1, 'derived' => false],
        ['id' => 'derived-owned-and-ai-expiry-tick1', 'world_case' => 0, 'derived' => true],
    ];
    $cases = [];
    $helperCases = [];
    foreach ($plans as $plan) {
        $source = $worldCases[$plan['world_case']];
        $world = $source['expected_world'];
        $mutations = [];
        if ($plan['derived']) {
            $human = $world['human_club_key'];
            $owned = array_find_key($world['players'], fn (array $player): bool => $player['club_key'] === $human && $player['age'] >= 18);
            $ai = array_find_key($world['players'], fn (array $player): bool => $player['club_key'] !== $human && $player['age'] >= 18 && $player['age'] < 30 && ($player['seeded_ai_contract_departure'] ?? false) === true);
            if (! is_int($owned) || ! is_int($ai)) {
                throw new RuntimeException('No actual eligible expiry probe players.');
            }
            foreach ([$owned, $ai] as $index) {
                $mutations[] = ['player_key' => $world['players'][$index]['player_key'], 'contract_expires_tick' => 1];
                $world['players'][$index]['contract']['expires_tick'] = 1;
            }
        }
        [$container, $database] = aftermathDatabase();
        try {
            $snapshots = new App\Application\Careers\SnapshotService($codec, new App\Infrastructure\Persistence\SaveMigratorRegistry);
            $career = new App\Models\Career;
            $career->forceFill(['user_id' => 1, 'name' => 'Controlled local oracle', 'club_name' => $world['clubs'][$world['human_club_key']]['name'], 'game_data_version' => $world['game_data_version'], 'base_seed' => $world['base_seed']])->save();
            $head = new App\Models\CareerHead;
            $head->forceFill(['career_id' => $career->getKey()])->save();
            $snapshots->commit($career, ['football' => $world], 'autosave', 0, 'controlled-oracle-initial');
            $beforeHash = aftermathHash($world, $codec);
            $tablesBefore = aftermathHash(['value' => $world['tables']], $codec);
            $fixturesBefore = aftermathHash(['value' => $world['fixtures']], $codec);
            $selector = $container->make(App\Domain\Football\SeasonEngine::class);
            $selection = $selector->selection($world, $world['human_club_key']);
            $service = aftermathService($container, $snapshots);
            $reflection = new ReflectionClass($service);
            $fixture = $reflection->getMethod('friendlyFixture')->invoke($service, $world, -4);
            $report = $service->play($career, -4, $selection, 'full', 1);
            $post = $snapshots->load($career)['football'];
            $helperCases = [...$helperCases, ...aftermathHelpers($world, $selection, $post['calendar']['friendly_match_reports'][0], $plan['id'], $selector, $codec)];
            $weeklyWorld = $post;
            $finance = $container->make(App\Application\Careers\EconomyService::class)->processWeeklyTick($weeklyWorld);
            $sourceVersions = ['match_tick' => $post['calendar']['tick'], 'contract_tick' => $post['calendar']['contract_tick'], 'week' => $post['calendar']['week'], 'market_tick_after_match' => $post['economy']['market_tick'], 'market_tick_after_weekly' => $weeklyWorld['economy']['market_tick']];
            $cases[] = [
                'id' => $plan['id'], 'input' => $source['input'], 'declared_mutations' => $mutations, 'base_world_sha256' => $source['canonical_sha256'], 'pre_world_sha256' => $beforeHash,
                'actual_selection' => $selection, 'fixture' => $fixture, 'match_seed' => App\Application\Careers\SeededMatchKey::forFriendly($world['base_seed'], 0),
                'expected_report' => $report, 'report_sha256' => aftermathHash($report, $codec), 'expected_post_match_world' => $post, 'post_match_sha256' => aftermathHash($post, $codec),
                'expected_weekly_return' => $finance, 'expected_post_weekly_world' => $weeklyWorld, 'post_weekly_sha256' => aftermathHash($weeklyWorld, $codec),
                'section_hashes' => ['post_match' => aftermathSectionHashes($post, $codec), 'post_weekly' => aftermathSectionHashes($weeklyWorld, $codec)],
                'observed_effects' => ['clocks' => $sourceVersions, 'friendly_table_hash_unchanged' => $tablesBefore === aftermathHash(['value' => $post['tables']], $codec), 'friendly_competitive_fixture_hash_unchanged' => $fixturesBefore === aftermathHash(['value' => $post['fixtures']], $codec), 'pending_trialists' => count(array_filter($post['living']['youth']['trialists'], fn (array $trialist): bool => $trialist['review_pending'])), 'expired_contract_names' => $post['calendar']['expired_contracts'], 'ai_contracts_renewed' => $post['calendar']['ai_contracts_renewed'], 'ai_contracts_released' => $post['calendar']['ai_contracts_released'], 'computer_transfer_count' => count($finance['computer_transfers']), 'source_career_game_week' => (int) $career->refresh()->game_week, 'source_snapshot_count' => $database->getConnection()->table('career_snapshots')->count()],
            ];
            unset($post, $weeklyWorld, $report, $world, $service, $selector, $snapshots, $career, $head);
        } finally {
            $database->getDatabaseManager()->disconnect();
        }
    }
    $helperCases = [...$helperCases, ...aftermathDerivedHelpers($worldCases[0]['expected_world'], $codec, $container->make(App\Domain\Football\SeasonEngine::class))];
    foreach ($cases as &$case) {
        $case['float_paths'] = [];
        foreach (['expected_report', 'expected_post_match_world', 'expected_weekly_return', 'expected_post_weekly_world'] as $field) {
            $case['float_paths'][$field] = aftermathFloats($case[$field], $codec);
        }
        $case['float_count'] = array_sum(array_map('count', $case['float_paths']));
    }
    unset($case);
    foreach ($helperCases as &$helper) {
        $helper['float_paths'] = aftermathFloats($helper['expected'], $codec);
        $helper['float_count'] = count($helper['float_paths']);
    }
    unset($helper);
    unset($worldCases);
    foreach (get_declared_classes() as $class) {
        if (! str_starts_with($class, 'App\\')) {
            continue;
        }
        $file = realpath((new ReflectionClass($class))->getFileName());
        if (! is_string($file) || ! str_starts_with($file, $root.'/web/backend/app/')) {
            throw new RuntimeException('App class resolved outside pinned oracle.');
        }
        $oracle['source_pins'][substr($file, strlen($root) + 1)] = hash_file('sha256', $file);
    }
    ksort($oracle['source_pins'], SORT_STRING);
    $oracle['capture_boundary'] = 'Actual unkeyed PlayMatchService in fresh SQLite :memory: career/head/snapshot scaffolding only; then one actual EconomyService.processWeeklyTick; no accounts/wallet/receipt/admission/API';
    $oracle['world_capture_source_sha256'] = AFTERMATH_WORLD_TOOL_SHA;
    $oracle['icu_version'] = $catalogue['icu_version'];
    $oracle['icu_data_version'] = $catalogue['icu_data_version'];
    $oracle['country_catalogue_sha256'] = $catalogue['canonical_sha256'];
    $oracle['context_tables'] = ['career_heads', 'career_snapshots', 'careers'];
    $oracle['excluded_from_expected_domain'] = 'Only outer DB row IDs/timestamps/envelope bookkeeping; complete football states retained without nested field exclusions';
    if (aftermathProcess(['git', '--no-optional-locks', '-C', $root, 'rev-parse', 'HEAD']) !== AFTERMATH_ORACLE_COMMIT || aftermathProcess(['git', '--no-optional-locks', '-C', $root, 'status', '--porcelain', '--untracked-files=no']) !== '') {
        throw new RuntimeException('Oracle revision/clean fence changed.');
    }

    return ['schema_version' => 1, 'oracle' => $oracle, 'country_catalogue' => $catalogue, 'helper_cases' => $helperCases, 'interest_cases' => array_map(fn (int $cash): array => ['cash_minor_units' => $cash, 'expected_interest_minor_units' => App\Domain\Football\ClubOverdraft::interestCharge($cash)], [-1, -1000, -123456789, 0, 1000]), 'cases' => $cases];
}

try {
    $options = getopt('', ['oracle-root:', 'output:', 'verify']);
    $root = isset($options['oracle-root']) ? realpath($options['oracle-root']) : false;
    if ($root === false || ! is_dir($root)) {
        throw new InvalidArgumentException('Usage: php -d memory_limit=512M capture_local_aftermath_oracles.php --oracle-root=/path/to/pinned/thegafferweb [--output=/path/to/fixture.json] [--verify]');
    }
    $output = $options['output'] ?? dirname(__DIR__, 2).'/fixtures/local-aftermath004/aftermath-weekly-v1.json';
    $fixture = captureAftermath($root);
    $bytes = json_encode($fixture, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR)."\n";
    if (array_key_exists('verify', $options)) {
        if (! is_file($output) || ! hash_equals(hash('sha256', $bytes), hash_file('sha256', $output))) {
            throw new RuntimeException('Aftermath fixture differs from actual PHP capture.');
        }
    } elseif (! is_dir(dirname($output)) || file_put_contents($output, $bytes) !== strlen($bytes)) {
        throw new RuntimeException('Cannot write requested aftermath fixture.');
    }
    echo json_encode(['result' => array_key_exists('verify', $options) ? 'verified' : 'captured', 'fixture_sha256' => hash('sha256', $bytes), 'bytes' => strlen($bytes), 'cases' => count($fixture['cases']), 'countries' => count($fixture['country_catalogue']['ordered_countries']), 'source_pins' => count($fixture['oracle']['source_pins']), 'peak_memory_bytes' => memory_get_peak_usage(true)], JSON_THROW_ON_ERROR)."\n";
} catch (Throwable $exception) {
    // Only synthetic controls are used. Never emit a stack, database body or environment values.
    fwrite(STDERR, $exception::class.': '.$exception->getMessage()."\n");
    exit(1);
}
