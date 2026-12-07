<?php
$reference = dirname(__DIR__, 2).'/reference/web-2026-12-07/web/backend';
foreach (['WorldFactory.php', 'SeasonMovement.php', 'SeasonEngine.php'] as $name) {
    if (hash_file('sha256', '/Users/lukecampbell/GitHub/thegafferweb/web/backend/app/Domain/Football/'.$name) !== hash_file('sha256', $reference.'/app/Domain/Football/'.$name)) {
        throw new RuntimeException('Probe requires exact captured source: '.$name);
    }
}
require '/Users/lukecampbell/GitHub/thegafferweb/web/backend/vendor/autoload.php';
$backend='/Users/lukecampbell/GitHub/thegafferweb/web/backend';
$app=new Illuminate\Foundation\Application($backend);
Illuminate\Support\Facades\Facade::setFacadeApplication($app);
Illuminate\Support\Facades\Schema::swap(new class { public function hasTable(string $name): bool { return false; } });
$out=[];
foreach(['Premier League','Championship','League One','League Two'] as $from) {
 $w=$app->make(App\Domain\Football\WorldFactory::class)->create(0x4741,'QA Euro FC');
 $before=array_column($w['divisions'],'clubs','name');
 foreach($before as $name=>$keys)foreach($keys as $rank=>$key)$w['tables'][$key]['points']=(16-$rank)*3;
 foreach(['Championship','League One','League Two'] as $name)$w['playoffs'][$name]=$before[$name][2];
 $promoted=$before[$from][0];$relegated=$before['Euro Super League'][15];
 $w['fixtures'][]=['is_final'=>true,'competition'=>App\Domain\Football\EuropeanCompetitionScheduler::EuropeanCup,'home_club_key'=>$promoted,'away_club_key'=>$before['Euro Super League'][0]];
 (new App\Domain\Football\SeasonMovement)->prepareSuperLeagueExchange($w);
 (new App\Domain\Football\SeasonMovement)->apply($w);
 $out[]=['from'=>$from,'english_promoted'=>$w['clubs'][$promoted]['country'],'relegated_country'=>$w['clubs'][$relegated]['country'],'sizes'=>array_map('count',array_column($w['divisions'],'clubs','name')),'national_promotions'=>count($w['national_exchange']['promoted_clubs']),'national_relegations'=>count($w['national_exchange']['relegated_clubs'])];
}
echo json_encode(['check'=>'captured Euro-exchange boundary probe','source_head'=>'3b755533297da1ef0e521a8fcea5e05cf6e9a49c','source'=>'SeasonMovement.php SHA2568278d0a78df98a0ea1faed4393ce676934c0ee4fe7e0756db194bcf728b5c7e9','setup'=>'Pure in-memory seeded world; known league ranks; one lower/upper English finalist against existing Euro club; prepareSuperLeagueExchange then apply; no HTTP/.env/account/database','expected'=>'Every division preserves its original16club size','cases'=>$out,'result'=>'Invariant fails for lower-division English finalists already in domestic promotion candidates; Premier-origin control passes; not full season/native/API acceptance'],JSON_PRETTY_PRINT|JSON_THROW_ON_ERROR).PHP_EOL;
