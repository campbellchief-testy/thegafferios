<?php

declare(strict_types=1);
/** Unselected development oracle: actual public recordMatch, never a gameplay path. */
const RECORD_COMMIT = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const RECORD_INPUT_SHA = 'a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1';
const RECORD_JSON = JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_PRESERVE_ZERO_FRACTION;

function recordProcess(array $arguments): string
{
    $process = proc_open($arguments, [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
    if (!is_resource($process)) { throw new RuntimeException('Cannot start source fence process.'); }
    fclose($pipes[0]); $out = stream_get_contents($pipes[1]); stream_get_contents($pipes[2]); fclose($pipes[1]); fclose($pipes[2]);
    if (proc_close($process) !== 0 || !is_string($out)) { throw new RuntimeException('Source fence process failed; output suppressed.'); }
    return trim($out);
}
function recordHash(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec): string
{
    return hash('sha256', $codec->canonicalBytes($value));
}
function recordFloats(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec, array $path = []): array
{
    if (is_float($value)) { return [['path'=>$path, 'php_type'=>'float', 'ieee754_be_hex'=>bin2hex(pack('E',$value)), 'canonical'=>$codec->canonicalBytes(['value'=>$value])]]; }
    $rows=[]; if (is_array($value)) { foreach ($value as $key=>$child) { $rows=[...$rows,...recordFloats($child,$codec,[...$path,$key])]; } } return $rows;
}
function recordClone(array $value): array { return unserialize(serialize($value), ['allowed_classes'=>false]); }
function recordProtected(string $repo): void
{
    foreach (RECORD_PROTECTED as $path=>$sha) { if (!is_file($repo.'/'.$path) || hash_file('sha256',$repo.'/'.$path)!==$sha) { throw new RuntimeException('Protected selected file changed: '.$path); } }
}
/** Extract only complete worlds from the pinned producer's known schema/order, not its expected views. */
function recordInputs(string $path, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    if (hash_file('sha256',$path)!==RECORD_INPUT_SHA) { throw new RuntimeException('Actual four-friendly input changed.'); }
    $bytes=file_get_contents($path);
    preg_match_all('/"choices":\{"before_world_sha256":"[a-f0-9]{64}","actions":/', $bytes, $matches, PREG_OFFSET_CAPTURE);
    if (count($matches[0])!==8) { throw new RuntimeException('Pinned input phase layout changed.'); }
    $inputs=[];
    foreach ([3,7] as $case=>$offset) {
        $start=strpos($bytes,'"expected_world":',$matches[0][$offset][1]);
        if ($start===false) { throw new RuntimeException('Complete actual phase world missing.'); }
        $start+=strlen('"expected_world":'); $depth=0; $quoted=false; $escaped=false; $end=null;
        for ($i=$start,$n=strlen($bytes);$i<$n;$i++) {
            $c=$bytes[$i];
            if ($quoted) { if ($escaped) { $escaped=false; } elseif ($c==='\\') { $escaped=true; } elseif ($c==='"') { $quoted=false; } continue; }
            if ($c==='"') { $quoted=true; } elseif ($c==='{'||$c==='[') { $depth++; } elseif ($c==='}'||$c===']') { $depth--; if ($depth===0) { $end=$i+1; break; } }
        }
        if ($end===null) { throw new RuntimeException('Incomplete input world.'); }
        $world=json_decode(substr($bytes,$start,$end-$start),true,flags:JSON_THROW_ON_ERROR);
        if (preg_match('/^,"world_sha256":"([a-f0-9]{64})"/',substr($bytes,$end,100),$sha)!==1 || recordHash($world,$codec)!==$sha[1]) { throw new RuntimeException('Actual input world hash mismatch.'); }
        if (count($world['calendar']['friendly_results'])!==4) { throw new RuntimeException('Input does not retain four source friendlies.'); }
        $inputs[]=['origin'=>$case===0?'actual012/custom/final-explicit-choices':'actual012/nonzero-euro/final-explicit-choices','world'=>$world,'sha256'=>$sha[1]];
    }
    unset($bytes); return $inputs;
}
function recordFixture(array $world, string $kind): int
{
    $human=$world['human_club_key']; $competitions=array_column($world['divisions'],'name');
    $keys=array_keys(array_filter($world['fixtures'],fn(array $f):bool=>$f['home_goals']===null && in_array($f['competition'],$competitions,true) && match($kind){'home'=>$f['home_club_key']===$human,'away'=>$f['away_club_key']===$human,'cpu'=>$f['home_club_key']!==$human && $f['away_club_key']!==$human,default=>false}));
    usort($keys,fn(int $a,int $b):int=>[$world['fixtures'][$a]['date'],$a]<=>[$world['fixtures'][$b]['date'],$b]);
    if ($keys===[]) { throw new RuntimeException('Actual requested source fixture unavailable.'); } return $keys[0];
}
function recordKernel(array $input, string $kind, Illuminate\Container\Container $container, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $world=recordClone($input['world']); $index=recordFixture($world,$kind); $fixture=$world['fixtures'][$index]; $home=$fixture['home_club_key'];$away=$fixture['away_club_key'];
    $world['active_fixture_index']=$index;
    $selector=$container->make(App\Domain\Football\SeasonEngine::class);
    $homeSelection=$selector->selection($world,$home); $awaySelection=$selector->selection($world,$away);
    $seed=$kind==='cpu'?App\Domain\Football\SeededRandom::named($world['base_seed'],'league-'.$index)->state():App\Application\Careers\SeededMatchKey::forFixture($world['base_seed'],$index);
    if ($kind!=='cpu') {
        $homeSelection['user_controlled']=$home===$world['human_club_key']; $awaySelection['user_controlled']=$away===$world['human_club_key'];
        $homeSelection['compact_frames']=true; $awaySelection['compact_frames']=true;
    }
    $engine=$container->make($kind==='cpu'?App\Domain\Football\MatchEngine::class:App\Domain\Football\Match\SpatialMatchEngine::class);
    $result=$engine->play($world,$home,$away,$homeSelection,$awaySelection,$seed,false);
    return ['id'=>'actual-'.$kind,'origin'=>$input['origin'].'; actual standalone '.($kind==='cpu'?'compatibility':'spatial').' kernel, not managed-service/matchday acceptance','input'=>['world'=>$world,'fixture_index'=>$index,'result'=>$result,'rank_tables'=>$kind!=='away'],'declared_mutations'=>[],'generator'=>['kind'=>$kind,'seed'=>$seed,'fixture'=>$fixture,'home_selection'=>$homeSelection,'away_selection'=>$awaySelection,'source_input_sha256'=>$input['sha256'],'selection_world_sha256'=>recordHash($world,$codec)]];
}
function recordDerived(array $base, string $kind): array
{
    $case=recordClone($base); $case['id']='derived-'.$kind; $case['origin']='Explicit helper-only derived input based on actual home kernel; NOT generated gameplay';
    unset($case['generator']); $w=&$case['input']['world'];$r=&$case['input']['result'];$fixture=$w['fixtures'][$case['input']['fixture_index']];$home=$fixture['home_club_key'];$away=$fixture['away_club_key'];
    $keys=array_column(array_filter($w['players'],fn(array$p):bool=>$p['club_key']===$home),'player_key');
    if (count($keys)<3) { throw new RuntimeException('Derived probe source roster too small.'); }
    $changes=[];
    if ($kind==='discipline') {
        $r['cards']=[['player_key'=>$keys[0],'outcome'=>'yellow-card'],['player_key'=>$keys[1],'outcome'=>'red-card','card_reason'=>'second-yellow'],['player_key'=>$keys[2],'outcome'=>'red-card','card_reason'=>'direct-red']];
        $w['season_statistics']['players'][$keys[0]]['yellow_cards']=4;
        foreach($w['players'] as&$p){if($p['club_key']===$home||$p['club_key']===$away){$p['suspension_matches']=2;}}unset($p);
        $changes=['cards replaced with explicit real-roster yellow/fifth, second-yellow red, direct red','first yellow count=4; all fixture-roster existing bans=2'];
    } elseif ($kind==='shock-reversal') {
        $r['home_goals']=3;$r['away_goals']=1;$r['shock_result']=true;$w['confidence_runs'][$home]=-3;$w['confidence_runs'][$away]=4;
        foreach($w['players'] as&$p){if($p['club_key']===$home||$p['club_key']===$away){$p['experience']=255;$p['confidence']=210;}}unset($p);
        $changes=['score3-1/shock true','home run-3 away run4; both roster experience255 confidence210'];
    } elseif ($kind==='draw-defaults-ties') {
        $r['home_goals']=0;$r['away_goals']=0;$r['shock_result']=false;unset($w['club_records']);$w['season_statistics']=['clubs'=>[],'players'=>[]];$w['confidence_runs'][$home]=4;$w['confidence_runs'][$away]=-2;
        foreach($w['tables'] as&$table){foreach(['played','won','drawn','lost','points','goals_for','goals_against']as$key){$table[$key]=0;}}unset($table);
        $changes=['score0-0 nonshock; all table counts zero for key tie-break','club_records absent/sparse stats; run reset controls'];
    } elseif ($kind==='long-run-statistics') {
        $r['home_goals']=2;$r['away_goals']=1;$r['shock_result']=false;$w['confidence_runs'][$home]=4;$w['confidence_runs'][$away]=3;
        $r['goals']=[['player_key'=>$keys[0]]];$r['assists']=[['player_key'=>$keys[1]]];$r['substitutions']=[['player_key'=>$keys[2]]];$r['injuries']=[['player_key'=>$keys[2]]];
        $rated=[];foreach($w['players']as$p){if(in_array($p['club_key'],[$home,$away],true)&&$p['position']==='Goalkeeper'){$rated[$p['player_key']]=['player_key'=>$p['player_key'],'rating_tenths'=>65];}}
        $rated[$keys[2]]=['player_key'=>$keys[2],'rating_tenths'=>72];$r['ratings']=array_values($rated);
        $changes=['score2-1 nonshock; home4/away3 runs','explicit goal/assist/sub/injury and actual both-club GK+human rating rows'];
    } else { throw new RuntimeException('Unknown derived case.'); }
    $case['declared_mutations']=$changes; return $case;
}
function recordCase(array $case, App\Domain\Football\SeasonEngine $source, App\Infrastructure\Persistence\SnapshotCodec $codec): array
{
    $before=$case['input']['world'];$result=$case['input']['result'];$hash=recordHash($before,$codec);$world=recordClone($before);
    $source->recordMatch($world,$case['input']['fixture_index'],$result,$case['input']['rank_tables']);
    if(recordHash($before,$codec)!==$hash){throw new RuntimeException('Caller input alias mutated.');}
    foreach(['fixtures','calendar','economy','living','managed_matches_played']as$field){if(($before[$field]??null)!==($world[$field]??null)){throw new RuntimeException('Record unit changed caller-owned field: '.$field);}}
    foreach($before['players']as$i=>$player){foreach(['fitness','injury_matches']as$field){if(($player[$field]??null)!==($world['players'][$i][$field]??null)){throw new RuntimeException('Record unit changed fitness/injury state.');}}}
    $case['pre_world_sha256']=$hash;$case['result_sha256']=recordHash($result,$codec);$case['expected_world']=$world;$case['world_sha256']=recordHash($world,$codec);$case['section_hashes']=[];
    foreach($world as$key=>$value){$case['section_hashes'][$key]=recordHash(['value'=>$value],$codec);}
    $case['float_paths']=['input'=>recordFloats($case['input'],$codec),'expected_world'=>recordFloats($world,$codec)];$case['float_count']=count($case['float_paths']['input'])+count($case['float_paths']['expected_world']);
    $twice=recordClone($world);$source->recordMatch($twice,$case['input']['fixture_index'],$result,$case['input']['rank_tables']);$case['observed']=['repeat_is_nonidempotent'=>recordHash($twice,$codec)!==$case['world_sha256'],'fixture_scores_unchanged'=>$before['fixtures']===$world['fixtures'],'fixture_index'=>$case['input']['fixture_index'],'source_competition'=>$before['fixtures'][$case['input']['fixture_index']]['competition']];
    return $case;
}
/** One actual source call on a declared nonzero-injury input; no kernels or seven-case regeneration. */
function recordInjuryProbe(string $root, string $output): array
{
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64-bit PHP512M.');}
    $repo=dirname(__DIR__,3);recordProtected($repo);$corpus=__DIR__.'/competitive-record-oracle.json';
    $corpusSha='1d0a88feec1e14347be4a76bce83f084ee43a3e81daad935e3462a0345a5e111';
    if(hash_file('sha256',$corpus)!==$corpusSha||realpath($output)===realpath($corpus)){throw new RuntimeException('Probe must preserve the pinned normative corpus.');}
    if(recordProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==RECORD_COMMIT||recordProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Immutable source fence mismatch.');}
    $bytes=file_get_contents($corpus);$start=strpos($bytes,'"cases":[');$tail=strrpos($bytes,'],"oracle":');
    if($start===false||$tail===false){throw new RuntimeException('Pinned corpus envelope missing.');}$start+=strlen('"cases":[');$depth=0;$quoted=false;$escaped=false;$end=null;
    for($i=$start,$n=strlen($bytes);$i<$n;$i++){
        $c=$bytes[$i];if($quoted){if($escaped){$escaped=false;}elseif($c==='\\'){$escaped=true;}elseif($c==='"'){$quoted=false;}continue;}
        if($c==='"'){$quoted=true;}elseif($c==='{'||$c==='['){$depth++;}elseif($c==='}'||$c===']'){$depth--;if($depth===0){$end=$i+1;break;}}
    }
    if($end===null){throw new RuntimeException('First actual case incomplete.');}
    $case=json_decode(substr($bytes,$start,$end-$start),true,flags:JSON_THROW_ON_ERROR);$oracle=json_decode(substr($bytes,$tail+strlen('],"oracle":'),-2),true,flags:JSON_THROW_ON_ERROR);unset($bytes);
    if(($case['id']??null)!=='actual-home'||($oracle['commit']??null)!==RECORD_COMMIT){throw new RuntimeException('Actual-home provenance mismatch.');}
    foreach($oracle['source_pins']as$path=>$sha){if(hash_file('sha256',$root.'/'.$path)!==$sha){throw new RuntimeException('Pinned PHP/codec/autoload dependency changed: '.$path);}}
    $packages=json_decode(file_get_contents($root.'/web/backend/vendor/composer/installed.json'),true,flags:JSON_THROW_ON_ERROR)['packages'];$physical=[];
    foreach($packages as$package){$path=realpath($root.'/web/backend/vendor/composer/'.$package['install-path']);if(!is_string($path)||!str_starts_with($path,$root.'/web/backend/vendor/')){throw new RuntimeException('Physical package outside immutable vendor.');}$physical[]=['name'=>$package['name'],'version'=>$package['version'],'source_reference'=>$package['source']['reference']??null,'dist_reference'=>$package['dist']['reference']??null];}
    usort($physical,fn(array$a,array$b):int=>$a['name']<=>$b['name']);if(count($physical)!==120||$physical!==$oracle['installed_packages']){throw new RuntimeException('Physical package provenance changed.');}
    require $root.'/web/backend/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');$codec=new App\Infrastructure\Persistence\SnapshotCodec;
    $input=$case['input'];if(recordHash($input['world'],$codec)!==$case['pre_world_sha256']||recordHash($input['result'],$codec)!==$case['result_sha256']){throw new RuntimeException('Actual-home input hash mismatch.');}
    $home=$input['world']['fixtures'][$input['fixture_index']]['home_club_key'];$playerIndex=array_find_key($input['world']['players'],fn(array$p):bool=>$p['club_key']===$home);if($playerIndex===null){throw new RuntimeException('Actual-home roster missing.');}
    $input['world']['players'][$playerIndex]['injury_matches']=3;$input['world']['players'][$playerIndex]['fitness']=37;$preHash=recordHash($input['world'],$codec);$world=recordClone($input['world']);
    $reflection=new ReflectionClass(App\Domain\Football\SeasonEngine::class);$source=$reflection->newInstanceWithoutConstructor();$reflection->getProperty('records')->setValue($source,new App\Domain\Football\ClubRecords);$reflection->getProperty('confidence')->setValue($source,new App\Domain\Football\SquadConfidence);
    $source->recordMatch($world,$input['fixture_index'],$input['result'],$input['rank_tables']);
    if($world['players'][$playerIndex]['injury_matches']!==3||$world['players'][$playerIndex]['fitness']!==37||recordHash($input['world'],$codec)!==$preHash){throw new RuntimeException('Actual source nonzero injury preservation failed.');}
    foreach(get_declared_classes()as$class){if(!str_starts_with($class,'App\\')){continue;}$file=realpath((new ReflectionClass($class))->getFileName());$relative=is_string($file)&&str_starts_with($file,$root.'/')?substr($file,strlen($root)+1):null;if($relative===null||!isset($oracle['source_pins'][$relative])||hash_file('sha256',$file)!==$oracle['source_pins'][$relative]){throw new RuntimeException('Unpinned actual probe dependency.');}}
    foreach($oracle['source_pins']as$path=>$sha){if(hash_file('sha256',$root.'/'.$path)!==$sha){throw new RuntimeException('Probe dependency changed.');}}recordProtected($repo);
    $probe=['schema_version'=>1,'id'=>'actual-home-derived-nonzero-injury-preservation','origin'=>'Declared helper input derived from pinned actual-home; one actual public PHP recordMatch call; not generated injured gameplay','normative_corpus_sha256'=>$corpusSha,'source_case_id'=>'actual-home','declared_mutations'=>[['path'=>['players',$playerIndex,'injury_matches'],'value'=>3],['path'=>['players',$playerIndex,'fitness'],'value'=>37]],'player_index'=>$playerIndex,'input'=>$input,'pre_world_sha256'=>$preHash,'result_sha256'=>recordHash($input['result'],$codec),'expected_world'=>$world,'world_sha256'=>recordHash($world,$codec),'float_paths'=>['input'=>recordFloats($input,$codec),'expected_world'=>recordFloats($world,$codec)],'oracle'=>$oracle];
    $candidate=tempnam(dirname($output),'.injury-probe-');if($candidate===false){throw new RuntimeException('Cannot allocate probe output.');}
    try{$payload=json_encode($probe,RECORD_JSON)."\n";if(file_put_contents($candidate,$payload)!==strlen($payload)||!rename($candidate,$output)){throw new RuntimeException('Cannot publish actual probe.');}return ['result'=>'injury-probe-captured','sha256'=>hash_file('sha256',$output),'bytes'=>filesize($output),'player_index'=>$playerIndex,'pre_world_sha256'=>$preHash,'world_sha256'=>$probe['world_sha256'],'source_pins'=>count($oracle['source_pins']),'physical_packages'=>count($physical),'peak_memory_bytes'=>memory_get_peak_usage(true)];}finally{if(is_file($candidate)){unlink($candidate);}}
}

function recordCapture(string $root,string $output,bool $verify): array
{
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64-bit PHP512M.');}
    $repo=dirname(__DIR__,3);recordProtected($repo);
    if(recordProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==RECORD_COMMIT||recordProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Immutable source fence mismatch.');}
    // Reuse the established B CLI only to verify exact physical dependency/resource provenance.
    $worldTool=$repo.'/app/tools/capture_local_world_oracles.php';if(hash_file('sha256',$worldTool)!==RECORD_WORLD_TOOL_SHA){throw new RuntimeException('Reviewed B source changed.');}
    $temporary=tempnam(sys_get_temp_dir(),'record-physical-');$candidate=null;$stream=null;
    try{
        recordProcess([PHP_BINARY,'-d','memory_limit=512M',$worldTool,'--oracle-root='.$root,'--output='.$temporary]);$generated=json_decode(file_get_contents($temporary),true,flags:JSON_THROW_ON_ERROR);$oracle=$generated['oracle'];unset($generated);unlink($temporary);
        require $root.'/web/backend/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');
        $GLOBALS['record_resource_root']=$root.'/web/backend/resources';$container=new Illuminate\Container\Container;$codec=new App\Infrastructure\Persistence\SnapshotCodec;
        // This declares the real source SeededMatchKey in the same file; no service instance/call.
        class_exists(App\Application\Careers\PlayMatchService::class);
        $inputs=recordInputs($repo.'/app/apple/LocalNextFriendly012/next-friendly-oracle.json',$codec);
        $sourceReflection=new ReflectionClass(App\Domain\Football\SeasonEngine::class);$source=$sourceReflection->newInstanceWithoutConstructor();
        $sourceReflection->getProperty('records')->setValue($source,new App\Domain\Football\ClubRecords);$sourceReflection->getProperty('confidence')->setValue($source,new App\Domain\Football\SquadConfidence);
        $candidate=tempnam(dirname($output),'.competitive-record-');if($candidate===false){throw new RuntimeException('Cannot allocate atomic output.');}$stream=fopen($candidate,'wb');if(!is_resource($stream)){throw new RuntimeException('Cannot write candidate.');}fwrite($stream,'{"schema_version":1,"cases":[');$count=0;$metrics=[];$homeBase=null;
        foreach(['home','away','cpu','discipline','shock-reversal','draw-defaults-ties','long-run-statistics']as$kind){
            if(in_array($kind,['home','away','cpu'],true)){$case=recordKernel($inputs[$kind==='cpu'?1:0],$kind,$container,$codec);if($kind==='home'){$homeBase=$case;}}
            else{$case=recordDerived($homeBase,$kind);}
            $case=recordCase($case,$source,$codec);$bytes=json_encode($case,RECORD_JSON);if($count>0){fwrite($stream,',');}if(fwrite($stream,$bytes)!==strlen($bytes)){throw new RuntimeException('Short fixture write.');}$metrics[]=['id'=>$case['id'],'fixture_index'=>$case['input']['fixture_index'],'rank_tables'=>$case['input']['rank_tables'],'float_count'=>$case['float_count'],'repeat_is_nonidempotent'=>$case['observed']['repeat_is_nonidempotent']];$count++;unset($case,$bytes);gc_collect_cycles();
        }
        foreach(get_declared_classes()as$class){if(!str_starts_with($class,'App\\')){continue;}$file=realpath((new ReflectionClass($class))->getFileName());if(!is_string($file)||!str_starts_with($file,$root.'/web/backend/app/')){throw new RuntimeException('Source class outside oracle root.');}$oracle['source_pins'][substr($file,strlen($root)+1)]=hash_file('sha256',$file);}
        foreach(RECORD_PHP_PINS as$path=>$sha){if(hash_file('sha256',$root.'/'.$path)!==$sha){throw new RuntimeException('Approved record source pin changed.');}}
        foreach($oracle['source_pins']as$path=>$sha){if(hash_file('sha256',$root.'/'.$path)!==$sha){throw new RuntimeException('Loaded source/dependency changed.');}}
        ksort($oracle['source_pins']);$oracle['controlled_input_sha256']=RECORD_INPUT_SHA;$oracle['protected_selected_pins']=RECORD_PROTECTED;$oracle['scope']='Actual public SeasonEngine.recordMatch only; genuine standalone kernel inputs plus labelled derived probes; no gameplay service, DB, simulation inside Swift helper, score-write, fitness, clock or matchday claim';
        recordProtected($repo);if(recordProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Immutable source changed.');}
        fwrite($stream,'],"oracle":'.json_encode($oracle,RECORD_JSON)."}\n");fflush($stream);fclose($stream);$stream=null;$sha=hash_file('sha256',$candidate);$size=filesize($candidate);
        if($verify){if(!is_file($output)||hash_file('sha256',$output)!==$sha){throw new RuntimeException('Competitive record fixture mismatch.');}}elseif(!rename($candidate,$output)){throw new RuntimeException('Cannot publish complete candidate.');}
        return ['result'=>$verify?'verified':'captured','sha256'=>$sha,'bytes'=>$size,'cases'=>$metrics,'source_pins'=>count($oracle['source_pins']),'protected'=>count(RECORD_PROTECTED),'peak_memory_bytes'=>memory_get_peak_usage(true)];
    }finally{if(is_resource($stream)){fclose($stream);}if(is_string($candidate)&&is_file($candidate)){unlink($candidate);}if(is_file($temporary)){unlink($temporary);}}
}
if(!function_exists('resource_path')){function resource_path($path=''){return $GLOBALS['record_resource_root'].($path===''?'':'/'.$path);}}

const RECORD_PROTECTED = [
    'app/apple/LocalController/LocalActionPlan.swift'=>'525eca40f34755aa9d44931a381e29efca23f6289922379fb55c3a6ad4d83be8',
    'app/apple/LocalController/LocalContinuationRules.swift'=>'c38fb747b5538de57b1e39b2153c4bc1fbe83f138bcf9a1ca8bdb17fa98eb76f',
    'app/apple/LocalController/LocalGameController.swift'=>'c00f705fc9ac9eb1ad80d0f9dc0f82829b52e0a28eca63f369fcd927fe0e372a',
    'app/apple/LocalController/LocalSnapshotAssembler.swift'=>'54bf52b1eab37a3a8d48ded98d4ab5423045ab7290a586e48514d827568aae31',
    'app/apple/LocalGameEngine/Compatibility/LocalClubColours.swift'=>'20ed558f2d3bf0893d0e6572876cf5e35fcb6705ec7d8f0e5c18b9b965d2f360',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityActions.swift'=>'5e27685a939d111cd8928fe3186ec60f3ea67c865abf44ec599e0293e8f569e4',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityMatch.swift'=>'0692511c101d869cd4805f75ecd20acc916df0d97f1713dea4b80447af763a3c',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityPresentation.swift'=>'f0ffb18cb7be92abb18fcbebd347c9292e2c7e46bd7d270c4b151cb560163da7',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityShootout.swift'=>'a00e5cd17a90575e07e27a7ae3b78aba5380d8dce1ac5fb894fc22463264f445',
    'app/apple/LocalGameEngine/FirstFriendly/LocalFirstFriendly.swift'=>'0945c8315e3a4d0c9a0f0f5341f78d796487b91446cd15d9913a59f26869f458',
    'app/apple/LocalGameEngine/FirstFriendly/LocalMatchReportProjection.swift'=>'5bffc7278947834d977193ef92a04b60488a914319df23ab149bc7c02c6be520',
    'app/apple/LocalGameEngine/FirstFriendly/LocalStadiumPresentation.swift'=>'143e77b86a1c3fbf205ca8095d5d2acc984c5b35e77ca171f66173cfa8bd8e6b',
    'app/apple/LocalGameEngine/FirstFriendly/LocalTimelineProjector.swift'=>'847bcc6c7b42065069e40ef4b790252c09567fedf5bae67a91760b6c9dbba897',
    'app/apple/LocalGameEngine/GameDataBundle.swift'=>'93d2f47bf8b682c4f948bd4804d5e080b2c18fde5e9403cecc77a5a236c8c3b3',
    'app/apple/LocalGameEngine/LocalAcademyDecisions.swift'=>'aef888ca8112be4a01d39ac58ed002f87991ba3ae239531833e76eace5691c16',
    'app/apple/LocalGameEngine/LocalAttemptResolver.swift'=>'cce354adecd1c4675d6caf75c1d0fe2270ec9a4ff86dab8f9cbc90fb4b87521f',
    'app/apple/LocalGameEngine/LocalClubFinance.swift'=>'cb1dcbca6f431e05204003bf946b9f1c59d4ed5abe5d4c36cb19a3065614a66f',
    'app/apple/LocalGameEngine/LocalComputerTransferMarket.swift'=>'13b0bba3053e35ac7b006997e5ba2130331e3c4d8e1916ee4277fbdf2ddebeef',
    'app/apple/LocalGameEngine/LocalContractClock.swift'=>'6636febb861a1c18d3961adf0b57dae6a6024878ed84e67ba0c7a8759ff09447',
    'app/apple/LocalGameEngine/LocalContractDecisions.swift'=>'c95c8aeef3c6c731e7bceae635812b40983c4c742e5233b57e70714f061290de',
    'app/apple/LocalGameEngine/LocalCountryCatalogue.swift'=>'181190ff7d64d26d2dc53c1b4638060829da6f0eba9c5d2d2d59c446680baa0f',
    'app/apple/LocalGameEngine/LocalGoalPatterns.swift'=>'1e0d03d7a71c9faa85e136b422efb16ff924f91b8184b1d882592e882cb53522',
    'app/apple/LocalGameEngine/LocalIncomingTransferInterest.swift'=>'0112400016464f6869c5a4d15a1ea4e0eff316348afe076e9d6a736ba76559d7',
    'app/apple/LocalGameEngine/LocalJSONValue.swift'=>'6f642abb1a5713064163c798821cb39da1a4ac303eac793b5a37847148eef7e5',
    'app/apple/LocalGameEngine/LocalLineupValidator.swift'=>'c7e3ddbdf9c4200c19488a003bf6d3657bf65c299ea407c7986cf289542559ff',
    'app/apple/LocalGameEngine/LocalLivingCareer.swift'=>'98ea922bd90395b60aa6ba0c448115340aa9c76eb4c7cd11dad9e95b4e906815',
    'app/apple/LocalGameEngine/LocalLivingYouth.swift'=>'50f575ad4d9dab4addc135657800e88c4200c30c7538c1fc4d8c6a7751ec720a',
    'app/apple/LocalGameEngine/LocalManagerProfiles.swift'=>'4f08630daa6d6892356428be6b1ddf31573b388f120867847f690d3c6bfe56f3',
    'app/apple/LocalGameEngine/LocalMatchRules.swift'=>'dcc2ed46872515c46f8f8845394ad8dbfc77e70d70e5c95abb920701dae7b246',
    'app/apple/LocalGameEngine/LocalMatchSkills.swift'=>'35d8d347bf318e2c5b86ec208f01fe38683e05e940daccff8231e54bccf70f4c',
    'app/apple/LocalGameEngine/LocalOfferReview.swift'=>'6fb799365b0c060b043910c2a7eee1049b7ee379d42b881ecdbef80dcf95650c',
    'app/apple/LocalGameEngine/LocalPHPNumber.swift'=>'77e1cdd6381679851ae85dfb6676cc93ab754abff2b466fdb6371f5a987f9af7',
    'app/apple/LocalGameEngine/LocalPlayerCountries.swift'=>'65ea72ad9b1232325e50d26ea9cb4a024051c48b9b6c9854baf215438fd74f9e',
    'app/apple/LocalGameEngine/LocalPlayerFitness.swift'=>'0374ffd78805939fa2e1b7927cc69ac10c2ab5f76b79c8e71016a4b4e73df000',
    'app/apple/LocalGameEngine/LocalPostMatchDevelopment.swift'=>'8931b2828f50b8a5bd7b64432a2ca726e4a7c54e381e37e3270a446bbf675b2b',
    'app/apple/LocalGameEngine/LocalSeasonNarrative.swift'=>'f895898703c05f73f22dd6130cb3d74483da9ef25ac9635ce5d219ce83c00cf2',
    'app/apple/LocalGameEngine/LocalSeasonSelection.swift'=>'16d154d9f66669c2f861f391927eadcda0fc4b64605abe3481bee64cb96528a5',
    'app/apple/LocalGameEngine/LocalStore/LocalAccountClaim.swift'=>'ac886d2139102d364e7ffd6e9fb9479b615b7c7f9c93efa48ce558d4cea5c8da',
    'app/apple/LocalGameEngine/LocalStore/LocalCareerRecord.swift'=>'f5d758f768debb57f2116394c9b210ada350f1f5cc9649f9a994cc53ae2ac9b8',
    'app/apple/LocalGameEngine/LocalStore/LocalGameFiles.swift'=>'785c28cf710b93a76d217727cd1bee2fc3c47a176b4fdb078502ca2a96e2b71b',
    'app/apple/LocalGameEngine/LocalStore/LocalGameStore.swift'=>'e14f8f4f9d03eeacd4801fbf5f3368d3b26a863e47f559e825a4331391623623',
    'app/apple/LocalGameEngine/LocalTeamStrength.swift'=>'64e2200215367e0129a6ad9fc2070fc11f1335788b72632cc7aefe431f49df92',
    'app/apple/LocalGameEngine/LocalTeamTactics.swift'=>'6d2751cef672ef8554cf81e967a6126d94ee2e41ec31da74ff08c4e57c3f9ebb',
    'app/apple/LocalGameEngine/LocalTransferPricing.swift'=>'ec094d718b74ad1a98a5775725fe80e6d5024ba0624419a92c8016e6a16aea71',
    'app/apple/LocalGameEngine/LocalWeeklyEconomy.swift'=>'6a68848caff91a0e265d7b8ccefe213c30cce9a579a03c666f1a30c786f5d1d0',
    'app/apple/LocalGameEngine/LocalWorldClubRules.swift'=>'a6d0ddc1b39ba204fd29aa2eaa464396aa8520de3585813e85e8e30ca71dad1a',
    'app/apple/LocalGameEngine/LocalWorldCompetitions.swift'=>'1515ce8d6d15205f136c883a4dcc646858f43023b7d56c583bbe7e3b5a13060d',
    'app/apple/LocalGameEngine/LocalWorldFactory.swift'=>'d010f9377a98d6602de5de6f1a7ad197315fd02105f5f392f7e5b6b02b566da1',
    'app/apple/LocalGameEngine/LocalWorldPlayers.swift'=>'36b053272d4549bb70744cd85ea21a67da49a8fcbbed9f065a4e83357d568831',
    'app/apple/LocalGameEngine/LocalWorldState.swift'=>'723934b1358293e1eeaadbc50836bc1e066e20ae86e50dd84dc72413ea5b3207',
    'app/apple/LocalGameEngine/Projection/LocalCalendarViews.swift'=>'712f57922d518aa0ae5e6263dc362e92756bf934ac92e4e812e75e5cc4e3dd82',
    'app/apple/LocalGameEngine/Projection/LocalClubRecordViews.swift'=>'0e4f832aa742cac8ee6c412be4d194fd569cf43b577efb24f4175beac0c28c21',
    'app/apple/LocalGameEngine/Projection/LocalEconomyViews.swift'=>'edd24abf5228d36dd1b67c3c58525a8e6756fd2c1b38a3e88f0eb3930833406e',
    'app/apple/LocalGameEngine/Projection/LocalFootballViews.swift'=>'88ef3bce6516227c1125f334f316e19443c5677efc7846c0a906141ebe7768dd',
    'app/apple/LocalGameEngine/Projection/LocalLivingViews.swift'=>'a31150d137b7f9d83aaf52450f6295591e91a22aebf6818841b244ae8e564add',
    'app/apple/LocalGameEngine/Projection/LocalMarketViewRules.swift'=>'8ad575bf9c079a8b6018c041e0e5322263e28895ddf15836ac137e3a4dfff68f',
    'app/apple/LocalGameEngine/Projection/LocalPlayerViews.swift'=>'22af646f288691fb55afbce9b26221ecd080f6aeab792dd0416816e1f5fc2f1a',
    'app/apple/LocalGameEngine/Projection/LocalPublicViews.swift'=>'b1a52942da5615c6ea58171057109c9efc9cfd9882e223c9ad65ec5ccbbe0ba7',
    'app/apple/LocalGameEngine/Resources/countries-v1.json'=>'4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2',
    'app/apple/LocalGameEngine/Resources/next-world-v1.json'=>'81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d',
    'app/apple/LocalGameEngine/SeededRandom.swift'=>'4476ae9698dd4a1c963397676b1f49a6b81ea852cc06677cbda9ad199b2bd9fc',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialFrames.swift'=>'f60a488b6158af3f84fdc3b9c39802c7c566479b3bea8856afab55d8f5cc3cfc',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialGoals.swift'=>'86db3257a1d6e2e7ae0f25e8018e740b5fd49793726e7f07c0cabc85208dcd3e',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialMatch.swift'=>'46af674cde59ee0b72da023b460f13a061b67fc296dcbddf8cb223c7119c904e',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialPositioning.swift'=>'1639bc1c00e0241e1052aab0d67128fdfac6d8236b9a6d1ba67a9e77ad70c1bb',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialPossession.swift'=>'ec16bd01b3a4de28e2fecccb8c6029469c817c5303a4817cb4aa1f3ffe05aa42',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialState.swift'=>'ced37a8fe961205342d4795350d1bdc7ad65a6106b289e5b97ba10c4601e423f',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialTimeline.swift'=>'388708fef567f4fde19e4865d3ed27e9916a241d228a9ebad0699e11163d9aa1',
    'app/apple/LocalNextFriendly012/LocalNextFriendly.swift'=>'eb3a4bfedb257f1e84713f2bfc453800a991a5ce95de62153354c20e44fc8981',
    'app/apple/LocalRulesInputs.xcfilelist'=>'74421df0c4035f8bf47018bd7be0980c5b1367c7dcd3d1526b243deeec29986b',
    'app/apple/TheGaffer.xcodeproj/project.pbxproj'=>'5e6f1c6c0605d90c65edfaae1f6a44545f434136a2b6ecf32cc22a53631af0f9',
    'app/apple/TheGaffer/LocalAppleAuthorization.swift'=>'fb7238a7dfae87dd9a8c7ad3e471b2fe16182afa97ec34072c8c12d64321fde7',
    'app/apple/TheGaffer/LocalBridgeRequest.swift'=>'f04c539a16f9257a18d29e7ac219bedcc63aa95bb66f77d0fc389754aaa72649',
    'app/apple/TheGaffer/LocalGameStoragePolicy.swift'=>'e265379f096aa39209e6258ba4ff6da9bbf9f41c7792901776141e6d03e535e3',
    'app/apple/TheGaffer/LocalGameWebBridge.swift'=>'8bd7de8888f99f34d557cefb32c5f2f90a8563c8522c3196f9b18dd78c449ae7',
    'app/apple/TheGaffer/LocalNativeConnection.swift'=>'23e416dd830a8b8ad45bc8a455a3887a6719119da83da1a1273dd8ac0852cad8',
    'app/apple/TheGaffer/LocalNativeIdentity.swift'=>'ecf6e9fff05032aa34783f7979ff88c51d238b9e3743b5e7e9a48b6a9111c7cb',
    'app/apple/TheGaffer/LocalProtectedOpen.c'=>'9e31ec9d0ffd6c70935b7fcdb8031bf130e9f5c05842d4aae803495ffff59297',
    'app/apple/TheGaffer/LocalProtectedOpen.h'=>'26a4ad405b072f317412f4ae6101cfcf70f15ffae8b6db629dafbc1f93226c22',
    'app/apple/TheGaffer/LocalRuleManifest.swift'=>'09eea6563d2e6a66425f86949190a6b16e12fe1163123d3ed729b174cc71a7b7',
    'app/apple/TheGaffer/TheGafferApp.swift'=>'1707184257fccbc4343b20472d0d1cd64dab622abc003e74d67048b99608328c',
];
const RECORD_PHP_PINS = [
    'web/backend/app/Domain/Football/ClubRecords.php'=>'6fd1c23d14bd038f4d06287cd6323ac3942ce7d5a541ffdf3fbd9d9903ff534f',
    'web/backend/app/Domain/Football/Journeyman.php'=>'7604097ed09819bfa892647823de43a0714b3d62ddd88233bfe8f42a8307401c',
    'web/backend/app/Domain/Football/LeagueTableRanking.php'=>'a83ce50c651d7d993a8b294409535a964a5c33c8ba1696b70a5dfee44a04df6f',
    'web/backend/app/Domain/Football/PlayerInfluence.php'=>'c1b85c23936755579184606e8e91f1a2841a23f74a1b8d9a87475de52cfcb35c',
    'web/backend/app/Domain/Football/PlayerSkill.php'=>'0f2ada1362b30e894a849360e5cf9e56ef87a3d4e9a5e0c1e148e30a42eb5c2c',
    'web/backend/app/Domain/Football/Position.php'=>'8d48907bd7c379c37fa915f37fece98855698b9382bf506dedeeec2073601444',
    'web/backend/app/Domain/Football/SeasonEngine.php'=>'e52cffff0ed3fcd1c3fc215048c725f6978a81409918fda67bac5beccdadfbd8',
    'web/backend/app/Domain/Football/SeededRandom.php'=>'077744ccf94c7574e382305506dde2de770b3e01eb5cb3c72c591d59302cb6b8',
    'web/backend/app/Domain/Football/SquadConfidence.php'=>'0b509e4fc7dfeef461b63d6680d6b9884b6c061f531620ced29ee385627b1137',
    'web/backend/app/Domain/Football/WunderKid.php'=>'a0c9ee8b77a70aab58644a650d66ddb4c0f29d12f7c98f527f6a6c7101e95485',
];
const RECORD_WORLD_TOOL_SHA = '4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99';
try { $options=getopt('',['oracle-root:','output:','verify','injury-probe-only']); $root=isset($options['oracle-root'])?realpath($options['oracle-root']):false; if($root===false){throw new InvalidArgumentException('Required immutable --oracle-root.');} if(array_key_exists('injury-probe-only',$options)&&!isset($options['output'])){throw new InvalidArgumentException('Probe requires explicit workspace/temp --output.');} $output=$options['output']??__DIR__.'/competitive-record-oracle.json'; $result=array_key_exists('injury-probe-only',$options)?recordInjuryProbe($root,$output):recordCapture($root,$output,array_key_exists('verify',$options)); echo json_encode($result,RECORD_JSON)."\n"; } catch(Throwable $e) { fwrite(STDERR,$e::class.': '.$e->getMessage()."\n"); exit(1); }
