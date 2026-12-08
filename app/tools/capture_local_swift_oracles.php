<?php

declare(strict_types=1);

/** Development capture only. Never ship or call PHP from the game runtime. */
const ORACLE_COMMIT = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const SOURCE_PINS = [
    'web/backend/app/Domain/Football/SeededRandom.php' => '077744ccf94c7574e382305506dde2de770b3e01eb5cb3c72c591d59302cb6b8',
    'web/backend/app/Domain/Football/Position.php' => '8d48907bd7c379c37fa915f37fece98855698b9382bf506dedeeec2073601444',
    'web/backend/app/Domain/Football/WorldFactory.php' => 'b474f87023d7a14995d13d18eb153b2f12222349d68d7aaa2e960bbc110f80d6',
    'web/backend/app/Infrastructure/Persistence/SnapshotCodec.php' => '7a2caa705e848f9a62ea4e74d66dd456af69d81dff34660d64ca89ae25d53d99',
    'web/backend/resources/game-data/next-world-v1.json' => '81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d',
];

function gitRead(string $root, array $arguments): string
{
    $process = proc_open(['git', '--no-optional-locks', '-C', $root, ...$arguments], [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
    if (! is_resource($process)) {
        throw new RuntimeException('Cannot inspect the pinned oracle revision.');
    }
    fclose($pipes[0]);
    $stdout = stream_get_contents($pipes[1]);
    stream_get_contents($pipes[2]);
    fclose($pipes[1]);
    fclose($pipes[2]);
    if (proc_close($process) !== 0 || ! is_string($stdout)) {
        throw new RuntimeException('Cannot inspect the pinned oracle revision.');
    }

    return trim($stdout);
}

/** @return list<array<string, mixed>> */
function captureOperations(App\Domain\Football\SeededRandom $random): array
{
    $operations = [['kind' => 'state']];
    for ($index = 0; $index < 8; $index++) {
        $operations[] = ['kind' => 'next'];
    }
    foreach ([[-12, 12], [9, 9], [1, 0], [-9, -9], [-65535, 65535], [PHP_INT_MIN, PHP_INT_MIN + 65535], [PHP_INT_MAX - 65535, PHP_INT_MAX], [0, PHP_INT_MAX - 1]] as [$minimum, $maximum]) {
        $operations[] = ['kind' => 'between', 'min' => $minimum, 'max' => $maximum];
        $operations[] = ['kind' => 'state'];
    }
    $operations[] = ['kind' => 'next'];
    $operations[] = ['kind' => 'state'];
    $captured = [];
    foreach ($operations as $operation) {
        $before = $random->state();
        $value = null;
        $error = null;
        try {
            $value = match ($operation['kind']) {
                'state' => $random->state(),
                'next' => $random->next(),
                'between' => $random->between($operation['min'], $operation['max']),
            };
        } catch (InvalidArgumentException $exception) {
            $error = $exception::class;
        }
        if ($operation['kind'] === 'between' && $operation['max'] < $operation['min'] && ($error !== 'InvalidArgumentException' || $random->state() !== $before)) {
            throw new RuntimeException('Invalid-range oracle behavior changed.');
        }
        if ($error === null && $operation['kind'] === 'between' && ($value < $operation['min'] || $value > $operation['max'])) {
            throw new RuntimeException('Oracle returned an out-of-range value.');
        }
        $captured[] = [...$operation, 'expected_value' => $value, 'expected_error' => $error, 'expected_state' => $random->state()];
    }

    return $captured;
}

/** @return array<string, mixed> */
function capture(string $root): array
{
    if (PHP_INT_SIZE !== 8 || ini_get('memory_limit') !== '512M') {
        throw new RuntimeException('Capture requires 64-bit PHP with explicit memory_limit=512M.');
    }
    if (gitRead($root, ['rev-parse', 'HEAD']) !== ORACLE_COMMIT || gitRead($root, ['status', '--porcelain', '--untracked-files=no']) !== '') {
        throw new RuntimeException('Oracle must be the clean pinned revision.');
    }
    foreach (SOURCE_PINS as $path => $hash) {
        if (! is_file($root.'/'.$path) || ! hash_equals($hash, hash_file('sha256', $root.'/'.$path))) {
            throw new RuntimeException('Oracle source/data hash mismatch: '.$path);
        }
    }
    // Load pure class declarations only: no Composer/Laravel bootstrap, database or account.
    require_once $root.'/web/backend/app/Domain/Football/SeededRandom.php';
    require_once $root.'/web/backend/app/Infrastructure/Persistence/SnapshotCodec.php';
    require_once $root.'/web/backend/app/Domain/Football/Position.php';
    require_once $root.'/web/backend/app/Domain/Football/WorldFactory.php';
    $bundle = json_decode(file_get_contents($root.'/web/backend/resources/game-data/next-world-v1.json'), true, flags: JSON_THROW_ON_ERROR);
    $checksum = $bundle['checksum'];
    $payload = $bundle;
    unset($payload['checksum']);
    $actualChecksum = hash('sha256', (new App\Infrastructure\Persistence\SnapshotCodec)->canonicalBytes($payload));
    if (! hash_equals($checksum, $actualChecksum)) {
        throw new RuntimeException('Compiled catalogue canonical checksum mismatch.');
    }
    $rngCases = [];
    foreach ([0, 1, 65535, 65536, -1, -65536, -65537, 305419896, 4294967296, -4294967297, PHP_INT_MIN, PHP_INT_MAX] as $seed) {
        $random = new App\Domain\Football\SeededRandom($seed);
        $rngCases[] = ['id' => 'constructor-'.count($rngCases), 'constructor_seed' => $seed, 'initial_state' => $random->state(), 'operations' => captureOperations($random)];
    }
    $namedCases = [];
    foreach ([[0, 'world'], [1, 'fixtures'], [65535, 'friendly:0'], [-1, 'world'], [65536, '世界:é'], [PHP_INT_MIN, 'colon:two:parts'], [PHP_INT_MAX, ''], [1, str_repeat('long-stream:', 32)], [1, "line\nbreak"], [1, "nul\0byte"]] as [$seed, $stream]) {
        $random = App\Domain\Football\SeededRandom::named($seed, $stream);
        $namedCases[] = ['id' => 'named-'.count($namedCases), 'base_seed' => $seed, 'stream' => $stream, 'initial_state' => $random->state(), 'operations' => captureOperations($random)];
    }
    $divisions = (new ReflectionClass(App\Domain\Football\WorldFactory::class))->getConstant('DIVISIONS');
    if (! is_array($divisions) || count($divisions) !== 5) {
        throw new RuntimeException('WorldFactory division declaration changed.');
    }
    $clubs = [];
    $orderedDivisions = [];
    $append = function (string $division, array $sourceNames) use (&$clubs, $bundle): array {
        $keys = [];
        foreach ($sourceNames as $sourceName) {
            $key = count($clubs);
            $squad = $bundle['squads'][$sourceName];
            $keys[] = $key;
            $clubs[] = ['club_key' => $key, 'source_name' => $sourceName, 'display_name' => $bundle['club_metadata'][$sourceName]['admin_name'] ?? $sourceName, 'division' => $division, 'squad_size' => count($squad), 'player_source_ids' => array_column($squad, 'source_player_id')];
        }

        return $keys;
    };
    foreach ($divisions as $division) {
        $names = $bundle['clubs'][$division];
        $orderedDivisions[] = ['name' => $division, 'club_keys' => $append($division, $names), 'source_names' => $names];
    }
    $append('English non-league', $bundle['non_league']['England']);
    $append('European non-league', $bundle['non_league']['Europe']);
    $playerCount = array_sum(array_column($clubs, 'squad_size'));
    if ($bundle['format_version'] !== 2 || $bundle['version'] !== 'next-world-v1' || count($clubs) !== 176 || $playerCount !== 3520 || array_any($orderedDivisions, fn (array $division): bool => count($division['club_keys']) !== 16)) {
        throw new RuntimeException('Captured catalogue shape changed.');
    }

    return [
        'schema_version' => 1,
        'oracle' => ['commit' => ORACLE_COMMIT, 'source_pins' => SOURCE_PINS, 'runtime' => '64-bit PHP; memory_limit=512M', 'capture' => 'Actual SeededRandom calls; WorldFactory declaration order and pure SnapshotCodec catalogue checksum. No WorldFactory generation, accounts or network.'],
        'rng_cases' => $rngCases,
        'named_cases' => $namedCases,
        'catalogue' => ['format_version' => $bundle['format_version'], 'version' => $bundle['version'], 'checksum' => $checksum, 'bundle_sha256' => SOURCE_PINS['web/backend/resources/game-data/next-world-v1.json'], 'bundle_bytes' => strlen(file_get_contents($root.'/web/backend/resources/game-data/next-world-v1.json')), 'ordered_divisions' => $orderedDivisions, 'ordered_clubs' => $clubs, 'club_count' => count($clubs), 'player_count' => $playerCount, 'squad_sizes' => array_column($clubs, 'squad_size'), 'nonleague_counts' => array_map('count', $bundle['non_league'])],
    ];
}

try {
    $options = getopt('', ['oracle-root:', 'output:', 'verify']);
    $root = isset($options['oracle-root']) ? realpath($options['oracle-root']) : false;
    if ($root === false || ! is_dir($root)) {
        throw new InvalidArgumentException('Usage: php -d memory_limit=512M capture_local_swift_oracles.php --oracle-root=/path/to/pinned/thegafferweb [--output=/path/to/fixture.json] [--verify]');
    }
    $output = $options['output'] ?? dirname(__DIR__, 2).'/fixtures/local-swift001/rng-and-world-v1.json';
    $captured = capture($root);
    $bytes = json_encode($captured, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR)."\n";
    if (array_key_exists('verify', $options)) {
        if (! is_file($output) || ! hash_equals(hash('sha256', $bytes), hash_file('sha256', $output))) {
            throw new RuntimeException('Fixture differs from actual PHP capture.');
        }
    } else {
        if (! is_dir(dirname($output)) || file_put_contents($output, $bytes) !== strlen($bytes)) {
            throw new RuntimeException('Could not write the requested fixture.');
        }
    }
    echo json_encode(['result' => array_key_exists('verify', $options) ? 'verified' : 'captured', 'fixture_sha256' => hash('sha256', $bytes), 'constructor_cases' => count($captured['rng_cases']), 'named_cases' => count($captured['named_cases']), 'clubs' => $captured['catalogue']['club_count'], 'players' => $captured['catalogue']['player_count']], JSON_THROW_ON_ERROR)."\n";
} catch (Throwable $exception) {
    fwrite(STDERR, $exception::class.': '.$exception->getMessage()."\n");
    exit(1);
}
