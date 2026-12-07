<?php

declare(strict_types=1);

// QA source-policy check: pure in-memory world/movement, no HTTP/.env/account/database.
$backend = '/Users/lukecampbell/GitHub/thegafferweb/web/backend';
$reference = dirname(__DIR__, 2).'/reference/web-2026-12-07';
$files = ['WorldFactory.php', 'SeasonMovement.php', 'SeasonEngine.php'];
$hashes = [];
foreach ($files as $name) {
    $relative = 'web/backend/app/Domain/Football/'.$name;
    $expected = hash_file('sha256', $reference.'/'.$relative);
    if (hash_file('sha256', $backend.'/app/Domain/Football/'.$name) !== $expected) {
        throw new RuntimeException('Live source differs from captured baseline: '.$name);
    }
    $hashes[$relative] = $expected;
}
require $backend.'/vendor/autoload.php';
$app = new Illuminate\Foundation\Application($backend);
Illuminate\Support\Facades\Facade::setFacadeApplication($app);
Illuminate\Support\Facades\Schema::swap(new class {
    public function hasTable(string $name): bool { return false; }
});
$world = $app->make(App\Domain\Football\WorldFactory::class)->create(0x4741, 'QA Policy FC');
$before = [];
foreach ($world['divisions'] as $division) {
    $before[$division['name']] = $division['clubs'];
    if (count($division['clubs']) !== 16) throw new RuntimeException('Expected captured 16-club division.');
    foreach ($division['clubs'] as $rank => $key) {
        $world['tables'][$key]['points'] = (16 - $rank) * 3;
    }
}
foreach (['Championship', 'League One', 'League Two'] as $name) {
    $world['playoffs'][$name] = $before[$name][2];
}
$world['super_league_exchange'] = ['promoted' => [], 'relegated' => []];
(new App\Domain\Football\SeasonMovement)->apply($world);
$after = array_column($world['divisions'], 'clubs', 'name');
foreach ($after as $name => $keys) {
    if (count($keys) !== 16 || count(array_unique($keys)) !== 16) throw new RuntimeException('Division size/uniqueness changed: '.$name);
}
$english = ['Premier League', 'Championship', 'League One', 'League Two'];
for ($level = 0; $level < 3; $level++) {
    foreach (array_slice($before[$english[$level]], -3) as $key) {
        if (!in_array($key, $after[$english[$level + 1]], true)) throw new RuntimeException('Upper bottom-three not relegated.');
    }
    foreach (array_slice($before[$english[$level + 1]], 0, 3) as $key) {
        if (!in_array($key, $after[$english[$level]], true)) throw new RuntimeException('Lower top-two plus chosen third-place playoff winner not promoted.');
    }
}
if (count($world['national_exchange']['promoted_clubs']) !== 1 || count($world['national_exchange']['relegated_clubs']) !== 1) throw new RuntimeException('Expected one-for-one non-league exchange.');
$last = $before['League Two'][15];
if ($world['national_exchange']['relegated_clubs'][0] !== $last) throw new RuntimeException('League Two last club not relegated.');
$bundle = $backend.'/resources/game-data/next-world-v1.json';
echo json_encode(['check'=>'captured current world source-policy correction','source_head'=>'3b755533297da1ef0e521a8fcea5e05cf6e9a49c','bundle_sha256'=>hash_file('sha256',$bundle),'source_hashes'=>$hashes,'world_factory_division_counts'=>array_map('count',$before),'no_euro_exchange'=>['upper_relegation'=>'bottom three at each of three English boundaries','lower_promotion'=>'top two plus configured third-place playoff winner at each boundary','league_two_nonleague_exchange'=>[count($world['national_exchange']['promoted_clubs']),count($world['national_exchange']['relegated_clubs'])]],'post_movement_counts'=>array_map('count',$after),'status'=>'pass for pure in-memory baseline policy check; not whole-season/API/native acceptance'],JSON_PRETTY_PRINT|JSON_THROW_ON_ERROR).PHP_EOL;
