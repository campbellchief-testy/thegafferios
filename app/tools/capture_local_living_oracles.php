<?php

declare(strict_types=1);

/** Development-only actual component oracle; never an installed-game dependency. */
const LIVING_COMMIT = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const LIVING_WORLD_TOOL_SHA = '4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99';
function livingProcess(array $args): string
{
    $p = proc_open($args, [0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']], $pipes);
    if (!is_resource($p)) { throw new RuntimeException('Cannot start controlled source process.'); }
    fclose($pipes[0]); $out=stream_get_contents($pipes[1]); stream_get_contents($pipes[2]); fclose($pipes[1]); fclose($pipes[2]);
    if (proc_close($p)!==0 || !is_string($out)) { throw new RuntimeException('Controlled source process failed; trace suppressed.'); }
    return trim($out);
}
function livingHash(array $value, App\Infrastructure\Persistence\SnapshotCodec $codec): string { return hash('sha256',$codec->canonicalBytes($value)); }
function livingFloats(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec, array $path=[]): array
{
    if (is_float($value)) { return [['path'=>$path,'php_type'=>'float','ieee754_be_hex'=>bin2hex(pack('E',$value)),'canonical'=>$codec->canonicalBytes(['value'=>$value])]]; }
    $rows=[]; if(is_array($value)) { foreach($value as $key=>$child) { $rows=[...$rows,...livingFloats($child,$codec,[...$path,$key])]; } } return $rows;
}
function livingMutate(array &$world,array $mutations): void
{
    foreach($mutations as $change) {
        $node=&$world; $path=$change['path']; $key=array_pop($path);
        foreach($path as $segment) { if(!array_key_exists($segment,$node)) { throw new RuntimeException('Invalid declared input path.'); } $node=&$node[$segment]; }
        if(($change['remove']??false)===true) { unset($node[$key]); } else { $node[$key]=$change['value']; }
        unset($node);
    }
}
function livingCapture(string $root): array
{
    if(PHP_INT_SIZE!==8 || ini_get('memory_limit')!=='512M') { throw new RuntimeException('Requires64-bit PHP512M.'); }
    $tool=__DIR__.'/capture_local_world_oracles.php';
    if(hash_file('sha256',$tool)!==LIVING_WORLD_TOOL_SHA) { throw new RuntimeException('Reviewed world capture changed.'); }
    $temp=tempnam(sys_get_temp_dir(),'gaffer-living-world-'); if($temp===false) { throw new RuntimeException('Cannot allocate scratch.'); }
    try { livingProcess([PHP_BINARY,'-d','memory_limit=512M',$tool,'--oracle-root='.$root,'--output='.$temp]); $data=json_decode(file_get_contents($temp),true,flags:JSON_THROW_ON_ERROR); } finally { unlink($temp); }
    $worldCases=array_slice($data['cases'],0,2); $oracle=$data['oracle']; unset($data);
    if($oracle['commit']!==LIVING_COMMIT) { throw new RuntimeException('Unexpected source revision.'); }
    require $root.'/web/backend/vendor/autoload.php';
    date_default_timezone_set('UTC'); ini_set('serialize_precision','-1');
    $container=new Illuminate\Container\Container;
    $living=$container->make(App\Domain\Football\LivingCareerEngine::class);
    $selector=$container->make(App\Domain\Football\SeasonEngine::class);
    $codec=new App\Infrastructure\Persistence\SnapshotCodec;
    $countries=(new App\Domain\Football\CountryCatalog)->all();
    $cases=[];
    $run=function(string $id,array $world,array $input,array $operations) use (&$cases,$living,$selector,$codec): void {
        $pre=livingHash($world,$codec); $steps=[];
        foreach($operations as $operation) {
            $kind=$operation['operation'];$args=$operation['arguments']??[];$returned=null;$error=null;$before=$world;
            try {
                switch($kind) {
                    case 'ensure':$living->ensure($world);break;
                    case 'advance_trialists':$living->advanceTrialistsAfterMatch($world);break;
                    case 'clock_advance':$returned=App\Domain\Football\ContractClock::advance($world);break;
                    case 'process_expired':$living->processExpiredContracts($world);break;
                    case 'selection':$returned=$selector->selection($world,$args['club_key']);break;
                    default:throw new RuntimeException('Unknown declared component operation.');
                }
            } catch(DomainException $exception) {
                if(($operation['expected_error']??null)!==DomainException::class || $kind!=='selection' || $args['club_key']!==$world['human_club_key']) { throw $exception; }
                if($world!==$before) { throw new RuntimeException('Human insufficient rejection mutated input.'); } $error=DomainException::class;
            }
            if(isset($operation['expected_error']) && $error===null) { throw new RuntimeException('Expected human insufficient rejection absent.'); }
            $floats=['world'=>livingFloats($world,$codec),'return'=>livingFloats($returned,$codec)];
            $steps[]=['operation'=>$kind,'arguments'=>$args,'expected_return'=>$returned,'error_class'=>$error,'expected_world'=>$world,'canonical_sha256'=>livingHash($world,$codec),'float_paths'=>$floats,'float_count'=>array_sum(array_map('count',$floats))];
        }
        $cases[]=['id'=>$id,'input'=>$input,'pre_world_sha256'=>$pre,'steps'=>$steps];
    };
    foreach($worldCases as $i=>$record) {
        $world=$record['expected_world'];
        $run('living-normal-'.$i,$world,['factory_input'=>$record['input'],'declared_mutations'=>[]],[['operation'=>'ensure'],['operation'=>'ensure'],['operation'=>'advance_trialists']]);
        $human=$world['human_club_key']; $opponent=$world['calendar']['friendly_opponents'][0]??null;
        // Use actual source first-friendly fixture instead of assuming the opponent's index.
        $play=(new ReflectionClass(App\Application\Careers\PlayMatchService::class))->newInstanceWithoutConstructor();
        $fixture=(new ReflectionMethod($play,'friendlyFixture'))->invoke($play,$world,-4); $opponent=$fixture['away_club_key'];
        $run('selection-normal-'.$i,$world,['factory_input'=>$record['input'],'declared_mutations'=>[]],[['operation'=>'selection','arguments'=>['club_key'=>$human]],['operation'=>'selection','arguments'=>['club_key'=>$opponent]]]);
    }
    $base=$worldCases[0]['expected_world']; $factoryInput=$worldCases[0]['input']; $human=$base['human_club_key']; $ai=1;
    foreach([0,10] as $available) {
        $mutations=[];$n=0;
        foreach($base['players'] as $index=>$player) { if($player['club_key']===$ai) { $mutations[]=['path'=>['players',$index,'registered'],'value'=>$n++<$available]; } }
        $world=$base;livingMutate($world,$mutations);
        $run('selection-derived-ai-available'.$available,$world,['factory_input'=>$factoryInput,'declared_mutations'=>$mutations],[['operation'=>'selection','arguments'=>['club_key'=>$ai]]]);
    }
    $mutations=[];$n=0;
    foreach($base['players'] as $index=>$player) { if($player['club_key']===$human) { $mutations[]=['path'=>['players',$index,'registered'],'value'=>$n++<10]; } }
    $world=$base;livingMutate($world,$mutations);
    $run('selection-derived-human-insufficient',$world,['factory_input'=>$factoryInput,'declared_mutations'=>$mutations],[['operation'=>'selection','arguments'=>['club_key'=>$human],'expected_error'=>DomainException::class]]);
    $mutations=[];$n=0;
    foreach($base['players'] as $index=>$player) {
        if($player['club_key']!==$human) {continue;}
        $mutations[]=['path'=>['players',$index,'ability'],'value'=>150];$mutations[]=['path'=>['players',$index,'skill'],'value'=>'Good'];
        if($n===0) {$mutations[]=['path'=>['players',$index,'squad_status'],'value'=>'reserve'];}
        if($n===1) {$mutations[]=['path'=>['players',$index,'injury_matches'],'value'=>1];}
        if($n===2) {$mutations[]=['path'=>['players',$index,'suspension_matches'],'value'=>1];}
        $n++;
    }
    $world=$base;livingMutate($world,$mutations);
    $run('selection-derived-ties-and-exclusions',$world,['factory_input'=>$factoryInput,'declared_mutations'=>$mutations],[['operation'=>'selection','arguments'=>['club_key'=>$human]]]);
    $mutations=[];$n=0;
    foreach($base['players'] as $index=>$player) {if($player['club_key']===$ai){$eligible=$player['position']!=='Goalkeeper'&&$n<10;if($eligible){$n++;}$mutations[]=['path'=>['players',$index,'registered'],'value'=>$eligible];}}
    $world=$base;livingMutate($world,$mutations);
    $run('selection-derived-ai-missing-keeper',$world,['factory_input'=>$factoryInput,'declared_mutations'=>$mutations],[['operation'=>'selection','arguments'=>['club_key'=>$ai]]]);
    $fixtureIndex=array_find_key($base['fixtures'],fn(array $f):bool=>$f['round']===8&&!($f['knockout']??false)&&in_array($human,[$f['home_club_key'],$f['away_club_key']],true));
    if(!is_int($fixtureIndex)){throw new RuntimeException('Actual international fixture missing.');}
    $mutations=[['path'=>['active_fixture_index'],'value'=>$fixtureIndex]];
    foreach($base['players'] as $index=>$player){if($player['club_key']===$human){foreach(['country'=>'Brazil','skill'=>'Excellent','ability'=>190] as $key=>$value){$mutations[]=['path'=>['players',$index,$key],'value'=>$value];}}}
    $world=$base;livingMutate($world,$mutations);
    $run('selection-derived-international-window',$world,['factory_input'=>$factoryInput,'declared_mutations'=>$mutations],[['operation'=>'selection','arguments'=>['club_key'=>$human]]]);
    $world=$base;$living->ensure($world);
    $mutations=[['path'=>['calendar','contract_tick'],'remove'=>true],['path'=>['living','youth','trialists',0,'age'],'value'=>12],['path'=>['living','youth','trialists',0,'trial_matches_remaining'],'value'=>99],['path'=>['living','board','assessment'],'value'=>['decision'=>'Protected review period']]];
    livingMutate($world,$mutations);$world['players'][0]['contract']=['expires_season'=>4];$world['living']['manager']['reputation_scores']=null;
    $run('living-derived-restored-normalization',$world,['world'=>$world,'derived'=>true,'description'=>'Actual initialized world with explicit legacy clock, trialist bounds, board phrase and null reputation scores'],[['operation'=>'ensure'],['operation'=>'ensure']]);
    $mutations=[];$owned=0;$aiCount=0;
    foreach($base['players'] as $index=>$player) {
        if($player['club_key']===$human && $owned<2) {
            $mutations[]=['path'=>['players',$index,'age'],'value'=>$owned===0?17:25];$mutations[]=['path'=>['players',$index,'contract','expires_tick'],'value'=>1];$owned++;
        } elseif($player['club_key']!==$human && $aiCount<3) {
            $mutations[]=['path'=>['players',$index,'age'],'value'=>$aiCount===2?40:25];$mutations[]=['path'=>['players',$index,'contract','expires_tick'],'value'=>1];$mutations[]=['path'=>['players',$index,'seeded_ai_contract_departure'],'value'=>$aiCount===0];$aiCount++;
        }
    }
    $world=$base;livingMutate($world,$mutations);
    $run('living-derived-expiry-branches',$world,['factory_input'=>$factoryInput,'declared_mutations'=>$mutations],[['operation'=>'ensure'],['operation'=>'clock_advance'],['operation'=>'process_expired']]);
    unset($worldCases,$base,$world);
    foreach(get_declared_classes() as $class) { if(!str_starts_with($class,'App\\')) {continue;} $file=realpath((new ReflectionClass($class))->getFileName());if(!is_string($file)||!str_starts_with($file,$root.'/web/backend/app/')){throw new RuntimeException('App class outside pinned source.');}$oracle['source_pins'][substr($file,strlen($root)+1)]=hash_file('sha256',$file); }
    ksort($oracle['source_pins'],SORT_STRING);$oracle['capture_boundary']='Actual Living and Season selection components; plain Container, no database/Application/account/network; fresh B CLI memory-only generation subprocess';
    $oracle['world_capture_source_sha256']=LIVING_WORLD_TOOL_SHA;
    if(livingProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==LIVING_COMMIT||livingProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Oracle source fence changed.');}
    return ['schema_version'=>1,'oracle'=>$oracle,'country_catalogue'=>['ordered_countries'=>$countries,'canonical_sha256'=>livingHash($countries,$codec),'icu_version'=>INTL_ICU_VERSION,'icu_data_version'=>defined('INTL_ICU_DATA_VERSION')?INTL_ICU_DATA_VERSION:null],'cases'=>$cases];
}
try {
    $options=getopt('',['oracle-root:','output:','verify']);$root=isset($options['oracle-root'])?realpath($options['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required --oracle-root pinned checkout.');}
    $output=$options['output']??dirname(__DIR__,2).'/fixtures/local-living005/living-selection-v1.json';$fixture=livingCapture($root);$bytes=json_encode($fixture,JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE|JSON_THROW_ON_ERROR)."\n";
    if(array_key_exists('verify',$options)){if(!is_file($output)||!hash_equals(hash('sha256',$bytes),hash_file('sha256',$output))){throw new RuntimeException('Actual component fixture mismatch.');}}
    elseif(!is_dir(dirname($output))||file_put_contents($output,$bytes)!==strlen($bytes)){throw new RuntimeException('Cannot write requested fixture.');}
    echo json_encode(['result'=>array_key_exists('verify',$options)?'verified':'captured','sha256'=>hash('sha256',$bytes),'bytes'=>strlen($bytes),'cases'=>count($fixture['cases']),'source_pins'=>count($fixture['oracle']['source_pins']),'peak_memory_bytes'=>memory_get_peak_usage(true)],JSON_THROW_ON_ERROR)."\n";
} catch(Throwable $error) {fwrite(STDERR,$error::class.': '.$error->getMessage()."\n");exit(1);}
