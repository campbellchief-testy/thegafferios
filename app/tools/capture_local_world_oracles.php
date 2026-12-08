<?php

declare(strict_types=1);

/** Development oracle only; never a game-runtime dependency. */
const WORLD_ORACLE_COMMIT = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const WORLD_SOURCE_PINS = [
    'web/backend/app/Domain/Football/WorldFactory.php' => 'b474f87023d7a14995d13d18eb153b2f12222349d68d7aaa2e960bbc110f80d6',
    'web/backend/app/Domain/Football/SeededRandom.php' => '077744ccf94c7574e382305506dde2de770b3e01eb5cb3c72c591d59302cb6b8',
    'web/backend/app/Infrastructure/Persistence/SnapshotCodec.php' => '7a2caa705e848f9a62ea4e74d66dd456af69d81dff34660d64ca89ae25d53d99',
    'web/backend/resources/game-data/next-world-v1.json' => '81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d',
];

function worldGit(string $root, array $arguments): string
{
    $process = proc_open(['git', '--no-optional-locks', '-C', $root, ...$arguments], [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
    if (! is_resource($process)) {
        throw new RuntimeException('Cannot inspect oracle revision.');
    }
    fclose($pipes[0]);
    $stdout = stream_get_contents($pipes[1]);
    stream_get_contents($pipes[2]);
    fclose($pipes[1]);
    fclose($pipes[2]);
    if (proc_close($process) !== 0 || ! is_string($stdout)) {
        throw new RuntimeException('Cannot inspect oracle revision.');
    }

    return trim($stdout);
}

/** Real isolated Schema/Eloquent context; no Application, kernel, .env, accounts or server. */
function worldDatabase(string $resources): Illuminate\Database\Capsule\Manager
{
    $container = new class extends Illuminate\Container\Container
    {
        public string $oracleResources;

        public function resourcePath(string $path = ''): string
        {
            return $this->oracleResources.($path === '' ? '' : '/'.$path);
        }
    };
    $container->oracleResources = $resources;
    $container->instance('config', new Illuminate\Config\Repository(['database' => ['connections' => []]]));
    Illuminate\Container\Container::setInstance($container);
    Illuminate\Support\Facades\Facade::clearResolvedInstances();
    Illuminate\Support\Facades\Facade::setFacadeApplication($container);
    $capsule = new Illuminate\Database\Capsule\Manager($container);
    $capsule->addConnection(['driver' => 'sqlite', 'database' => ':memory:', 'prefix' => '', 'foreign_key_constraints' => true]);
    $capsule->setAsGlobal();
    $capsule->bootEloquent();
    $connection = $capsule->getConnection();
    if ($connection->getConfig('database') !== ':memory:') {
        throw new RuntimeException('Oracle requires a fresh in-memory database.');
    }
    $schema = $connection->getSchemaBuilder();
    $container->instance('db.schema', $schema);
    $schema->create('game_data_overrides', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->id();
        $table->string('entity_type');
        $table->string('target_id');
        $table->text('payload');
        $table->unsignedBigInteger('updated_by')->nullable();
        $table->timestamps();
    });

    return $capsule;
}

/** @return array<string, mixed> */
function worldDiagnostics(array $world, array $bundle, App\Domain\Football\WorldFactory $factory, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $hashes = [];
    foreach ($world as $key => $value) {
        $hashes[$key] = hash('sha256', $codec->canonicalBytes(['value' => $value]));
    }
    $clubNames = array_map(fn (array $club): array => [$club['source_name'], $club['name'], $club['division']], $world['clubs']);
    // Invoke the actual private algorithm a second time for diagnostic output only.
    $plan = (new ReflectionMethod($factory, 'seasonOneExpiryPlan'))->invoke($factory, $world['base_seed'], $clubNames, $bundle['squads']);
    $planRows = [];
    foreach ($plan as $club => $row) {
        $planRows[] = ['club_key' => $club, ...$row, 'player_key' => $club * 20 + $row['slot']];
    }
    $ties = [];
    foreach ($planRows as $row) {
        $source = $world['clubs'][$row['club_key']]['source_name'];
        $byAbility = [];
        foreach ($bundle['squads'][$source] as $player) {
            if ($player['age'] >= 18) {
                $byAbility[$player['maximum_ability']][] = $player['source_player_id'];
            }
        }
        foreach ($byAbility as $ability => $players) {
            if (count($players) > 1) {
                $ties[] = ['club_key' => $row['club_key'], 'maximum_ability' => $ability, 'ordered_source_player_ids' => $players];
                break;
            }
        }
        if (count($ties) === 3) {
            break;
        }
    }
    $human = $world['human_club_key'];
    $firstManaged = [];
    foreach ($world['fixtures'] as $index => $fixture) {
        if (in_array($human, [$fixture['home_club_key'], $fixture['away_club_key']], true)) {
            $firstManaged[] = ['fixture_index' => $index, ...$fixture];
            if (count($firstManaged) === 4) {
                break;
            }
        }
    }

    return ['human_club_key' => $human, 'human_club' => $world['clubs'][$human], 'section_hashes' => $hashes, 'section_hash_format' => 'SnapshotCodec.canonicalBytes({value:section})', 'club_count' => count($world['clubs']), 'player_count' => count($world['players']), 'fixture_count' => count($world['fixtures']), 'season_one_expiry_plan' => $planRows, 'ability_tie_samples' => $ties, 'first_managed_original_order' => $firstManaged, 'first_six_original_fixtures' => array_slice($world['fixtures'], 0, 6), 'rng_streams' => $world['rng_streams'], 'calendar' => $world['calendar'], 'opening_economy' => $world['economy'], 'cups' => $world['cups'], 'european_competitions' => $world['european_competitions']];
}

/** @return array<string, mixed> */
function captureWorlds(string $root): array
{
    if (PHP_INT_SIZE !== 8 || ini_get('memory_limit') !== '512M') {
        throw new RuntimeException('Requires 64-bit PHP with memory_limit=512M.');
    }
    if (worldGit($root, ['rev-parse', 'HEAD']) !== WORLD_ORACLE_COMMIT || worldGit($root, ['status', '--porcelain', '--untracked-files=no']) !== '') {
        throw new RuntimeException('Oracle must be clean at the pinned commit.');
    }
    foreach (WORLD_SOURCE_PINS as $path => $hash) {
        if (! is_file($root.'/'.$path) || ! hash_equals($hash, hash_file('sha256', $root.'/'.$path))) {
            throw new RuntimeException('Pinned source/data mismatch: '.$path);
        }
    }
    $backend = $root.'/web/backend';
    $lock = json_decode(file_get_contents($backend.'/composer.lock'), true, flags: JSON_THROW_ON_ERROR);
    $installed = json_decode(file_get_contents($backend.'/vendor/composer/installed.json'), true, flags: JSON_THROW_ON_ERROR)['packages'];
    $locked = array_column([...$lock['packages'], ...$lock['packages-dev']], null, 'name');
    $packages = [];
    foreach ($installed as $package) {
        $expected = $locked[$package['name']] ?? null;
        if (! is_array($expected) || $package['version'] !== $expected['version'] || ($package['source']['reference'] ?? null) !== ($expected['source']['reference'] ?? null) || ($package['dist']['reference'] ?? null) !== ($expected['dist']['reference'] ?? null)) {
            throw new RuntimeException('Installed dependency does not match oracle lock.');
        }
        $packages[] = ['name' => $package['name'], 'version' => $package['version'], 'source_reference' => $package['source']['reference'] ?? null, 'dist_reference' => $package['dist']['reference'] ?? null];
    }
    if (count($installed) !== 120 || count($installed) !== count($locked)) {
        throw new RuntimeException('Expected exactly120 locked oracle dependencies.');
    }
    require $backend.'/vendor/autoload.php';
    date_default_timezone_set('UTC');
    $codec = new App\Infrastructure\Persistence\SnapshotCodec;
    $sourceBundle = json_decode(file_get_contents($backend.'/resources/game-data/next-world-v1.json'), true, flags: JSON_THROW_ON_ERROR);
    $divisions = (new ReflectionClass(App\Domain\Football\WorldFactory::class))->getConstant('DIVISIONS');
    $inputs = [['id' => 'custom-seed0', 'base_seed' => 0, 'human_club_name' => 'Local Oracle FC', 'country' => 'England', 'metadata_overrides' => []]];
    foreach ($divisions as $index => $division) {
        $inputs[] = ['id' => 'existing-division-'.$index, 'base_seed' => [1, 65535, -1, 65536, 0x4741][$index], 'human_club_name' => $sourceBundle['clubs'][$division][1], 'country' => $division === 'Euro Super League' ? 'Europe' : 'England', 'metadata_overrides' => []];
    }
    $renamedSource = $sourceBundle['clubs'][$divisions[0]][1];
    $inputs[] = ['id' => 'admin-rename-budget-int64min', 'base_seed' => PHP_INT_MIN, 'human_club_name' => 'Local Oracle United', 'country' => 'England', 'metadata_overrides' => [['entity_type' => 'club', 'target_id' => $renamedSource, 'payload' => ['name' => 'Local Oracle United', 'default_formation' => $sourceBundle['club_metadata'][$renamedSource]['default_formation'], 'default_tactics' => $sourceBundle['club_metadata'][$renamedSource]['default_tactics'], 'opening_transfer_budget_minor_units' => 777000000]]]];
    $inputs[] = ['id' => 'nonplayable-existing-rejected', 'base_seed' => 1, 'human_club_name' => $sourceBundle['non_league']['England'][0], 'country' => 'England', 'metadata_overrides' => []];
    $cases = [];
    foreach ($inputs as $input) {
        $database = worldDatabase($backend.'/resources');
        try {
            foreach ($input['metadata_overrides'] as $override) {
                $database->getConnection()->table('game_data_overrides')->insert(['entity_type' => $override['entity_type'], 'target_id' => $override['target_id'], 'payload' => json_encode($override['payload'], JSON_THROW_ON_ERROR)]);
            }
            $repository = new App\Infrastructure\GameData\GameDataRepository($codec);
            $bundle = $repository->current();
            $factory = new App\Domain\Football\WorldFactory($repository, new App\Domain\Football\CupScheduler(new App\Domain\Football\ClubRecords), new App\Domain\Football\EuropeanCompetitionScheduler);
            $world = null;
            $error = null;
            $message = null;
            try {
                $world = $factory->create($input['base_seed'], $input['human_club_name'], $input['country']);
            } catch (UnexpectedValueException $exception) {
                if ($input['id'] !== 'nonplayable-existing-rejected') {
                    throw $exception;
                }
                $error = $exception::class;
                $message = $exception->getMessage();
            }
            if (($world === null) !== ($input['id'] === 'nonplayable-existing-rejected')) {
                throw new RuntimeException('World case success/rejection boundary changed.');
            }
            $cases[] = ['id' => $input['id'], 'input' => array_diff_key($input, ['id' => true]), 'expected_world' => $world, 'canonical_sha256' => $world === null ? null : hash('sha256', $codec->canonicalBytes($world)), 'expected_error' => $error, 'expected_error_message' => $message, 'diagnostics' => $world === null ? null : worldDiagnostics($world, $bundle, $factory, $codec)];
            unset($world, $bundle, $factory, $repository);
        } finally {
            $database->getDatabaseManager()->disconnect();
        }
    }
    $pins = WORLD_SOURCE_PINS;
    foreach (get_declared_classes() as $class) {
        if (! str_starts_with($class, 'App\\')) {
            continue;
        }
        $file = realpath((new ReflectionClass($class))->getFileName());
        if (! is_string($file) || ! str_starts_with($file, $backend.'/app/')) {
            throw new RuntimeException('App class resolved outside the pinned oracle.');
        }
        $pins[substr($file, strlen($root) + 1)] = hash_file('sha256', $file);
    }
    foreach (['composer.lock', 'vendor/composer/installed.json', 'vendor/composer/installed.php', 'vendor/autoload.php', 'vendor/composer/autoload_real.php', 'vendor/composer/autoload_static.php', 'vendor/composer/autoload_classmap.php', 'vendor/composer/autoload_psr4.php'] as $path) {
        $pins['web/backend/'.$path] = hash_file('sha256', $backend.'/'.$path);
    }
    ksort($pins, SORT_STRING);
    if (worldGit($root, ['status', '--porcelain', '--untracked-files=no']) !== '') {
        throw new RuntimeException('Capture changed the tracked oracle.');
    }

    return ['schema_version' => 1, 'oracle' => ['commit' => WORLD_ORACLE_COMMIT, 'source_pins' => $pins, 'installed_packages' => $packages, 'resource_sha256' => WORLD_SOURCE_PINS['web/backend/resources/game-data/next-world-v1.json'], 'bootstrap' => 'Plain Illuminate Container/Capsule; fresh SQLite :memory: per case; actual Schema/Eloquent override rows; resource_path only; no Application/kernel/.env/accounts/network', 'php_integer_bits' => PHP_INT_SIZE * 8, 'memory_limit' => ini_get('memory_limit'), 'timezone' => date_default_timezone_get(), 'world_schema' => 'actual WorldFactory.create output; no SnapshotService envelope', 'canonical_format' => 'actual SnapshotCodec.canonicalBytes, JSON flags and map/list rules unchanged'], 'numeric_examples' => array_map(fn (float $value): array => ['input' => $value, 'round_int' => (int) round($value)], [0.5, 1.5, 2.5, -0.5, -1.5, -2.5]), 'cases' => $cases];
}

try {
    $options = getopt('', ['oracle-root:', 'output:', 'verify']);
    $root = isset($options['oracle-root']) ? realpath($options['oracle-root']) : false;
    if ($root === false || ! is_dir($root)) {
        throw new InvalidArgumentException('Usage: php -d memory_limit=512M capture_local_world_oracles.php --oracle-root=/path/to/pinned/thegafferweb [--output=/path/to/fixture.json] [--verify]');
    }
    $output = $options['output'] ?? dirname(__DIR__, 2).'/fixtures/local-world002/worldfactory-v1.json';
    $captured = captureWorlds($root);
    $bytes = json_encode($captured, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR)."\n";
    if (array_key_exists('verify', $options)) {
        if (! is_file($output) || ! hash_equals(hash('sha256', $bytes), hash_file('sha256', $output))) {
            throw new RuntimeException('World fixture differs from actual PHP capture.');
        }
    } elseif (! is_dir(dirname($output)) || file_put_contents($output, $bytes) !== strlen($bytes)) {
        throw new RuntimeException('Could not write requested world fixture.');
    }
    echo json_encode(['result' => array_key_exists('verify', $options) ? 'verified' : 'captured', 'cases' => count($captured['cases']), 'generated_worlds' => count(array_filter($captured['cases'], fn (array $case): bool => $case['expected_world'] !== null)), 'fixture_sha256' => hash('sha256', $bytes), 'bytes' => strlen($bytes), 'peak_memory_bytes' => memory_get_peak_usage(true)], JSON_THROW_ON_ERROR)."\n";
} catch (Throwable $exception) {
    // Controlled synthetic data only; do not print framework traces or environment values.
    fwrite(STDERR, $exception::class.': '.$exception->getMessage()."\n");
    exit(1);
}
