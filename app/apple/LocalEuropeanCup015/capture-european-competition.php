<?php

declare(strict_types=1);
/** Unselected source oracle. Order is captured before JSON; no gameplay or storage authority. */
const EURO_REVISION='3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const EURO_WORLD_SHA='c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123';
const EURO_MAX_FILE=100000000;
const EURO_JSON=JSON_THROW_ON_ERROR|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE|JSON_PRESERVE_ZERO_FRACTION;
function euroGit(string $root,array $args):string {
    $p=proc_open(['git','--no-optional-locks','-C',$root,...$args],[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes);if(!is_resource($p)){throw new RuntimeException('Cannot inspect immutable source.');}fclose($pipes[0]);$out=stream_get_contents($pipes[1]);stream_get_contents($pipes[2]);fclose($pipes[1]);fclose($pipes[2]);if(proc_close($p)!==0||!is_string($out)){throw new RuntimeException('Source inspection failed.');}return trim($out);
}
function euroFence(string $repo,string $root):void {
    if(euroGit($root,['rev-parse','HEAD'])!==EURO_REVISION||euroGit($root,['status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Requires clean immutable PHP3bb.');}
    foreach(EURO_PROTECTED as$p=>$sha){if(!is_file($repo.'/'.$p)||hash_file('sha256',$repo.'/'.$p)!==$sha){throw new RuntimeException('Protected existing input changed: '.$p);}}
    foreach(EURO_SOURCE as$p=>$sha){if(hash_file('sha256',$root.'/'.$p)!==$sha){throw new RuntimeException('Approved source changed: '.$p);}}
}
function euroHash(array $v,App\Infrastructure\Persistence\SnapshotCodec $c):string{return hash('sha256',$c->canonicalBytes($v));}
function euroClone(array $v):array{return unserialize(serialize($v),['allowed_classes'=>false]);}
function euroOrder(array $w):array{return array_keys($w['european_competitions']??[]);}
function euroFloats(mixed $v,App\Infrastructure\Persistence\SnapshotCodec $c,array $path=[]):array {
    if(is_float($v)){return [['path'=>$path,'php_type'=>'float','ieee754_be_hex'=>bin2hex(pack('E',$v)),'canonical'=>$c->canonicalBytes(['value'=>$v])]];}$rows=[];if(is_array($v)){foreach($v as$k=>$x){$rows=[...$rows,...euroFloats($x,$c,[...$path,$k])];}}return $rows;
}
function euroPatch(array &$w,array $patches):void {
    foreach($patches as$p){$target=&$w;$path=$p['path'];$key=array_pop($path);foreach($path as$part){$target=&$target[$part];}if($p['remove']??false){unset($target[$key]);}else{$target[$key]=$p['value'];}unset($target);}
}
function euroSet(array $p,mixed $v):array{return ['path'=>$p,'value'=>$v];}
function euroRemove(array $p):array{return ['path'=>$p,'remove'=>true];}
/** Input differences only; complete normative outputs are never pruned. */
function euroInputPatches(array $base,array $prepared):array {
    $patches=[];foreach($base as$k=>$v){if(!array_key_exists($k,$prepared)){$patches[]=euroRemove([$k]);}}
    foreach($prepared as$k=>$v){if(!array_key_exists($k,$base)||$v!==$base[$k]){$patches[]=euroSet([$k],$v);}}return $patches;
}
function euroReopen(array $world,App\Infrastructure\Persistence\SnapshotCodec $codec):array {
    $encoded=$codec->encode($world);$decoded=$codec->decode($encoded['payload'],$encoded['checksum'],$encoded['uncompressed_length'],$encoded['compression']);
    return [$decoded,['boundary'=>'ACTUAL SnapshotCodec.encode then decode; not canonicalBytes substitute','checksum'=>$encoded['checksum'],'uncompressed_length'=>$encoded['uncompressed_length'],'compression'=>$encoded['compression'],'competition_order_before'=>euroOrder($world),'competition_order_after'=>euroOrder($decoded)]];
}
/** Explicit synthetic score inputs on real scheduler fixtures, never simulated match claims. */
function euroCompletedPatches(array $world,string $name,bool $variants=true):array {
    $patches=[];foreach($world['european_competitions'][$name]['ties']as$i=>$tie){
        $first=$tie['first_leg_fixture_index'];$second=$tie['second_leg_fixture_index'];$pattern=$variants?$i%8:0;
        [$fh,$fa,$sh,$sa]=match($pattern){0=>[2,0,0,0],1=>[1,0,2,1],5=>[0,2,0,0],6=>[2,1,1,0],default=>[0,0,0,0]};
        foreach([[$first,'home_goals',$fh],[$first,'away_goals',$fa],[$second,'home_goals',$sh],[$second,'away_goals',$sa]]as[$index,$field,$v]){$patches[]=euroSet(['fixtures',$index,$field],$v);}
        if($pattern===2){$patches[]=euroSet(['fixtures',$second,'winner_club_key'],$tie['team_b']);}
        elseif($pattern===4){$patches[]=euroSet(['fixtures',$second,'winner_club_key'],(string)$tie['team_a']);}
        elseif($pattern===7){$patches[]=euroSet(['fixtures',$second,'winner_club_key'],true);}
    }return $patches;
}
function euroOnly(array $w,string $name):array {
    foreach(array_keys($w['european_competitions'])as$other){if($other!==$name){$w['european_competitions'][$other]['winner']=$w['european_competitions'][$other]['entrants'][0];}}return $w;
}
/** Actual source preparation of component inputs; never copies expected-state formulas. */
function euroPrepared(array $base,string $name,int $round,App\Domain\Football\EuropeanCompetitionScheduler $scheduler,App\Infrastructure\Persistence\SnapshotCodec $codec):array {
    $world=euroOnly(euroClone($base),$name);$history=[];
    while((int)$world['european_competitions'][$name]['round']<$round){$patches=euroCompletedPatches($world,$name,false);euroPatch($world,$patches);$before=euroHash($world,$codec);$order=euroOrder($world);$scheduler->advanceCompletedStages($world);$history[]=['operation'=>'actual advanceCompletedStages input preparation','declared_score_patches'=>$patches,'before_world_sha256'=>$before,'after_world_sha256'=>euroHash($world,$codec),'competition_order_before'=>$order,'competition_order_after'=>euroOrder($world)];}
    return [$world,$history];
}
function euroScenario(string $id,string $context,array $patches,array $operations,string $branch,array $preparation=[]):array{return ['id'=>$id,'context_id'=>$context,'declared_patches'=>$patches,'operations'=>$operations,'branch'=>$branch,'input_preparation'=>$preparation];}
function euroPlans(array $contexts,App\Domain\Football\EuropeanCompetitionScheduler $scheduler,App\Infrastructure\Persistence\SnapshotCodec $codec):array {
    $base=$contexts['raw-custom0']['world'];$euro=$contexts['raw-euro65']['world'];$plans=[];$init=['operation'=>'initialize'];$advance=['operation'=>'advanceCompletedStages'];$prepare=['operation'=>'prepareNextSeason'];
    $plans[]=euroScenario('fresh-fallback-repeat','raw-custom0',[euroRemove(['european_competitions'])],[$init,$init],'Actual qualification fallback, fixed fresh order, repeat repair');
    $fields=$scheduler->qualificationFields($euro);$plans[]=euroScenario('fresh-provided-euro','raw-euro65',[euroRemove(['european_competitions']),euroSet(['next_european_entrants'],$fields)],[$init],'Actual qualified explicit field consumed and removed');
    $plans[]=euroScenario('fresh-internal-advance','raw-custom0',[euroRemove(['european_competitions'])],[$advance],'Advance internal initialize carries fresh fixed order');
    $plans[]=euroScenario('empty-existing-no-opening','raw-custom0',[euroSet(['european_competitions'],[])],[$init,$advance],'Existing empty state stays empty; does not imply missing');
    $fresh=euroClone($base);unset($fresh['european_competitions']);$scheduler->initialize($fresh);$completeFresh=[];foreach(array_keys($fresh['european_competitions'])as$name){$completeFresh=[...$completeFresh,...euroCompletedPatches($fresh,$name)];}
    $plans[]=euroScenario('raw-initialize-direct-chain','raw-custom0',[euroRemove(['european_competitions'])],[$init,['operation'=>'advanceCompletedStages','declared_patches'=>$completeFresh]],'Raw direct initialize to advance preserves source order');
    $plans[]=euroScenario('initialize-codec-reopen-chain','raw-custom0',[euroRemove(['european_competitions'])],[$init,['operation'=>'codec_reopen'],['operation'=>'advanceCompletedStages','declared_patches'=>$completeFresh]],'Actual codec boundary deliberately changes order; no implicit boundary');
    $complete=[];foreach(array_keys($base['european_competitions'])as$name){$complete=[...$complete,...euroCompletedPatches($base,$name)];}
    $plans[]=euroScenario('paired-raw-completed','raw-custom0',$complete,[$advance],'Identical leaf score patches; raw order fixture append');
    $plans[]=euroScenario('paired-reopened-completed','reopened-custom0',$complete,[$advance],'Identical leaf score patches; ACTUAL reopened order append');
    $dates=[euroSet(['calendar','season'],3)];foreach($base['european_competitions']as$state){foreach($state['fixture_indexes']as$index){$dates[]=euroSet(['fixtures',$index,'date'],'1900-01-01');}}$first=$base['european_competitions']['European Cup']['fixture_indexes'][0];$dates[]=euroSet(['fixtures',$first,'home_goals'],1);
    $plans[]=euroScenario('season3-unplayed-date-repair','raw-custom0',$dates,[$init],'Played date retained, unplayed per-leg season date repairs');
    [$round2,$prep]=euroPrepared($base,'European Cup',2,$scheduler,$codec);$patch=euroCompletedPatches($round2,'European Cup',false);euroPatch($round2,$patch);
    $plans[]=euroScenario('ec-round2-to-groups','raw-custom0',euroInputPatches($base,$round2),[$advance],'Actual 8 winners, interleaved group legs/rotation',$prep);
    [$groups,$groupPrep]=euroPrepared($base,'European Cup',3,$scheduler,$codec);$draw=euroClone($groups);$groupScores=[];
    foreach($draw['european_competitions']['European Cup']['fixture_indexes']as$index){$draw['fixtures'][$index]['date']='1900-01-01';$groupScores[] = euroSet(['fixtures',$index,'home_goals'],0);$groupScores[] = euroSet(['fixtures',$index,'away_goals'],0);}
    $firstGroup=$draw['european_competitions']['European Cup']['fixture_indexes'][0];$draw['fixtures'][$firstGroup]['home_goals']=0;$draw['fixtures'][$firstGroup]['away_goals']=0;
    $plans[]=euroScenario('ec-groups-stable-ties','raw-custom0',euroInputPatches($base,$draw),[$init,['operation'=>'advanceCompletedStages','declared_patches'=>$groupScores]],'First repair unplayed GROUP wrong dates while played member stays wrong; then all sporting keys equal, stable original group order',$groupPrep);
    $sport=euroClone($groups);foreach($sport['european_competitions']['European Cup']['fixture_indexes']as$i=>$index){$sport['fixtures'][$index]['home_goals']=$i%4;$sport['fixtures'][$index]['away_goals']=$i%2;}
    $plans[]=euroScenario('ec-groups-sporting-rank','raw-custom0',euroInputPatches($base,$sport),[$advance],'Actual group points/GD/GF and neutral final',$groupPrep);
    $final=euroClone($draw);euroPatch($final,$groupScores);$scheduler->advanceCompletedStages($final);$index=$final['european_competitions']['European Cup']['fixture_indexes'][0];$final['fixtures'][$index]['date']='1900-01-01';
    $finalScores=[euroSet(['fixtures',$index,'home_goals'],2),euroSet(['fixtures',$index,'away_goals'],0),euroSet(['fixtures',$index,'winner_club_key'],$final['fixtures'][$index]['home_club_key'])];
    $plans[]=euroScenario('ec-final-date-repair-complete','raw-custom0',euroInputPatches($base,$final),[$init,['operation'=>'advanceCompletedStages','declared_patches'=>$finalScores]],'Unplayed neutral-FINAL wrong date repaired, then actual final winner/empty indexes; generic already-winner skip covered separately',$groupPrep);
    [$semi,$semiPrep]=euroPrepared($base,"Cup Winners' Cup",4,$scheduler,$codec);euroPatch($semi,euroCompletedPatches($semi,"Cup Winners' Cup",false));
    $plans[]=euroScenario('cwc-semi-neutral-final','raw-custom0',euroInputPatches($base,$semi),[$advance],'Round4 to neutral round5 January final',$semiPrep);
    $cFinal=euroClone($semi);$scheduler->advanceCompletedStages($cFinal);$index=$cFinal['european_competitions']["Cup Winners' Cup"]['fixture_indexes'][0];$cFinal['fixtures'][$index]['home_goals']=0;$cFinal['fixtures'][$index]['away_goals']=1;$cFinal['fixtures'][$index]['winner_club_key']=$cFinal['fixtures'][$index]['away_club_key'];$cFinal['fixtures'][$index]['date']='1900-01-01';
    $plans[]=euroScenario('cwc-final-complete','raw-custom0',euroInputPatches($base,$cFinal),[$advance],'Played neutral-FINAL wrong date retained; actual CWC final winner cast',$semiPrep);
    [$uefa,$uefaPrep]=euroPrepared($euro,'UEFA Cup',5,$scheduler,$codec);euroPatch($uefa,euroCompletedPatches($uefa,'UEFA Cup',false));
    $plans[]=euroScenario('uefa-two-leg-final','raw-euro65',euroInputPatches($euro,$uefa),[$advance],'Round5 two-leg final remains scheduler aggregate logic, not neutral/knockout kernel',$uefaPrep);
    $skip=euroClone($base);$skip['european_competitions']['European Cup']['winner']=65;$skip['european_competitions']["Cup Winners' Cup"]['fixture_indexes']=[];
    $plans[]=euroScenario('winner-empty-incomplete-skip','raw-custom0',euroInputPatches($base,$skip),[$advance],'Already-winner, empty, unplayed-home skip');
    $holders=euroClone($euro);$holders['european_competitions']['European Cup']['winner']=65;$holders['european_competitions']["Cup Winners' Cup"]['winner']=65;$holders['european_competitions']['UEFA Cup']['winner']='66';$holders['cups']['FA Cup']['winner']=65;$holders['cups']['League Cup']['winner']=0;
    $plans[]=euroScenario('prepare-holders-next-season','raw-euro65',euroInputPatches($euro,$holders),[$prepare],'Typed holders, duplicate avoidance, domestic fallback, order preserved');
    return $plans;
}
/** Observe actual recorded transitions; these counters never compute or alter an outcome. */
function euroObserveTies(array $before,array $after):array {
    $counts=['aggregate_team_a'=>0,'aggregate_team_b'=>0,'away-goals_team_a'=>0,'away-goals_team_b'=>0];$types=[];
    foreach(($before['european_competitions']??[])as$name=>$state){
        $later=$after['european_competitions'][$name]??[];$resolved=$later['ties']??[];
        foreach(($later['completed_stages']??[])as$stage){if(($stage['fixture_indexes']??null)===($state['fixture_indexes']??null)){array_push($resolved,...($stage['ties']??[]));}}
        foreach(($state['ties']??[])as$tie){
            if(($tie['winner_club_key']??null)!==null){continue;}
            $row=array_find($resolved,fn(array$r):bool=>($r['tie_key']??null)===$tie['tie_key']&&($r['winner_club_key']??null)!==null);if($row===null){continue;}
            $why=$row['resolved_by'];$winner=$row['winner_club_key'];
            if(in_array($why,['aggregate','away-goals'],true)){$side=$winner===$tie['team_a']?'team_a':($winner===$tie['team_b']?'team_b':null);if($side===null){throw new RuntimeException('Source resolved tie winner outside its participants.');}$counts[$why.'_'.$side]++;}
            elseif($why==='penalties'){$kind=get_debug_type($before['fixtures'][$tie['second_leg_fixture_index']]['winner_club_key']??null);$types[$kind]=($types[$kind]??0)+1;}
        }
    }
    return ['resolutions'=>$counts,'penalties_input_types'=>$types];
}
function euroCapture(string $root,string $worldFile,string $output,bool $verify):array {
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64bit PHP512M.');}$repo=dirname(__DIR__,3);euroFence($repo,$root);if(hash_file('sha256',$worldFile)!==EURO_WORLD_SHA){throw new RuntimeException('Accepted WorldB input changed.');}
    $backend=$root.'/web/backend';$captureSourceSha=hash_file('sha256',__FILE__);$dependencyPins=[];foreach(['composer.lock','vendor/autoload.php','vendor/composer/installed.json','vendor/composer/installed.php','vendor/composer/autoload_real.php','vendor/composer/autoload_static.php','vendor/composer/autoload_classmap.php','vendor/composer/autoload_psr4.php']as$path){$dependencyPins['web/backend/'.$path]=hash_file('sha256',$backend.'/'.$path);}$lock=json_decode(file_get_contents($backend.'/composer.lock'),true,flags:JSON_THROW_ON_ERROR);$installed=json_decode(file_get_contents($backend.'/vendor/composer/installed.json'),true,flags:JSON_THROW_ON_ERROR)['packages'];$locked=array_column([...$lock['packages'],...$lock['packages-dev']],null,'name');$packages=[];
    foreach($installed as$p){$want=$locked[$p['name']]??null;if(!is_array($want)||$p['version']!==$want['version']||($p['source']['reference']??null)!==($want['source']['reference']??null)||($p['dist']['reference']??null)!==($want['dist']['reference']??null)){throw new RuntimeException('Physical Composer lock/reference mismatch.');}$path=realpath($backend.'/vendor/composer/'.$p['install-path']);if(!is_string($path)||!str_starts_with($path,$backend.'/vendor/')){throw new RuntimeException('Physical package outside immutable root.');}$packages[$p['name']]=['version'=>$p['version'],'source_reference'=>$p['source']['reference']??null,'dist_reference'=>$p['dist']['reference']??null];}if(count($packages)!==120||count($locked)!==120){throw new RuntimeException('Expected physical120 packages.');}
    require $backend.'/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');$codec=new App\Infrastructure\Persistence\SnapshotCodec;$scheduler=new App\Domain\Football\EuropeanCompetitionScheduler;$factory=json_decode(file_get_contents($worldFile),true,flags:JSON_THROW_ON_ERROR);$contexts=[];
    foreach([0=>'custom0',5=>'euro65']as$i=>$id){$row=$factory['cases'][$i];$world=$row['expected_world'];if(euroHash($world,$codec)!==$row['canonical_sha256']){throw new RuntimeException('Actual world context hash mismatch.');}$contexts['raw-'.$id]=['id'=>'raw-'.$id,'factory_input'=>$row['input'],'boundary'=>'Actual raw WorldB/factory insertion order, no persistence boundary','world'=>$world,'competition_order'=>euroOrder($world),'canonical_sha256'=>euroHash($world,$codec),'serialized_input_sha256'=>hash('sha256',json_encode($world,EURO_JSON))];[$reopened,$metadata]=euroReopen($world,$codec);$contexts['reopened-'.$id]=['id'=>'reopened-'.$id,'factory_input'=>$row['input'],'boundary'=>$metadata,'world'=>$reopened,'competition_order'=>euroOrder($reopened),'canonical_sha256'=>euroHash($reopened,$codec),'serialized_input_sha256'=>hash('sha256',json_encode($reopened,EURO_JSON))];} $inputOracle=$factory['oracle'];unset($factory,$row,$world,$reopened);
    $plans=euroPlans($contexts,$scheduler,$codec);$candidate=tempnam(dirname($output),'.european015-');if($candidate===false){throw new RuntimeException('Cannot allocate atomic output.');}$stream=fopen($candidate,'wb');if(!is_resource($stream)){throw new RuntimeException('Cannot open candidate.');}$write=function(mixed$v)use($stream):void{$bytes=json_encode($v,EURO_JSON);if(fwrite($stream,$bytes)!==strlen($bytes)){throw new RuntimeException('Short oracle write.');}};$metrics=[];$pair=[];$steps=0;$coverage=['resolutions'=>['aggregate_team_a'=>0,'aggregate_team_b'=>0,'away-goals_team_a'=>0,'away-goals_team_b'=>0],'penalties_input_types'=>[]];
    try{fwrite($stream,'{"schema_version":1,"contexts":');$write(array_values($contexts));fwrite($stream,',"cases":[');
        foreach($plans as$ordinal=>$plan){$world=euroClone($contexts[$plan['context_id']]['world']);euroPatch($world,$plan['declared_patches']);$row=$plan;unset($row['operations']);$input=$world;$row['input_world_sha256']=euroHash($world,$codec);$row['input_serialized_sha256']=hash('sha256',json_encode($world,EURO_JSON));$row['input_competition_order']=euroOrder($world);$row['steps']=[];
            foreach($plan['operations']as$op){$patches=$op['declared_patches']??[];euroPatch($world,$patches);$before=euroHash($world,$codec);$beforeWorld=$world;$order=euroOrder($world);$codecMetadata=null;
                if($op['operation']==='codec_reopen'){[$world,$codecMetadata]=euroReopen($world,$codec);$returned=null;}else{$returned=$scheduler->{$op['operation']}($world);}
                $observed=euroObserveTies($beforeWorld,$world);foreach($observed as$family=>$values){foreach($values as$key=>$count){$coverage[$family][$key]=($coverage[$family][$key]??0)+$count;}}unset($beforeWorld);
                $floats=euroFloats($world,$codec);$row['steps'][]=['operation'=>$op['operation'],'declared_patches'=>$patches,'before_world_sha256'=>$before,'competition_order_before'=>$order,'expected_return'=>$returned,'expected_world'=>$world,'world_sha256'=>euroHash($world,$codec),'expected_competition_order'=>euroOrder($world),'codec_boundary'=>$codecMetadata,'observed_tie_transitions'=>$observed,'float_paths'=>$floats,'float_count'=>count($floats)];$steps++;
            }
            $width=strlen(json_encode(['input_world'=>$input,...$row],EURO_JSON));if($width>16777216){throw new RuntimeException('Complete reconstructed case exceeds existing16MiB; no publish/trimming/cap raise.');}if($ordinal>0){fwrite($stream,',');}$write($row);$metrics[]=['id'=>$row['id'],'steps'=>count($row['steps']),'complete_case_bytes'=>$width,'input_order'=>$row['input_competition_order'],'final_order'=>euroOrder($world)];
            if(str_starts_with($row['id'],'paired-')){$pair[$row['id']]=['pre'=>$row['input_world_sha256'],'post'=>euroHash($world,$codec),'order'=>$row['input_competition_order']];}unset($input,$row,$world);gc_collect_cycles();if(ftell($stream)>EURO_MAX_FILE){throw new RuntimeException('Complete artifact exceeds100MB; stop for data-only partition review.');}
        }
        if($pair['paired-raw-completed']['pre']!==$pair['paired-reopened-completed']['pre']||$pair['paired-raw-completed']['order']===$pair['paired-reopened-completed']['order']||$pair['paired-raw-completed']['post']===$pair['paired-reopened-completed']['post']){throw new RuntimeException('Source order distinction vacuous or inputs differ.');}
        foreach($coverage['resolutions']as$key=>$count){if($count<1){throw new RuntimeException('Declared actual positive tie branch unobserved: '.$key);}}foreach(['int','null','string','bool']as$type){if(($coverage['penalties_input_types'][$type]??0)<1){throw new RuntimeException('Declared winner input type unobserved: '.$type);}}
        fwrite($stream,'],"qualification_reads":');$reads=[];
        foreach(['raw-custom0','reopened-euro65']as$id){foreach([null,0,3]as$season){$world=euroClone($contexts[$id]['world']);$before=euroHash($world,$codec);$value=$scheduler->qualificationFields($world,$season);if(euroHash($world,$codec)!==$before){throw new RuntimeException('Qualification read mutated world.');}$reads[]=['context_id'=>$id,'declared_patches'=>[],'season'=>$season,'input_world_sha256'=>$before,'expected'=>$value,'expected_error'=>null];}}
        $short=euroClone($contexts['raw-custom0']['world']);$short['clubs']=array_values(array_filter($short['clubs'],fn(array$c):bool=>$c['division']!=='European non-league'));$error=null;try{$scheduler->qualificationFields($short);}catch(DomainException$e){$error=$e::class;}if($error!==DomainException::class){throw new RuntimeException('Declared insufficient-pool source rejection missing.');}$reads[]=['context_id'=>'raw-custom0','declared_patches'=>[euroSet(['clubs'],$short['clubs'])],'season'=>null,'input_world_sha256'=>euroHash($short,$codec),'expected'=>null,'expected_error'=>$error];$write($reads);
        fwrite($stream,',"fixture_reads":');$fixtureReads=[];$w=$contexts['raw-custom0']['world'];$indices=$w['european_competitions']['European Cup']['fixture_indexes'];$first=$indices[0];$second=$indices[1];
        foreach(['European Cup',"Cup Winners' Cup",'UEFA Cup','FA Cup','Unknown',null,1,true]as$name){$fixture=['competition'=>$name];$fixtureReads[]=['kind'=>'predicate','fixture'=>$fixture,'expected'=>$scheduler->isEuropeanFixture($fixture)];}
        foreach(['unplayed','played','zero-home','null-away','string-leg','missing-key','missing-first','duplicate-first','duplicate-null-first']as$kind){$world=euroClone($w);$fixture=$world['fixtures'][$second];$patches=[];if(in_array($kind,['played','zero-home','null-away'],true)){$patches=[euroSet(['fixtures',$first,'home_goals'],$kind==='zero-home'?0:2),euroSet(['fixtures',$first,'away_goals'],$kind==='null-away'?null:1)];}elseif(in_array($kind,['duplicate-first','duplicate-null-first'],true)){$earliest=$world['fixtures'][$first];$earliest['home_goals']=$kind==='duplicate-null-first'?null:7;$earliest['away_goals']=3;$patches=[euroSet(['fixtures',$first,'home_goals'],2),euroSet(['fixtures',$first,'away_goals'],1),euroSet(['fixtures',0],$earliest)];}elseif($kind==='string-leg'){$fixture['leg']='2';}elseif($kind==='missing-key'){unset($fixture['european_tie_key']);}elseif($kind==='missing-first'){$fixture['european_tie_key']='absent-tie';}euroPatch($world,$patches);$before=euroHash($world,$codec);$value=$scheduler->decidingLegContext($world,$fixture);if(euroHash($world,$codec)!==$before){throw new RuntimeException('Context read mutated world.');}$fixtureReads[]=['kind'=>'deciding-context','id'=>$kind,'context_id'=>'raw-custom0','declared_patches'=>$patches,'fixture'=>$fixture,'input_world_sha256'=>$before,'expected'=>$value];}$write($fixtureReads);
        fwrite($stream,',"tie_states":');$ties=[];foreach([[0,0],[1,0],[0,1],[2,1]]as[$fh,$fa]){foreach([[0,0],[1,0],[0,1],[1,1],[2,1]]as[$sh,$sa]){$first=['first_leg_home'=>$fh,'first_leg_away'=>$fa];$ties[]=['first_leg'=>$first,'second_leg_home'=>$sh,'second_leg_away'=>$sa,'expected'=>App\Domain\Football\TwoLegTie::state($first,$sh,$sa)];}}$write($ties);
        $source=EURO_SOURCE;foreach(get_declared_classes()as$class){if(!str_starts_with($class,'App\\')){continue;}$path=realpath((new ReflectionClass($class))->getFileName());if(!is_string($path)||!str_starts_with($path,$backend.'/app/')){throw new RuntimeException('Source class outside immutable root.');}$source[substr($path,strlen($root)+1)]=hash_file('sha256',$path);}ksort($source);ksort($packages);euroFence($repo,$root);foreach($dependencyPins as$path=>$sha){if(hash_file('sha256',$root.'/'.$path)!==$sha){throw new RuntimeException('Actual dependency metadata changed during capture.');}}if(hash_file('sha256',__FILE__)!==$captureSourceSha||hash_file('sha256',$worldFile)!==EURO_WORLD_SHA){throw new RuntimeException('Capture producer/input changed during execution.');}$oracle=['php_revision'=>EURO_REVISION,'source_pins'=>$source,'capture_tool_sha256'=>$captureSourceSha,'dependency_pins'=>$dependencyPins,'accepted_world_sha256'=>EURO_WORLD_SHA,'accepted_world_oracle'=>$inputOracle,'composer_lock_sha256'=>hash_file('sha256',$backend.'/composer.lock'),'autoload_sha256'=>hash_file('sha256',$backend.'/vendor/autoload.php'),'installed_json_sha256'=>hash_file('sha256',$backend.'/vendor/composer/installed.json'),'packages'=>$packages,'protected_pins'=>EURO_PROTECTED,'ordering_addendum'=>'fda20f0816c6a07ccebf9cd347cafb7c67d8fcf886cd6c24ba32b3c380adb7f0','ordering_pair'=>$pair,'observed_tie_coverage'=>$coverage,'boundary'=>'Pure actual EuropeanScheduler/TwoLegTie only; explicit raw source order versus ACTUAL codec-reopened order; no DB/Application/account/network/simulation/selected activation'];fwrite($stream,',"oracle":');$write($oracle);fwrite($stream,"}\n");fflush($stream);fclose($stream);$stream=null;$size=filesize($candidate);if($size>EURO_MAX_FILE){throw new RuntimeException('Final complete artifact exceeds100MB; no publication.');}$sha=hash_file('sha256',$candidate);if($verify){if(!is_file($output)||hash_file('sha256',$output)!==$sha){throw new RuntimeException('Oracle mismatch; original unchanged.');}}elseif(!rename($candidate,$output)){throw new RuntimeException('Cannot publish complete oracle.');}return ['result'=>$verify?'verified':'captured','sha256'=>$sha,'bytes'=>$size,'cases'=>$metrics,'steps'=>$steps,'qualification_reads'=>count($reads),'fixture_reads'=>count($fixtureReads),'tie_states'=>count($ties),'observed_tie_coverage'=>$coverage,'source_pins'=>count($source),'peak_memory_bytes'=>memory_get_peak_usage(true)];
    }finally{if(is_resource($stream)){fclose($stream);}if(is_file($candidate)){unlink($candidate);}}
}

const EURO_PROTECTED = [
    'app/apple/FOCUS011-CORRECTION.md'=>'7104e0a4a24842a1b4a5867dfa24b16eb3a556bd7e734c1add330e21fe24ba30',
    'app/apple/FOCUS011-INSPECTION.md'=>'ef2d4800a84801ce71a3e1e5d3fceabf593a43be6a35d94fafd3e051a6651902',
    'app/apple/LocalCompetitiveRecord013/CompetitiveRecordTests.swift'=>'8a2fb3fe5fea2bf6ee78df53f8d1a5bf0990c83c8fdf54ff44462fc90b9df660',
    'app/apple/LocalCompetitiveRecord013/LocalCompetitiveRecord.swift'=>'913c1f01af207eba4a69b851e6661f459046b831f6229e0880eb46d2f1f641d0',
    'app/apple/LocalCompetitiveRecord013/LocalCompetitiveRecordSupport.swift'=>'722ea1b88620aff6a920aa5faf07eece6fb5f4d9faa8211a74f6e36325169b86',
    'app/apple/LocalCompetitiveRecord013/README.md'=>'e0d7cce4d08143fd49f1245ed7392e3d8d528ea3dd107a80addf677ad029d7ed',
    'app/apple/LocalCompetitiveRecord013/capture-competitive-record.php'=>'2666b037e9cee53bd0644e25c8e84125a55e47a5c7ec1fec27755e36028195ee',
    'app/apple/LocalCompetitiveRecord013/competitive-record-oracle.json'=>'1d0a88feec1e14347be4a76bce83f084ee43a3e81daad935e3462a0345a5e111',
    'app/apple/LocalController/LocalActionPlan.swift'=>'525eca40f34755aa9d44931a381e29efca23f6289922379fb55c3a6ad4d83be8',
    'app/apple/LocalController/LocalContinuationRules.swift'=>'c38fb747b5538de57b1e39b2153c4bc1fbe83f138bcf9a1ca8bdb17fa98eb76f',
    'app/apple/LocalController/LocalGameController.swift'=>'c00f705fc9ac9eb1ad80d0f9dc0f82829b52e0a28eca63f369fcd927fe0e372a',
    'app/apple/LocalController/LocalSnapshotAssembler.swift'=>'54bf52b1eab37a3a8d48ded98d4ab5423045ab7290a586e48514d827568aae31',
    'app/apple/LocalController/README.md'=>'341b2bcdd6eadc52286bb4cef95a32680bf40ef41ca9e2d7f68e8305810a364c',
    'app/apple/LocalControllerTests/LocalGameControllerTests.swift'=>'23f101a5ff69afdd9a60c05b349de4c6f7bdf38ce5b48274c639eb1ef4b1a22a',
    'app/apple/LocalDomesticCup014/DomesticCupTests.swift'=>'87e6a16e189ff33bfb2122343773c4b97889700e84e4e1df1e423bc3077b9929',
    'app/apple/LocalDomesticCup014/LocalDomesticCupRuntime.swift'=>'88a728edcf061add8f6b9756e65d484c4806d50bba5683c7c0d568d08019071d',
    'app/apple/LocalDomesticCup014/LocalDomesticCupSupport.swift'=>'2986c4068d32b6d37ffa3df228da7c55724f9a679880f262829c3ceb69253c1e',
    'app/apple/LocalDomesticCup014/README.md'=>'a82f5564eee7cabb277e38867deda807592cf4cba1a8388af006904676a0299c',
    'app/apple/LocalDomesticCup014/capture-domestic-cup.php'=>'82dece872f15194308140a8fff102e7257a11e2a9dd5000a03fd8610fb4d4cc4',
    'app/apple/LocalDomesticCup014/domestic-cup-oracle.json'=>'7dcd90984185c5ee7530da774d521333d321468d74a6e549fd06e1510b8447e3',
    'app/apple/LocalGameEngine/AftermathHelpers-README.md'=>'b211297c3880833ec0a9948afcb0654f88989ccff2d769194ddb0bf320da0f07',
    'app/apple/LocalGameEngine/ClubChoices-README.md'=>'f6a6f08b55844a06e447f2b940b495e0b5002d23ae51a421e39051a573a5eb20',
    'app/apple/LocalGameEngine/Compatibility-README.md'=>'b7569bf48f24d584c6996b0971bbcfed0b00545f980411ac0322ecf47df64752',
    'app/apple/LocalGameEngine/Compatibility/LocalClubColours.swift'=>'20ed558f2d3bf0893d0e6572876cf5e35fcb6705ec7d8f0e5c18b9b965d2f360',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityActions.swift'=>'5e27685a939d111cd8928fe3186ec60f3ea67c865abf44ec599e0293e8f569e4',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityMatch.swift'=>'0692511c101d869cd4805f75ecd20acc916df0d97f1713dea4b80447af763a3c',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityPresentation.swift'=>'f0ffb18cb7be92abb18fcbebd347c9292e2c7e46bd7d270c4b151cb560163da7',
    'app/apple/LocalGameEngine/Compatibility/LocalCompatibilityShootout.swift'=>'a00e5cd17a90575e07e27a7ae3b78aba5380d8dce1ac5fb894fc22463264f445',
    'app/apple/LocalGameEngine/FirstFriendly-README.md'=>'66c06be51ed2d7f4a02246e80a5089c621b78d238a37fce5a37895ec976f796a',
    'app/apple/LocalGameEngine/FirstFriendly/LocalFirstFriendly.swift'=>'0945c8315e3a4d0c9a0f0f5341f78d796487b91446cd15d9913a59f26869f458',
    'app/apple/LocalGameEngine/FirstFriendly/LocalMatchReportProjection.swift'=>'5bffc7278947834d977193ef92a04b60488a914319df23ab149bc7c02c6be520',
    'app/apple/LocalGameEngine/FirstFriendly/LocalStadiumPresentation.swift'=>'143e77b86a1c3fbf205ca8095d5d2acc984c5b35e77ca171f66173cfa8bd8e6b',
    'app/apple/LocalGameEngine/FirstFriendly/LocalTimelineProjector.swift'=>'847bcc6c7b42065069e40ef4b790252c09567fedf5bae67a91760b6c9dbba897',
    'app/apple/LocalGameEngine/GameDataBundle.swift'=>'93d2f47bf8b682c4f948bd4804d5e080b2c18fde5e9403cecc77a5a236c8c3b3',
    'app/apple/LocalGameEngine/Living-README.md'=>'45fd556c3f112d7faaec033902602024a91c72dc4865a7655ce7c2725dbcfffa',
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
    'app/apple/LocalGameEngine/LocalStore-README.md'=>'db994793f283e1f2ac91f9bc823b8ac3f601ae41846d1d514c3054271ac1c5a0',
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
    'app/apple/LocalGameEngine/MatchSupport-README.md'=>'dd624d916bdaad890e3ceedc3ed6680438eb98dd62cb1155de56150cf660ccb7',
    'app/apple/LocalGameEngine/Projection/LocalCalendarViews.swift'=>'712f57922d518aa0ae5e6263dc362e92756bf934ac92e4e812e75e5cc4e3dd82',
    'app/apple/LocalGameEngine/Projection/LocalClubRecordViews.swift'=>'0e4f832aa742cac8ee6c412be4d194fd569cf43b577efb24f4175beac0c28c21',
    'app/apple/LocalGameEngine/Projection/LocalEconomyViews.swift'=>'edd24abf5228d36dd1b67c3c58525a8e6756fd2c1b38a3e88f0eb3930833406e',
    'app/apple/LocalGameEngine/Projection/LocalFootballViews.swift'=>'88ef3bce6516227c1125f334f316e19443c5677efc7846c0a906141ebe7768dd',
    'app/apple/LocalGameEngine/Projection/LocalLivingViews.swift'=>'a31150d137b7f9d83aaf52450f6295591e91a22aebf6818841b244ae8e564add',
    'app/apple/LocalGameEngine/Projection/LocalMarketViewRules.swift'=>'8ad575bf9c079a8b6018c041e0e5322263e28895ddf15836ac137e3a4dfff68f',
    'app/apple/LocalGameEngine/Projection/LocalPlayerViews.swift'=>'22af646f288691fb55afbce9b26221ecd080f6aeab792dd0416816e1f5fc2f1a',
    'app/apple/LocalGameEngine/Projection/LocalPublicViews.swift'=>'b1a52942da5615c6ea58171057109c9efc9cfd9882e223c9ad65ec5ccbbe0ba7',
    'app/apple/LocalGameEngine/PublicViews-README.md'=>'6537bf10a24c57f5127bb29a69e320ed29c82fbd6f510813a0e54913b234ee51',
    'app/apple/LocalGameEngine/README.md'=>'166294e92ba0ecf983998e7f2ff7a2343d10675642cf536c3b68129b70c66c0a',
    'app/apple/LocalGameEngine/Resources/countries-manifest.json'=>'02065b6a03eb7364f4d7fc55de0fa473e6f20cd98869c83467f13f5a0b383e68',
    'app/apple/LocalGameEngine/Resources/countries-v1.json'=>'4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2',
    'app/apple/LocalGameEngine/Resources/next-world-v1.json'=>'81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d',
    'app/apple/LocalGameEngine/Resources/resource-manifest.json'=>'31253d9c96963ecc331ca894fff3938b4b81506ba094c29a95f697f158b3019b',
    'app/apple/LocalGameEngine/SeasonSelection-README.md'=>'65865bdc98bd5e4a9a3b168e6e213974cb08e20aad37ebea95ec3e58ae867feb',
    'app/apple/LocalGameEngine/SeededRandom.swift'=>'4476ae9698dd4a1c963397676b1f49a6b81ea852cc06677cbda9ad199b2bd9fc',
    'app/apple/LocalGameEngine/Spatial-README.md'=>'7f4642626d363f52e61053504325bea4fac56404115c0cedbbdf4f1564bcb0fe',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialFrames.swift'=>'f60a488b6158af3f84fdc3b9c39802c7c566479b3bea8856afab55d8f5cc3cfc',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialGoals.swift'=>'86db3257a1d6e2e7ae0f25e8018e740b5fd49793726e7f07c0cabc85208dcd3e',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialMatch.swift'=>'46af674cde59ee0b72da023b460f13a061b67fc296dcbddf8cb223c7119c904e',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialPositioning.swift'=>'1639bc1c00e0241e1052aab0d67128fdfac6d8236b9a6d1ba67a9e77ad70c1bb',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialPossession.swift'=>'ec16bd01b3a4de28e2fecccb8c6029469c817c5303a4817cb4aa1f3ffe05aa42',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialState.swift'=>'ced37a8fe961205342d4795350d1bdc7ad65a6106b289e5b97ba10c4601e423f',
    'app/apple/LocalGameEngine/Spatial/LocalSpatialTimeline.swift'=>'388708fef567f4fde19e4865d3ed27e9916a241d228a9ebad0699e11163d9aa1',
    'app/apple/LocalGameEngine/WeeklyEconomy-README.md'=>'d6a8947d1abd17bb89b2459bac9009810885c105790390041471aad3f81bdf18',
    'app/apple/LocalGameEngine/WorldFactory-README.md'=>'7394a0966d168cf81b809d2eca9b91403c8cc5f8b5607235a182a8bea636f2a9',
    'app/apple/LocalGameEngineTests/AftermathHelperTests.swift'=>'9b425ae6c89c8e8d5624fc7c891b799a188ad24c25592c1897f42495794e2a15',
    'app/apple/LocalGameEngineTests/ClubChoiceTests.swift'=>'d2c0da0182c7878e360e27334bdcc2dc7063514e5b82ec585892afc5e47e3801',
    'app/apple/LocalGameEngineTests/CompatibilityMatchTests.swift'=>'e5ee1574a46d8e8dbd5745ff35c6154ea90e116061215ab5a5946121436f83f5',
    'app/apple/LocalGameEngineTests/CoreTests.swift'=>'dd8991d940ce17654cd49ce4a899131d906b091a3d4c67a012f384b412de3ee6',
    'app/apple/LocalGameEngineTests/FirstFriendlyTests.swift'=>'32cdc0e9851b347617ef853c97d7e67834dd9947143bdc097a6ed6b17c299c6e',
    'app/apple/LocalGameEngineTests/LivingCareerTests.swift'=>'4789fc611493af09b093920c537d5fe694a1accc4e6e5c20e8026ff1a4dca180',
    'app/apple/LocalGameEngineTests/LocalGameStoreTests.swift'=>'63ceec06dd29cdd9123ec1283e3e034756be3d550066b269db1c2141d5f845c0',
    'app/apple/LocalGameEngineTests/MatchSupportTests.swift'=>'234b44d0c6f3492f9ad0eb2c4f90a3144ef793c8e8b5e0ea9be574b5a707d6bb',
    'app/apple/LocalGameEngineTests/PublicProjectionTests.swift'=>'9895c3e340b374b88da37d8fc8bd9755648ab614b838063d625d1242ea57af88',
    'app/apple/LocalGameEngineTests/SeasonSelectionTests.swift'=>'cc38cc9e7822c019cc0c4fc091e432f430523e5c06caf46af1e313d386f73057',
    'app/apple/LocalGameEngineTests/SpatialMatchTests.swift'=>'0724f09dceb5eafdd1d91cffba8c5bcd4dd7e429f710394a9fde1a3141177b38',
    'app/apple/LocalGameEngineTests/WeeklyEconomyBranchTests.swift'=>'4b4ee5be38e5ed108314e81a1e5e8fa8ac7e40371d436fdb4e83f3e9e0c7ade2',
    'app/apple/LocalGameEngineTests/WeeklyEconomyTests.swift'=>'330a907f11169aaa470dd6849a3d59344b32f4a4226e4f2e9e615640bf267302',
    'app/apple/LocalGameEngineTests/WorldFactoryTests.swift'=>'04e941e8cc71ace1164e93a69f432b6fee5c13134487b4df8a5b73b09b22fdbf',
    'app/apple/LocalHost-README.md'=>'f251ccde289f469be4ec5702aab62bfeeae21ea4bb382072fceaa834011f0e1d',
    'app/apple/LocalHostTests/LocalBridgeTests.swift'=>'57af8cd44f34147673d8e62911332c4eec8e54ba35f99224b67761bda65258db',
    'app/apple/LocalHostTests/LocalDevelopmentIdentityTests.swift'=>'5266d1068fa4f28b66902afe7a856512c838583a271af22e46a96a3ef7ed2219',
    'app/apple/LocalHostTests/LocalHostPolicyTests.swift'=>'1f81fcc9af4c8b7c215ae764407a7ba82df325bb85a5ad78053198bec3e94330',
    'app/apple/LocalNextFriendly012/LocalNextFriendly.swift'=>'eb3a4bfedb257f1e84713f2bfc453800a991a5ce95de62153354c20e44fc8981',
    'app/apple/LocalNextFriendly012/NextFriendlyTests.swift'=>'a29af3e0bebb14024f449f01a35ff9a84e3f72b629b38db70e81165014f5667e',
    'app/apple/LocalNextFriendly012/ORACLE-README.md'=>'79f6e954c35418692ae54d8e38d52ade6ffcc4c4fce8102965511218d702f656',
    'app/apple/LocalNextFriendly012/README.md'=>'348c6b96cd6e73cda2b32a526d4a29d3c21fe6c53db5a99aa378b850fc485185',
    'app/apple/LocalNextFriendly012/capture-next-friendly.php'=>'0bc6f97d4dd89cafd6aaa18562c7c30225cae80ae493e2be086aeee06df97b63',
    'app/apple/LocalNextFriendly012/next-friendly-oracle.json'=>'a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1',
    'app/apple/LocalRulesInputs.xcfilelist'=>'74421df0c4035f8bf47018bd7be0980c5b1367c7dcd3d1526b243deeec29986b',
    'app/apple/LocalSQLitePersistence016/LocalSQLiteConnection.swift'=>'1da3a585a2cd9dc05913495abe938b95b43aec265367dbb49f1e10630ca7b003',
    'app/apple/LocalSQLitePersistence016/LocalSQLiteSchema.swift'=>'9f3ad5bb066e024484d393f60ddf69b59a4eb75f906485385b0380e36aedc39d',
    'app/apple/LocalSQLitePersistence016/README.md'=>'72ee57bf3d3c654cdc42108c55f135038ae2bfe57ad3f3c3cdb64f6244499ef7',
    'app/apple/LocalSQLitePersistence016/SQLitePrimitiveTests.swift'=>'534db5d05b4c960cf97fcca4e54b3c21e8a3cb9a9d18b105d174c4bfb27f13b7',
    'app/apple/LocalSQLitePersistence016/SQLiteProtectionProbe.swift'=>'9477a6606f3304debb72c1a43009f3d133e49a3f528e9b725701562723e0ce85',
    'app/apple/NativeAppleAuth/AppleAuthCoordinator.swift'=>'f91b2f291020b15e74c946aab95b22ac3045ecd38cd90e7219b0bcb53381792a',
    'app/apple/NativeAppleAuth/AppleAuthModels.swift'=>'4f515bb43ea98a73c23b9d6d15ee01104f21cff5b739523a1b8d5a04f41afe43',
    'app/apple/NativeAppleAuth/AppleAuthWire.swift'=>'85ffc96bcd3a65574f001b838ef49ad6d6d06e94dc96afa2f8f90ed7683e2d7d',
    'app/apple/NativeAppleAuth/README.md'=>'c4cc64b55cb9ab3051af61f3a5d0043c25b8499c5d02527852a32c284b527d94',
    'app/apple/NativeAppleAuth/TRANSPORT014.md'=>'2322d335214b532d093c5341266c83783d9336c73ffdf5dda3c9c0bfc4ad9775',
    'app/apple/NativeAppleAuthTests/AppleAuthTests.swift'=>'ef2cd57252e845e9889a07c38f61bdc4f1d20cf8b39eed004738405001271625',
    'app/apple/NativeAppleAuthTests/AppleTransportTests.swift'=>'a7da426dcdff909f5af3d7ac1c475c0d18f63502c154770ae8f7d304788d28bf',
    'app/apple/NativeAppleAuthTests/nonce-vectors.json'=>'7ab34ea792e9ab2f379c4edae72bfded523412e9287415af42c7252dec6d32f3',
    'app/apple/NativeAppleFixture/FixtureRSASigner.swift'=>'331e8abd0f4716fd04013aa094518383a7404abec74496843ed2d6ce69a7a0b7',
    'app/apple/NativeAppleFixture/README.md'=>'99d21e75c74be2c241b5093b668bb1aa00388ddc26c0249295fa34daa8680e91',
    'app/apple/NativeAppleFixtureTests/FixtureSignerTests.swift'=>'1b8735d6b029c136d8eb183629c52e295658cba2473295637a5fb2d7048f77a1',
    'app/apple/NativeAppleSession/AppleReadiness.swift'=>'950bd1a91685ac3038c42464e32ece9b0d567c7dca703d3cd601c76715a4ccf1',
    'app/apple/NativeAppleSession/AppleSessionDriver.swift'=>'2fd53c258acc0b5ca4c3c346df377dbabca8265f4d7c123abb3efd8e93ee8d1c',
    'app/apple/NativeAppleSession/README.md'=>'d5ee98fb2ed8c536225c708f53afebb566a349a183f32294d4b3792a35ef867b',
    'app/apple/NativeAppleSessionTests/AppleSessionTests.swift'=>'bbce01e0c93e2e3d134630594767c9a97f4d9dd263e91f0605e4e8d549018e50',
    'app/apple/NativeAppleWireTests/FOURTH_FRIENDLY_HTTP.md'=>'ae45d34b3790f023905c74b47ae689021e65002c31358f933a710ce378862f5d',
    'app/apple/NativeAppleWireTests/OFFER_REVIEW_HTTP.md'=>'5afd3fecb48e97fe30493da10f022c6560c98157bffc3ece74c1a845b3cc7386',
    'app/apple/NativeAppleWireTests/README.md'=>'1a1a4fca518c55f69d55b19500931817e8d27cdcd73758864165cc8447337c4e',
    'app/apple/NativeAppleWireTests/SignedAppleWireProbe.swift'=>'b63b5c77455b941ee6bd8d787e442d527227c21de4a791235bcf64992cea9d07',
    'app/apple/NativeAppleWireTests/THIRD_FRIENDLY_HTTP.md'=>'cfa757528f0684e0afe82a090879f0a2750ad09f9f94d555b7b7cabfe94b7823',
    'app/apple/NativeAppleWireTests/third-friendly-http-evidence.json'=>'306f5edf36cd0233b69c46aae2402c21dc8ed879498b24b4a4785571c88eb3f1',
    'app/apple/NativeAppleWireTests/third-native-wire-evidence.json'=>'934c63f00aea0f47c36d570ec3f55951d99c12762838624a4073a59b924c1561',
    'app/apple/NativeCareerCycleIntegrationTests/CycleIntegrationTests.swift'=>'0c1e2f1109b0e34fdaf5fda8d2549451be13689fecfc71765cb1cfe105bfe0c1',
    'app/apple/NativeCareerCycleIntegrationTests/README.md'=>'557c7f2d59b6bf47017ab411eb02d431aa8b8c19e6cc87d3180c0d26e560d034',
    'app/apple/NativeCareerCycleIntegrationTests/actual-second-friendly-public.json'=>'1adc69c2b951fc73099b128a0b4caf1de0d1440656343a56504f09b7a5df533a',
    'app/apple/NativeCareerCycleTests/CycleTests.swift'=>'47826c67a5ec1b10e1e4048c689392e61a8d0cfedd00f400e901e71d6a15f765',
    'app/apple/NativeCareerCycleTests/README.md'=>'1670a1bc9406c1eda669d0a52db2e76ce742644045c090e180d26d67d1b75765',
    'app/apple/NativeCareerLoadBridge/LoadBridgeTypes.swift'=>'63d3a500d901384e56ca6b959120a4de12eccda07fdcdece7f6e63d0ed06692e',
    'app/apple/NativeCareerLoadBridge/NativeCareerLoadController.swift'=>'7b73cdda0a9abb1f89c85babba23ffe7309f13c9d41f040aceb4f4f239e0ecc0',
    'app/apple/NativeCareerLoadBridge/README.md'=>'cfd7223f51fa249e4a3c13aa6467ea29a3e64576d6b646dd814d28d26e99fef0',
    'app/apple/NativeCareerLoadBridge/UX017.md'=>'a23d262e2882a839b8527d3daff166ccb4a5f1bb7e9a8b0c1744e8d1ff749608',
    'app/apple/NativeCareerLoadBridgeTests/LoadBridgeTests.swift'=>'cc2e6b824be8e187dd73e2349a467600a65d475f4e5d96c8a3b7d3465f95d7b2',
    'app/apple/NativeClubDecisions/DecisionIntent.swift'=>'76bddfd6c98084d722f2a904eaeb49a32201ca6b900cec3f3448bd32c76ef18e',
    'app/apple/NativeClubDecisions/DecisionJournal.swift'=>'bb2f1e336c0f1c6bc1aa55d5d6d7cee72dc10c002cf581e2c449d5be58e0f424',
    'app/apple/NativeClubDecisions/DecisionReceipt.swift'=>'5417b8c927e14c40eb9c9e1c435c52e0f77c29c1749e58ba2ebb10160ea7b5e6',
    'app/apple/NativeClubDecisions/README.md'=>'652d0d58622d68da87738c432946beb3557b4be67ec35e72befbbc9d9de985bf',
    'app/apple/NativeClubDecisionsTests/DecisionTests.swift'=>'40ab7e1aac26e73b35e40f980d26ec76fcdf74d185812f0cba65ce5fc6a3211e',
    'app/apple/NativeClubDecisionsTests/club-decision-intent-vectors.json'=>'3988cc2138a86f2b9d2fa2875bb9361eba736040d9b7c05cddcad1a77b133c5e',
    'app/apple/NativeCommandAdmission/NativeCommandAdmission.swift'=>'749edb7b39d46a13ffec0f390fa7e08c82cc9d86b6f4595fc7c14ddbe28ad05b',
    'app/apple/NativeCommandAdmissionTests/AdmissionTests.swift'=>'0428d8f88bfa7050d21477f7df94759b50e92c6a56819dd2367c805ac124fb8d',
    'app/apple/NativeDecisionBridge/DecisionBridgeTypes.swift'=>'f839595086885d26c38c2fe36d5a2c6d5316278fe36caf1b85cb215f96a659f2',
    'app/apple/NativeDecisionBridge/NativeDecisionController.swift'=>'fee3d863dfc306c4b34abe10e0d3cde20923b3867ce5038f1997f01b71dfd4b4',
    'app/apple/NativeDecisionBridge/NativeDecisionPort.swift'=>'9f1630640700394c7a364abde5544937950b12f823b7a480e996aeeba4f5b005',
    'app/apple/NativeDecisionBridge/README.md'=>'a735e8c756b867fc65b9a69a8bb7648022ffa3fae0b096d05a073385191be0ce',
    'app/apple/NativeDecisionBridgeTests/DecisionBridgeTests.swift'=>'281d4daa1ef8613e8875bc9c08261286edf51a8fedf8e6d4d8d6e00cae7f166f',
    'app/apple/NativeDecisionBridgeTests/fix-j02-public.json'=>'7ca2c37e6ba66ace52b673365b48a7cac85f11ec7f85158e4ea6d978811604e1',
    'app/apple/NativeFirstFriendly/MatchIntent.swift'=>'30c2e5e8427f6d59652d3f5d229d3d0654c8e4746b0304fbabb37651e81d31ae',
    'app/apple/NativeFirstFriendly/MatchJournal.swift'=>'28a14979e4d81520b5ae1a56d04b61b3c12db51d620374075ee7d83b3ae668ef',
    'app/apple/NativeFirstFriendly/MatchReceipt.swift'=>'f736612e0da4750c3ff576436efa86a7dd9a90b77c76c528cfb99351c116c48e',
    'app/apple/NativeFirstFriendly/README.md'=>'1357a70fe02dafdcdd2b36be1cc7343a09b88dcea6677f0ae412bd629bec70e4',
    'app/apple/NativeFirstFriendlyBridge/MatchBridgeTypes.swift'=>'4c76c13132d9374ff5590c020fe51d2a2359caf258d92112218e423c66bef242',
    'app/apple/NativeFirstFriendlyBridge/MatchPresentation.swift'=>'8550208058f485f5e6855e2ae04096347840b386e51b1a5b100ae6590d9a8708',
    'app/apple/NativeFirstFriendlyBridge/NativeFirstFriendlyController.swift'=>'7580a2c67f1db7301ea7cf0837f74c0328ac91fe079cda511b3befdca5430941',
    'app/apple/NativeFirstFriendlyBridge/NativeFirstFriendlyPort.swift'=>'454b4d20d6158ee83c4ca7f65aaa4321b4a0687b3fdbfdb7e0af6ec63176807b',
    'app/apple/NativeFirstFriendlyBridge/NativeNextFriendlyPreflight.swift'=>'ec32709d488c1d3052ef4c5b99a830909669da1d22a648cddf10bfd11c593fa5',
    'app/apple/NativeFirstFriendlyBridge/README.md'=>'75d792cf59fb38d0f4940fc51d555b9d9679e450c727d33e6f511328b51ed15b',
    'app/apple/NativeFirstFriendlyBridgeTests/MatchBridgeTests.swift'=>'d6501754cc4f77979a801295b4e766e4b33d06c83586de973630cff505a59614',
    'app/apple/NativeFirstFriendlyTests/MatchTests.swift'=>'2ffeb1b4fbbb568dfb3e6d1f8bdd10e8ad249b62e06c28688a8c619b5c42a095',
    'app/apple/NativeFirstFriendlyTests/match-intent-vectors.json'=>'e5d3069950c131f2ff87cdb1c4422c88d58ca0ad644a7857e95aa303113502e5',
    'app/apple/NativeFirstFriendlyTests/match-report-identity-vectors.json'=>'a75fb530e04cdf33274b6e0094fe527448d93f9924cf56dd1d8e784093acf05c',
    'app/apple/NativeFourthFriendlyTests/FourthFriendlyActualTests.swift'=>'2cc93dd306c4974a99804645f8cf3db8f5419074e18b8ec94d32456896cee659',
    'app/apple/NativeFourthFriendlyTests/FourthFriendlyTests.swift'=>'eef72abba740eb3ed8efdee46bef588c8c40f2c512bb14bb02f70d0526f33cab',
    'app/apple/NativeFourthFriendlyTests/README.md'=>'32ccd18a5b219949158339af8dfa13f6919ceb2a75dd538eb2b4027cb321ecfb',
    'app/apple/NativeFourthFriendlyTests/actual-fourth-public.json'=>'ca44258120a971ebb1402f686672d398afda493b18aacfa2d40a9244b533cff2',
    'app/apple/NativeFourthFriendlyTests/extract_actual_fourth.py'=>'0fcefe4a9a8116ae1dce771395936014cb06ba25539de29f6b3e9335e599c1a5',
    'app/apple/NativeFourthFriendlyTests/fourth-intent-vectors.json'=>'48dacb4d200c1ea9417b3b92338b1c2ae9161a78499b062218b8daee74becfb3',
    'app/apple/NativeJournal/AtomicJournalFile.swift'=>'8d035c90a9f8068f17a73ba00204983581ac58f0626a64309cecc5b339daebb0',
    'app/apple/NativeJournal/LoadIntent.swift'=>'028e75ec8f118bdbb90befcae6fdd62acb5a05ebac3b068dfa11a5100c360c68',
    'app/apple/NativeJournal/LoadJournal.swift'=>'c28be95803cdfd943548fefa46177a77db94a3ed2948cd14739b3799aef14a6d',
    'app/apple/NativeJournal/LoadReceipt.swift'=>'41c3ed00c6821807b3995d057351652ac103414947c645445a73a599ac731aa1',
    'app/apple/NativeJournal/README.md'=>'aa08ef647a5223533cd17f2800aea029ae5369320253cce8d92e214f9178e754',
    'app/apple/NativeJournalTests/JournalTests.swift'=>'085bf0bb6db1f864c4a6a4fa84ba2d828d7b79d7288e845de18a3675867b0bd6',
    'app/apple/NativeJournalTests/load-intent-vectors.json'=>'bda4b4ce83ae7f5a629dfa6c5ab77f4ff20f3b0af8d006411da4847967bd39e0',
    'app/apple/NativeJourneyContinuation/NativeCareerCycle.swift'=>'527483fbf429b6b7c83e2d1d1c4599cc6c459a41f8e6acab2aa32f82af1e4908',
    'app/apple/NativeJourneyContinuation/NativeDecisionContinuation.swift'=>'1fe0bfdb418a9d89390a0ade64040f0c1334fa71f4209f9f8b04c4aea8872a5d',
    'app/apple/NativeJourneyContinuation/NativeJourneyContinuation.swift'=>'b15c719e91796cb5815ca24a9146345f2c80b8aac20b0f565b0558f250042622',
    'app/apple/NativeJourneyContinuation/NativeOfferReviewContinuation.swift'=>'380e6f33191ac01740e0b9ed512429dd27730a3900034cc8f8ad8114e6cdb3c5',
    'app/apple/NativeJourneyContinuation/NativeWeeklyContinuation.swift'=>'1542c76d6adb69605e70f1c8f4f78ccb40c96a0c785462ab0275e7ef40c59f26',
    'app/apple/NativeJourneyContinuation/README.md'=>'df0960daff681254dd7a8e37b77c1bf4095509e52a8c507d98ee40cec414ae65',
    'app/apple/NativeJourneyContinuationTests/JourneyTests.swift'=>'c2f851fcdffce7c37b58b0a0d302fb78286bc4256b47a40cffe25239fdcd380c',
    'app/apple/NativeLoadFlow/LoadFlow.swift'=>'9407337a388ee9c32aff51e310d11f5a1b9f5a1544f886bd64497e1fc07b108c',
    'app/apple/NativeLoadFlow/README.md'=>'09d923c1a4b8be259e6ded73bdc214fb6d666fcf7423273c8719014b9729107f',
    'app/apple/NativeLoadFlowTests/LoadFlowTests.swift'=>'eb5251e2497c97f188bf970522c57fe680c86148ecb7db6f1782c657d3852e8c',
    'app/apple/NativeLoadPort/NativeCareerLoadPort.swift'=>'75dd07885cbab590017fb8c51aa815241dcbce03dc40fcbabe03caa582b5c1f6',
    'app/apple/NativeLoadPort/README.md'=>'339d6969f820e971ad2665654f2988d156c9621b01492353d25611018bbf9f4c',
    'app/apple/NativeLoadPortTests/LivePortProbe.swift'=>'387c346c5fc34d42b34da845b1013728f689dd4b89aca55b2a47f4fdfe39c543',
    'app/apple/NativeLoadPortTests/PortTests.swift'=>'a2510a9ac1559736b90276ac700c1e5a8dd4447054d5e75b52dfb93903f4139b',
    'app/apple/NativeLoadPortTests/WIRE010.md'=>'87e82fddc529549fc5c703b64f62869ffda66dd15ea0d43c17884b4b1b11f1e6',
    'app/apple/NativeOfferReview/OfferReviewIntent.swift'=>'3fbfbb0da586b1404e95e8976dc911060487d5f09a0f84879f5d240a2f0252c1',
    'app/apple/NativeOfferReview/OfferReviewJournal.swift'=>'e75c3be6b3f282b19248e222bac00b335a2645efdd88564ed42376ed6ac60915',
    'app/apple/NativeOfferReview/OfferReviewReceipt.swift'=>'b803920d746c2caa8799fbb7273f49f159dae3a43e1e1c3391d1df87314c87ff',
    'app/apple/NativeOfferReview/README.md'=>'d3defdc96b979b7d9b18f18045292c46eff0abaa6dda24b548c074553a117806',
    'app/apple/NativeOfferReviewBridge/NativeOfferReviewBatch.swift'=>'e41136e2a4dc189e762ad5ecb932072934802b8f56277eaabcd22ffd5a5562ce',
    'app/apple/NativeOfferReviewBridge/NativeOfferReviewController.swift'=>'384c7b739d03729f293d61b05f0170e30978b78d9d17dfe7817e993e45e4f07e',
    'app/apple/NativeOfferReviewBridge/NativeOfferReviewPort.swift'=>'82495003a89cd5ee4ff87c2f631d408309fb2a01a736b199ab107b9154439e50',
    'app/apple/NativeOfferReviewBridge/OfferReviewBridgeTypes.swift'=>'a07f814eccd8332cc1ac74a40f21d8341b83c8d5fcb2856611896ea9e7f33f9e',
    'app/apple/NativeOfferReviewBridge/README.md'=>'24b3fa6f80ecf15063430ce4cea5a0f899ac73b63b5775f5e684f7ee0d7f9ddb',
    'app/apple/NativeOfferReviewBridgeTests/OfferReviewBridgeTests.swift'=>'7bb994557a0378bbe3327867aea8865af7dd86955090701e2a3840f6bc9dc02a',
    'app/apple/NativeOfferReviewBridgeTests/actual-review-public.json'=>'e3b4e64e02bdb61c58d9b7481d86393628241b67001ceea742138845510d71ea',
    'app/apple/NativeOfferReviewBridgeTests/extract_actual_review.py'=>'34a003bafa032ba5c8e683b876930de15e6e54157e456b4f86fd4659595a3497',
    'app/apple/NativeOfferReviewTests/OfferReviewTests.swift'=>'eb9ee6e3884b3b9ef786301655895d1b836b43119cda67f332649183d18771ce',
    'app/apple/NativeOfferReviewTests/offer-review-intent-vectors.json'=>'7190bedc3cb7e2c70cb6afddf7b6af8ef6b95e35ef3997017d8ad334b8caed1b',
    'app/apple/NativePendingMatchWireTests/PendingMatchWireProbe.swift'=>'0682c11addcea2dbea6dce7a719635e7ca18aa2e681fd46b753b0a37208a66a6',
    'app/apple/NativePendingMatchWireTests/README.md'=>'d83b10c25064debb26a2c752a59033722dbe81f3f1db41789b83d5793e6c2d9f',
    'app/apple/NativeSession/NativeDecisionTarget.swift'=>'f8bd11cbacbb3220e88cb17a4ae737220a2ec32de1b5616c7c81f8db9a8dacfd',
    'app/apple/NativeSession/NativeMatchTarget.swift'=>'67ffb93c5b5ecbb67eea9066519e093c6c8989819850f249cd9ca432733dc705',
    'app/apple/NativeSession/NativeOfferReviewTarget.swift'=>'e92b262c78f9a77903d4c8e181ef4e792eeea0c7370a083a8fdf954c5f357922',
    'app/apple/NativeSession/NativeWeeklyTarget.swift'=>'8bd43dd48291f426f2f4810a0b266139dbf05669f787a60ae63d8f9415bd4337',
    'app/apple/NativeSession/PrivateCookies.swift'=>'49766c1161ac787034673721a46763041a5716c47f0ab3724623a2a5ce0cadca',
    'app/apple/NativeSession/README.md'=>'926757e447fa05ed25faf7977fba6532850c1c523794e3f726b962ee63935184',
    'app/apple/NativeSession/ReadBridgeRequest.swift'=>'2c7417f5b6c7cc4bc3931777843f6a8e76bd2245a0435e1a538284b70b9deb94',
    'app/apple/NativeSession/SessionBroker.swift'=>'c249393fd7fd59961ef1008fa2a9f09d78699a66bc4e21e551e223b40aa7379e',
    'app/apple/NativeSession/SessionHTTP.swift'=>'607354b7493baec6ba17f4832cb4b89e56fc09a061dc4e0b0bc54ff4dc5d36ae',
    'app/apple/NativeSession/SessionPolicy.swift'=>'be4b7d029046be9296f91378341e04bb4d22127768ba2e87cb4b710a5071aa72',
    'app/apple/NativeSession/SessionSecretStore.swift'=>'32199d195fc9957e9e838f5cecde8a4750bb0f16f03595b5c2f191646de7b647',
    'app/apple/NativeSessionTests/CoreTests.swift'=>'e64b2f9efc69398ec9f811aaac8fd69249f28d56de0468762034dd7b32240b77',
    'app/apple/NativeSessionTests/LiveSessionProbe.swift'=>'f159722ccde6c2497bbfd3cdc0ae1a4287e2e231fa90d5348ef92fef343dbe6f',
    'app/apple/NativeThirdFriendlyTests/README.md'=>'fa7de793553d2f827952afc14d66d1b256349627b7a3d458c4b36b5fba43bccf',
    'app/apple/NativeThirdFriendlyTests/ThirdFriendlyActualTests.swift'=>'63eeb0505d2cf3021610c1fd6e6929f2f097276f042c5cb25037cbb6f4537c0c',
    'app/apple/NativeThirdFriendlyTests/ThirdFriendlyTests.swift'=>'83b55630434b2d499b69845ab9d015e0a3b711594c2e699f351e212654876836',
    'app/apple/NativeThirdFriendlyTests/actual-third-public.json'=>'5df454731eae24b7f11419c7b9fe4f4b7c6e6aa0858c9f72fef05cca6b664761',
    'app/apple/NativeThirdFriendlyTests/third-intent-vectors.json'=>'7d6bf5a064fe5aaae1e0c4ad682f78b9fd671eb0b5787f1dba32527ba09ccee8',
    'app/apple/NativeWeeklyAccounts/README.md'=>'ff09cee2dc22718b5958aaa568f9259e4ac6e543e5258b273cba3e459b387e83',
    'app/apple/NativeWeeklyAccounts/WeeklyIntent.swift'=>'04213c99677648b2f9af945d2645c4f78e66a6f7883b65ac2470b4baf908430e',
    'app/apple/NativeWeeklyAccounts/WeeklyJournal.swift'=>'7de07b562a7b157366433ba5b78fbe948b4c6be8abbe637dc7288bfeb3f55385',
    'app/apple/NativeWeeklyAccounts/WeeklyReceipt.swift'=>'782c134cf1e4282d7e0f8bdbbe9fa095bab62ae0042de2cf543e22975746f9f4',
    'app/apple/NativeWeeklyAccountsTests/WeeklyTests.swift'=>'9ecb6ca2e61c3fd16a51c2336a0ce467e103958c28fa1fd8cfa9c81384d4d50c',
    'app/apple/NativeWeeklyAccountsTests/weekly-accounts-intent-vectors.json'=>'b5b67f0defe521ea54c00c629b552615cff50441e1f25ebf6088f14c147a368a',
    'app/apple/NativeWeeklyBridge/NativeWeeklyController.swift'=>'951891c38ca17a5cf92a182c425b9aa2806b4d32fe8f6e487c949d144dd2c4f0',
    'app/apple/NativeWeeklyBridge/NativeWeeklyPort.swift'=>'959178cd1985cc452267f1e750824d7c9885bd1ebb1224f75ae8fed32df08e81',
    'app/apple/NativeWeeklyBridge/README.md'=>'c3404049c7b3e25e645bf83b78b963947d7bf90844afada2f99361c97a4261ac',
    'app/apple/NativeWeeklyBridge/WeeklyBridgeTypes.swift'=>'550c481d004ec62b68ff19b904b905291c02a082bd7fd8a0c979bb5afd796894',
    'app/apple/NativeWeeklyBridgeTests/WeeklyBridgeTests.swift'=>'89e0e823a7ce7c50441a058d17dac6c3e374a40da74ec7687f654e2ba0aaa41a',
    'app/apple/TheGaffer.xcodeproj/project.pbxproj'=>'5e6f1c6c0605d90c65edfaae1f6a44545f434136a2b6ecf32cc22a53631af0f9',
    'app/apple/TheGaffer.xcodeproj/xcshareddata/xcschemes/TheGaffer.xcscheme'=>'7236e936afab4ac8b7dc078186cf9f2fb1821393ed56e933f5fb1b804d19c7ea',
    'app/apple/TheGaffer/AppleSystemAuthorization.swift'=>'404fe6330d09bc0e1272e037291ef28126020996c354e1dbafd91fee2a679b11',
    'app/apple/TheGaffer/LocalAppleAuthorization.swift'=>'fb7238a7dfae87dd9a8c7ad3e471b2fe16182afa97ec34072c8c12d64321fde7',
    'app/apple/TheGaffer/LocalBridgeRequest.swift'=>'f04c539a16f9257a18d29e7ac219bedcc63aa95bb66f77d0fc389754aaa72649',
    'app/apple/TheGaffer/LocalGameStoragePolicy.swift'=>'e265379f096aa39209e6258ba4ff6da9bbf9f41c7792901776141e6d03e535e3',
    'app/apple/TheGaffer/LocalGameWebBridge.swift'=>'8bd7de8888f99f34d557cefb32c5f2f90a8563c8522c3196f9b18dd78c449ae7',
    'app/apple/TheGaffer/LocalNativeConnection.swift'=>'23e416dd830a8b8ad45bc8a455a3887a6719119da83da1a1273dd8ac0852cad8',
    'app/apple/TheGaffer/LocalNativeIdentity.swift'=>'ecf6e9fff05032aa34783f7979ff88c51d238b9e3743b5e7e9a48b6a9111c7cb',
    'app/apple/TheGaffer/LocalProtectedOpen.c'=>'9e31ec9d0ffd6c70935b7fcdb8031bf130e9f5c05842d4aae803495ffff59297',
    'app/apple/TheGaffer/LocalProtectedOpen.h'=>'26a4ad405b072f317412f4ae6101cfcf70f15ffae8b6db629dafbc1f93226c22',
    'app/apple/TheGaffer/LocalRuleManifest.swift'=>'09eea6563d2e6a66425f86949190a6b16e12fe1163123d3ed729b174cc71a7b7',
    'app/apple/TheGaffer/NativeConnection.swift'=>'ac05ecf0ecc1d05ebf06716f39b56eccf26ecf1d45c2f6826cdc806b005c8c12',
    'app/apple/TheGaffer/ReadOnlyWebBridge.swift'=>'b8684c3ac7ad19188f7605ac6831031eb7026911f3e17813485c0577f2ea423a',
    'app/apple/TheGaffer/SignedAppleSimulatorFixture.swift'=>'42346bbd34dd4036f0cb5af6acc8ff9c2a0cdc4a4fa1de2a0b8ad1ab448e15f5',
    'app/apple/TheGaffer/TheGaffer.entitlements'=>'6053c58f57ac44fdbf91e077f37285b6268f5bafe79266a774c009ec8252bf11',
    'app/apple/TheGaffer/TheGafferApp.swift'=>'1707184257fccbc4343b20472d0d1cd64dab622abc003e74d67048b99608328c',
    'app/apple/test-native-apple-auth.sh'=>'891cb4fca738f60d58abff4a7514869dd2df720e12c675882b2788c8b4dec556',
    'app/apple/test-native-apple-fixture.sh'=>'1da421af5f66cd0984a6798d292ff92223005d6ccca3c1abbfb20791ce38f6a4',
    'app/apple/test-native-apple-session.sh'=>'583ef7310a17fb6cbdd98320871e258d354afe11807660b61563b033051ffb99',
    'app/apple/test-native-apple-transport.sh'=>'034123185b8480e8722c38f43ed9ecb8d58a46a7d0ba84f05b12b599e7bf3dc3',
    'app/apple/test-native-apple-wire.sh'=>'7a6a20515bb3daf61f7dc1bbbb31c28db41fccf985fb2bec65e23e9ca063db59',
    'app/apple/test-native-career-cycle-integration.sh'=>'90936e65aeafb0655358c84ec14edc50d7431ea56e6b0c9024c1bc2591106285',
    'app/apple/test-native-career-cycle.sh'=>'19c1009fc6dbc96743aeead1dd24ee993cc410bb93c0b2583e9363c54e2dcd5e',
    'app/apple/test-native-club-decisions.sh'=>'4fec3815da0531c2ac6a6b5f1a65af2dc52762d53b2e190681782ab85881f3df',
    'app/apple/test-native-command-admission.sh'=>'7ea29e3d8b6247172ba5ff20c39335c31cd04af860bfe7a1a03b9494b0cb47cf',
    'app/apple/test-native-core.sh'=>'d13551ac005342de33d655fd3766ce5fa325823d78239bd3c25d8e60c3bf96f0',
    'app/apple/test-native-decision-bridge.sh'=>'5bdf643b650ad490dcc1c1d0a910bdfeb3f698878ff50ac48da3b245e6693d7b',
    'app/apple/test-native-first-friendly-bridge.sh'=>'6f99652b89e134e27d8565a5506faeb6cee2e103c9af91b745e763520a4bca92',
    'app/apple/test-native-first-friendly.sh'=>'d406a05bacb498cf09384c8b79f76084bf2f278ea65ebfd3f89c62ff52f955bf',
    'app/apple/test-native-fourth-friendly.sh'=>'a9bd05b59ea01587fd7be16d3344bc7af12e51d740fbea8192e4dcccddbbe79d',
    'app/apple/test-native-journal.sh'=>'d8e82dbdb382c2aeec65587d3cccf85df3aa8d993bec4df0221ce25caad4c817',
    'app/apple/test-native-journey-continuation.sh'=>'7e7367c684419db6773796d6d75b6a5f3ca17c645583831c2130dae41066526b',
    'app/apple/test-native-live.sh'=>'f0ed6cecd183d1f2459c23d405c5b677246c4898484b65505d2f3ac1101c3aaf',
    'app/apple/test-native-load-bridge.sh'=>'3ea0faa034cda7e975eeacbb6646f56eb4b2231fb63bdaf04d1d79dcfc09bb8f',
    'app/apple/test-native-load-flow.sh'=>'f940a4208c4f12b65b821908a8a19346cd613a95f800eca1c64290b2c907df71',
    'app/apple/test-native-load-port.sh'=>'d3f2b51bd8c02bab8eeec5824d7d7e6d03ddc923a97cdbe7446ecb711d573288',
    'app/apple/test-native-load-wire.sh'=>'dc8633b24baaf43a3194bb154ded170317a0a118d55c694cc5ca8e2ff98c1e3b',
    'app/apple/test-native-local-aftermath-helpers.sh'=>'caeafe089fad51ec539b18584c50f3a3aeae55f4034ca80988e074571d00d5bd',
    'app/apple/test-native-local-club-choices.sh'=>'1acc68a262874027ae71d62ba95cba83f63c5a57965f55265bcd3c03363b1163',
    'app/apple/test-native-local-compatibility.sh'=>'242b15c894c40f98175682eae52f3e87a7f7944af6218d9245c9e8484bea681b',
    'app/apple/test-native-local-competitive-record.sh'=>'315739e48c27975bb34ebf1aa392ea6e3e5d57e09309596f962169d0c6fb0897',
    'app/apple/test-native-local-domestic-cup.sh'=>'fdd397f44e96d1dd2c5ed645857f27f5534cb0558d88aa15a0e8946f3648edc1',
    'app/apple/test-native-local-first-friendly.sh'=>'594b7500f73e9e36e93ee1046478764b918fb8607175a1a85572fda0ebc713c6',
    'app/apple/test-native-local-game-controller.sh'=>'656f8deb0d1ffeacd9bc61853f4fb6c970fa9d34153eee613998cffeb7beabcb',
    'app/apple/test-native-local-game-engine.sh'=>'24ecefea3570e6eb06a1e78b4e6cadd116800dd285fc0c1af5667379007d6273',
    'app/apple/test-native-local-game-store.sh'=>'52210c4f30d8977ba6b0c684ad17cdb4211709b47ba541f5524a549cfd7753ba',
    'app/apple/test-native-local-host.sh'=>'a43019b819546787502a9939ea51e40a5cacbd9b490df0572bead9ce6a6d543a',
    'app/apple/test-native-local-living.sh'=>'63f70333179f797e9c02043ef6450508e401bd8e5bf52ca7c6e0b09a7a4db193',
    'app/apple/test-native-local-match-support.sh'=>'ff756290c0e5f0b22e4b07e35cbd032c7f6984d7e4c165dfa6ee6475ff15cc11',
    'app/apple/test-native-local-next-friendly.sh'=>'5d7b64cc243f8de14d61fe7021be3143e58cfeaeafa4d93707da214bd2a9e08a',
    'app/apple/test-native-local-public-views.sh'=>'a2cb150f4980047f929ebf20fed71344270655bf346fd18cdc4a506a2782c878',
    'app/apple/test-native-local-season-selection.sh'=>'2d4675258249296021f5275134cb7fb398587e1acb83fa14a4c077070928a413',
    'app/apple/test-native-local-spatial.sh'=>'55d9314c6ffc29b58c23d472b332abda53193b0a0a4b7e91d972807085a88adc',
    'app/apple/test-native-local-sqlite-primitives.sh'=>'ebfaaee31d015da9371482b8e3b89bb8b7395375dffe4cd0228aa18f85d5ac6b',
    'app/apple/test-native-local-weekly-branches.sh'=>'e8273afb07720444ff44eb653df22742e2b5018b464a81a2869f30113a93a2de',
    'app/apple/test-native-local-weekly-economy.sh'=>'473228a87bc81a263e23a20aae076054ef1ce8e918eea7f907d2d86dcf3e5926',
    'app/apple/test-native-local-world.sh'=>'10c5f77110169581402dc11d40b7bb26137f9bdd4da1c8ec6ce0567ba837ddbc',
    'app/apple/test-native-offer-review-bridge.sh'=>'bbb13dddfa19c85347096776b4cabe6f35d2a0a54da70a767a928a621b3af4bb',
    'app/apple/test-native-offer-review.sh'=>'bde02b5535d8f738c03f0e4095de8ceb357ea00fd793b6625ef267b583d163c0',
    'app/apple/test-native-pending-match-wire.sh'=>'535b89a12455c153ab875808fcf0505ae31f4275b9405a175b193b1278275012',
    'app/apple/test-native-third-friendly.sh'=>'7c2d43b076511eb6ca4c6a5e852a0b690ca47bae15aa3556b096d6e7a4c27887',
    'app/apple/test-native-weekly-accounts.sh'=>'77a5001edb4234a7389f39a7827fa2342330e19b677f153f89c06bf99a59b4e2',
    'app/apple/test-native-weekly-bridge.sh'=>'acd6c55a4322654ec0b3a44fb02c055f48b09f1b9e8571a0df26ecf2227c26f0',
    'app/client/e2e/fixtures/extract-local-controller.py'=>'e724c39da22c7548b8482b30882934bef709ba1a273372a5fbfb201b86f3959f',
    'app/client/e2e/fixtures/extract-local-controller012.py'=>'3dfe17c28029a1add0c851f8bdeb23b91bde5ea009bae98a7cddee8c9a50e433',
    'app/client/e2e/fixtures/extract-native-fourth-friendly.py'=>'1555f4a1caed27be59680299e017ec69b491b2692e836e403d2db673abb3da1a',
    'app/client/e2e/fixtures/extract-native-offer-review.py'=>'02d942978216e4fde322381a811f926f5b42f2b1c48b40575de31974852ca54b',
    'app/client/e2e/fixtures/extract-native-third-friendly.py'=>'827ee14d4025276fbec24e4427e04c81d1939c8643b31a9554555b081d950268',
    'app/client/e2e/fixtures/local-controller-public.json'=>'f1c29931334f1873153fad52e02072ca0ea12e35e88861ece929622977e5b879',
    'app/client/e2e/fixtures/local-controller-public.provenance.json'=>'205dd457c830b42753bec018654e871065a4c471696e84edfe1d26c9e997bf99',
    'app/client/e2e/fixtures/local-controller012-public-pending-next.json'=>'91b5097071005f897c9423c2db58a4913d1ea9bde98f2e0ee848d5671c0cb6c4',
    'app/client/e2e/fixtures/local-controller012-public-round1.json'=>'5d898d4bb6c659aca468713e751cab968a0b288f73fc82cf762bef9e1dca1a8f',
    'app/client/e2e/fixtures/local-controller012-public-round2.json'=>'e4e6917cf957232b710c66db9c5b2766050bfc9a5e7edec8021c133b233f4feb',
    'app/client/e2e/fixtures/local-controller012-public-round3.json'=>'1e9e759c8d0b24a08a59f87f90ceacaf61d1f6d0e807b2ec0e844988d42f52f6',
    'app/client/e2e/fixtures/local-controller012-public-round4.json'=>'9bb1c6d1cdeb4d004ac3f0d8203f9c5ac1f13b5eb5ad7df483499a00357135b7',
    'app/client/e2e/fixtures/local-controller012-public.json'=>'2904e7c19f8712654a7ee1de5299290901a6011740e0db0bc4b54c467d2c5d9c',
    'app/client/e2e/fixtures/local-controller012-public.provenance.json'=>'28ba94888d06eb6d087b09af4690ba1613e15ec0239b5351290e64fc13eca4c1',
    'app/client/e2e/fixtures/native-decision-public.json'=>'d395e04ea8854bb52dd3994461ae84608b13ba1ee8f809b15e3b48b88e45933b',
    'app/client/e2e/fixtures/native-decision-public.provenance.json'=>'d19ba5ca71b2c9edf66b2e3c1c44f333c4caaf9fb386f6289e06ff5d69d9ba0f',
    'app/client/e2e/fixtures/native-fourth-friendly-public.json'=>'324da76d289198d1f81db65bbe35cac5a73a393545c2f07401983e5745ce3709',
    'app/client/e2e/fixtures/native-fourth-friendly-public.provenance.json'=>'804f116059688dfe74fa357afba7253cbd1a4b0df7ca8bb4242838d3f34a3fc3',
    'app/client/e2e/fixtures/native-match-public.json'=>'45958e07c2f43e202e9f85c3479b782917a20240b8a5e5200c6bc9311b702eff',
    'app/client/e2e/fixtures/native-match-public.provenance.json'=>'0f805728ddea7e553f410de064b13ba706853dcab8ca46b69115610ac28406e6',
    'app/client/e2e/fixtures/native-navigation-public.json'=>'366e8dbf3ac19f468abf3c86559c5aeca11fe4629e2a0a30f9db68e323455d12',
    'app/client/e2e/fixtures/native-navigation-public.provenance.json'=>'735197bb879d6328a3d64b4547daafc4c807e9a9d8bac1d36df10de9f5e7c5cf',
    'app/client/e2e/fixtures/native-next-friendly-public.json'=>'7ff97048682c17bb5478b0ad0b9838ff57b0cbb9b4e0ded0c46cc039af198e89',
    'app/client/e2e/fixtures/native-next-friendly-public.provenance.json'=>'62304120f0ce4775bf4717f20f1af8e929f27c6dfe64259abcc13d14e75ff378',
    'app/client/e2e/fixtures/native-offer-review-public.json'=>'eba919ecfd2f6838f507009b6964294bfe42460bcf7ab526ddaadc8eb108974d',
    'app/client/e2e/fixtures/native-offer-review-public.provenance.json'=>'dcbc2d65f9311de967b65a36e35a815c798f8df9b8c3a5389944318b3f1a6f9d',
    'app/client/e2e/fixtures/native-third-friendly-public.json'=>'8c5c1713da7b9633f6e380ccda46350c7d9715b97e7981846e3397312c95ec00',
    'app/client/e2e/fixtures/native-third-friendly-public.provenance.json'=>'f1fe0428aced05a1da0200246d3ba07ceffab48267bc61f5c584878ed7720a1c',
    'app/client/e2e/fixtures/native-weekly-public.json'=>'9d1f926f3ef142605181b7b2f615154ea630ac6330563e9e378b5b6a2369592b',
    'app/client/e2e/fixtures/native-weekly-public.provenance.json'=>'e51750bdca6a545cafec3bca46eca144b0a51744ecf90760b501ee90be77f99a',
    'app/client/e2e/foundation.spec.ts'=>'556b7b7bcfbd3b20647814e3506e911801cdafc8c47427aba945a680926dcad1',
    'app/client/e2e/full-game.spec.ts'=>'46602f4543733439961081a8ceda77aa75bdd3a80754da4004eb782efd34695c',
    'app/client/e2e/local-game.fixture.tsx'=>'2ea9fc8f1ddda6e09fded4b630d3fea5c72e4e36f2d0f5eee19fc3fdee81dfd0',
    'app/client/e2e/local-game.html'=>'cf13838c15e3be034baf096e0e0de4c8ac4f34f2d0fdd4be39c1ebee462e080b',
    'app/client/e2e/local-game.playwright.config.ts'=>'1fe0a5f2f92d4b4e85c4d7b38bd3d28857c7011da0a7506f2b1c493e4ce717f8',
    'app/client/e2e/local-game.spec.ts'=>'5d467e5f8795a13e251753a3c79e586c536fc11acd9173e2bc90dd711c71aa47',
    'app/client/e2e/manual-focus.spec.ts'=>'68645c75d0d1910eb8716d18e5aeb363ddbf0489fc18ef83a61ad3b646529964',
    'app/client/e2e/native-decision.fixture.tsx'=>'402f55f66f5ce4fb60ac4a658408f3f48e9842f57f06371f973e6f2406aa42d9',
    'app/client/e2e/native-decision.html'=>'55be039a90b63cd4b894daf52686f005bcfc8ea2df6220527af52a4f55cb116d',
    'app/client/e2e/native-decision.spec.ts'=>'e1089898d0ca1330ee81b248914acfa996606a2862810bb42326fab6f28b6895',
    'app/client/e2e/native-fourth-friendly.fixture.tsx'=>'17da86396b5c271d3b35c0cd36fcc79d0e78bbe65d456149e2fc1a904262b9ab',
    'app/client/e2e/native-fourth-friendly.html'=>'835ce4290dc0a30a5e932e90a56ac2bf0c559d1a590540d1ebd65ba5c808f8e8',
    'app/client/e2e/native-fourth-friendly.spec.ts'=>'590916d9575dd793d5d2849ebf21dcb696d95318a2e634ec934f1a28237041b2',
    'app/client/e2e/native-load.fixture.tsx'=>'1684a74cfba91db93029e5b48178b5eda81e95024f8ac4273d3bb8cc83f09e4b',
    'app/client/e2e/native-load.html'=>'abed856f3f7ced9947d6f099c3b4477b4285bbeadab1c9be488e3bcf7a09e0bd',
    'app/client/e2e/native-load.spec.ts'=>'28a53c529262389a253558400fc956a78bf3c035974e32d394b1738dda21fb3c',
    'app/client/e2e/native-match.fixture.tsx'=>'e68a4385f029e6af9e0abcf24b4d8c963e219ed86081d8faa82d72567e5df358',
    'app/client/e2e/native-match.html'=>'db70026478eaca9ebbffd5a758cc40d850c6eff1d76c9ec0bd07a8208ed4326f',
    'app/client/e2e/native-match.spec.ts'=>'7318b427b616e9b21b9d5ad75de074211163c9066b3aec197612d9987c0cdcc9',
    'app/client/e2e/native-next-friendly.fixture.tsx'=>'b612afd3fb71a377ba93c4d13dcc45261177699f08f1f350d4b54324d3aee59f',
    'app/client/e2e/native-next-friendly.html'=>'46e414d8dd332a158bf2acbd48963fe656f76c018c8b2206354a6e594e5c7e46',
    'app/client/e2e/native-next-friendly.spec.ts'=>'4330d4ff13601bfb3484381ca120f6fa4fd7e0f621491ecf4e0114a0844c9125',
    'app/client/e2e/native-offer-review.fixture.tsx'=>'d0a5d212771406061215239efe0cae6d5cc5c37fbd939f087920c2e2faf6af9c',
    'app/client/e2e/native-offer-review.html'=>'6cb9124372c7dc8551d61f3ebf908644ec72260d8a312e1e526ab22f449716dd',
    'app/client/e2e/native-offer-review.spec.ts'=>'fa4742a8a26bf84e7654650d80c9d7a44d50bb645a19c04e7b650f3efc8bdaab',
    'app/client/e2e/native-third-friendly.fixture.tsx'=>'9c03c047c7b70a9b1d21a2620d88bf22f7b32a1829e9b0b7e5f96223894f4e14',
    'app/client/e2e/native-third-friendly.html'=>'8a35ddc942ae8f67f183d6a340733f49c577ab83d474c4363a0cb9d6bdabc831',
    'app/client/e2e/native-third-friendly.spec.ts'=>'17c8cf4b7b70b77c80f33f561505a5987597310970fa8fc957ed193aa362a290',
    'app/client/e2e/native-weekly.fixture.tsx'=>'f5e09c0433efb709a832a499118236dd64746d9c739593e9fca2493779c549a7',
    'app/client/e2e/native-weekly.html'=>'9a7ab1e3ee68d98eff99f8f367f6158b67492a73fb2a6735c045a2bd9a73daa7',
    'app/client/e2e/native-weekly.spec.ts'=>'0c73ea5ef71b749dc6f59f67536b7e8d12c9d1982796110beb62feb8ca8214a8',
    'app/client/e2e/player-game.fixture.tsx'=>'b3ef4a2ece0f225bcec4a2c22982418e977cc7877fed1a47b5be4d77ef9e68fb',
    'app/client/e2e/player-game.html'=>'42d0e1e0cd502ef8c9c8c84b61583cb2d838e40acd76912bc4ec7b012a0d8da3',
    'app/client/index.html'=>'458f385187d5221d2abf19498d623290628c1abfb884491d939a65c290d3500b',
    'app/client/package-lock.json'=>'72ba84a443ac958c19e458ec14115dfe59cf7f1b230c2aba655423a33b59d59f',
    'app/client/package.json'=>'7a9af766df1d43691d22b493cd1080db1d85f82f7bf7ad41124eec6faa54acbf',
    'app/client/playwright.config.ts'=>'6e955b365cb8d000a29b6829d5b2f5497be82ef0984be7d658c970d58b164306',
    'app/client/src/App.tsx'=>'9295c09ff81f5597fb8115c1c7cc132cc3b28231382e60b77222fe04e6c41a56',
    'app/client/src/DevelopmentPreview.tsx'=>'1dd0e7f003e8ae3ad2aa04a016da6251ab1a295efe9cd244c795ea47dd438127',
    'app/client/src/NativeApp.tsx'=>'35fdcae9a592758134210146a1021602023849126cd276c666d5c46347a4f6e2',
    'app/client/src/foundation.css'=>'597f9ee6cd896fce923058d390f0d1c9297ec0f37265d68e1a1177c5ccf6a615',
    'app/client/src/game/MatchReportBoundary.tsx'=>'af248de07549f51132d4ca4012b735fdce848a0ffeae9666cf6bf04636ead699',
    'app/client/src/game/MatchViewer.css'=>'d1523a491639498ee29195eb462945632c7cf57bfc9e23761e6241ff66a8f6c1',
    'app/client/src/game/MatchViewer.tsx'=>'ed5e09293d849502df61ef95fd0f8ba00a10f31d93cee0b83e7dc59aaf74cd19',
    'app/client/src/game/PlayerGame.css'=>'acf1a763f65e154c6679cda36ac074c5fe3178ba6d9c8630e95788495fb934e2',
    'app/client/src/game/PlayerGame.tsx'=>'d2b5e75f1e1b820b13abfd76faa322420f746fd14bf0bad138da447dd8511fa1',
    'app/client/src/game/RetroGoalCelebration.css'=>'ba504059af4d287c341b51b2655d66990aee1d7d80781b5f388d73fb73aab8d1',
    'app/client/src/game/RetroGoalCelebration.tsx'=>'5e07fe9ba47b95a511a15e875863307d2212da23f730cef8663422d0043d6e13',
    'app/client/src/game/RetroMatchPlayer.css'=>'ce220a56f029f8d446ff80291c6a444454c4c147684aba1e6753f4d0f2bc90ec',
    'app/client/src/game/RetroMatchPlayer.test.ts'=>'d3f2889470014865156dec3931718634daf91f01e1934946afe54af66f9e8bdb',
    'app/client/src/game/RetroMatchPlayer.tsx'=>'26424a3aa6e7469429a14ecef8fc6ea0740e6ed9461e8a71ca4ad7f4510c9f3f',
    'app/client/src/game/RetroPenaltyCutaway.css'=>'78c37fd0fd3d3f9edba24e9a114fe2fe9a3595bb5e4a38384d61db4cec432436',
    'app/client/src/game/RetroPenaltyCutaway.tsx'=>'3e69758fe552d836057bcbf2b6f315abccb60fb43b3f002fc90b4912aaa87596',
    'app/client/src/game/RetroStadium.css'=>'316cf6386d8103c18cdde32edd5ad4cbbbea3fd7d7584a01b73661bf3e7abb19',
    'app/client/src/game/RetroStadium.test.ts'=>'d113055db109449a17fc2628795aab86595d4b2ea916e51a0663d2e9521849a8',
    'app/client/src/game/RetroStadium.tsx'=>'c81acc23172d33b281c8d4ebc1d3a65b866a26cfe3ba7a602f15ded02700debc',
    'app/client/src/game/api/generated.ts'=>'7aa4736a1ab3fc73126c42bd9d8ea73d053a831ab87d752467de2b13d0801de4',
    'app/client/src/game/apiRequestError.ts'=>'17202b56e25f59cf897b8147957de9b81b4055c0198758b5188a6bbf81f61c2b',
    'app/client/src/game/assistantReport.ts'=>'8722069e56529abbf71a9f67b562aaca47908da7ecffdaa8fede81e1bd1ad456',
    'app/client/src/game/boardConfidence.ts'=>'ddd46a53a716042405a0eeb10f98578087bed54ec9da1172e6748ee3efd6a39a',
    'app/client/src/game/careerClubChange.ts'=>'3d0e3df6bbb89c857665b8cf7c74f67fde41d185067ce318923bceb9a2ed8615',
    'app/client/src/game/careerContinue.test.ts'=>'a294027045372ddeabbcd00272d4f8eb4eb7b52cc2cd16a6faf7f72817bafd0d',
    'app/client/src/game/careerContinue.ts'=>'51bcfed573aea794e21e920e477a95e0ca0652d980f170c256654f9bdb2ce781',
    'app/client/src/game/careerPresentation.ts'=>'099d9a6cdc44a77406b73991c2c6db214b6d30fbe797b4bcae9415432fe5f0d9',
    'app/client/src/game/clubDirectory.ts'=>'57617e0c0c09579f865452a5d83ce64cca1fd650df744603b383c90e2816cfb5',
    'app/client/src/game/competitionResults.ts'=>'28dce25dc6a565d627811d49eeeaf2c21be7694392b239dd86b600b557e50415',
    'app/client/src/game/competitionStandings.ts'=>'b360e32c80ccfca7847278e67697e3862c0a4bffa656e0ccc3f20788e5b64054',
    'app/client/src/game/divisionPresentation.ts'=>'c0e57fdb21cb64b1f264bc3b8d60b3a8cbeaa8f047b7c89103569ef83985da3c',
    'app/client/src/game/divisionStatistics.ts'=>'2294a3b47207dac2c65563cc314e4fe848a86a5f18ae5d2996bef47bc656369d',
    'app/client/src/game/financePresentation.ts'=>'9484591f1282b9126bd414a025aa90d899e5d67b44dd9b2a4095957841bc3c9f',
    'app/client/src/game/fixturePresentation.ts'=>'df08720d3355cfb61f0d16e71b04838e255af639fd8f8b59dfdeaa4443791dc8',
    'app/client/src/game/fixtureSchedule.ts'=>'4cb96091a5beb8a0b595913532399ad1917feb9a6be8af468369936720377b48',
    'app/client/src/game/formationLayout.ts'=>'185187b7b9dd231febd6145e2440315fffe67423a4ffacb5fbc2e3d9e5c96a53',
    'app/client/src/game/goalCelebration.test.ts'=>'e5268b737dc9503eb4a42cb02cde159d46d78e7aba87b8213a71667568a3d3b1',
    'app/client/src/game/goalCelebration.ts'=>'f11d4c411408209df567b385e9701d0ecd47249e926da05acb0654a4ba946486',
    'app/client/src/game/guidedPostMatchFlow.test.ts'=>'1dbd2c34456ead002bf65375224610d14e0f58a48a65dbf341e891f9047c7b05',
    'app/client/src/game/guidedPostMatchFlow.ts'=>'f0604b990015e9d1d4e638b5832b051fa34814f89e596f4cb92cd95fa68fcd16',
    'app/client/src/game/index.css'=>'a1d8dcafaca13d33da544604086b5390058556753479406bdcace2bbe976d121',
    'app/client/src/game/lineupSelection.test.ts'=>'075021f6552321cacbb946abab69a82e68065e498ad0560e92e0a3401a6bad18',
    'app/client/src/game/lineupSelection.ts'=>'bf282c5cb46077cc49411756b1a19bc4c326307f96b3bec6eb28105003d84414',
    'app/client/src/game/manualContent.test.ts'=>'80df7c14401b5132afb4d56fc3fdb670da7bc63949a82b8465b520824ef3d075',
    'app/client/src/game/manualContent.ts'=>'ff2e541d429b878a4c97aeef835efb80d5e22c55cfacf4aaf6a44368048ab8dd',
    'app/client/src/game/marketPagination.ts'=>'a9953fe4327d3da0f56252341f26d564cb4d661e052e684f061148dcd1f3026b',
    'app/client/src/game/matchPlayback.test.ts'=>'b330dcefd0af95ef16b4a401db25ac59b1077c7750c698057698bcf2b17bc8fc',
    'app/client/src/game/matchPlayback.ts'=>'404e67d84074c3512c318df5d2cf8873f589af70421c80c6f52c04d9e2f76b48',
    'app/client/src/game/matchPreview.ts'=>'b4674d3f6eba95a3e03b06b91de512c65050319ac2453091ca348b3ed9a322a5',
    'app/client/src/game/matchReportRecovery.test.ts'=>'6666322820613d2bd98c747212d91b2403612b9be5b7ff14cb880ed488a1bde7',
    'app/client/src/game/matchReportRecovery.ts'=>'b26ade9167150da16abc6997948882bae850ca3f778cc475950272213c39df89',
    'app/client/src/game/matchScore.ts'=>'347bcbe15e47f21c9221c1e2f3a98f69845c6ad2e69aced5cce880099998c7c9',
    'app/client/src/game/matchStatistics.ts'=>'3835de294e1e0ff9ec41b276ed67474a0f7f5fa517de767974d702e6a30c6e6b',
    'app/client/src/game/newspaper.ts'=>'47e4c98bda427d7ca0d10aced9a254d17f2d2a11b3fb4778d7da04e995cfae1b',
    'app/client/src/game/newspaperBrand.ts'=>'b1358969ea4e67a5ce56394752540b2b7617beef812cd655bb21dc52535d76df',
    'app/client/src/game/playbackPreference.ts'=>'703bd5b6429dea0a91882a40e9e61ab30fef853f320491e5d628b621d30f52a8',
    'app/client/src/game/playerConfidence.ts'=>'0bb97fa4dfc3ae188ab048fbdb4b8184ae58d82cd597241ea47cd83b48bb97a5',
    'app/client/src/game/playerFitness.ts'=>'fc001151e841665111be66a2cdaf0534e69aafce3c23160ad2f7b3f7d4d26d48',
    'app/client/src/game/positionSuitability.ts'=>'d4d9b985d2cc8fa8ebb9ba7072e2b58a79dbb2d6cf7511a3db20dc4be683c8d7',
    'app/client/src/game/qualitativeSkills.ts'=>'ea39b22588417b7902d47ebda076c828c85c14a290324ab8924361307bf34fc6',
    'app/client/src/game/recoveryBriefing.ts'=>'cc5646a3c38b952e867d67bbc06f2f932fafa0ea48402d5bd016e90e23f9dc9d',
    'app/client/src/game/retroMatchAnimation.ts'=>'cdef69483a6520eb256b7a0810a2e04c7e3d4f96d808b0ebde63cf6d4822744b',
    'app/client/src/game/retroStadiumPresentation.ts'=>'e884f865e0df8fdf8b8c937bff36458ca1196d94646d6fa3c05df3d789357aeb',
    'app/client/src/game/scoutingFilters.ts'=>'68326f46eb167c495af4e5cf472ad581d151d6c5bb6e6e3ad2f649cb11f3b542',
    'app/client/src/game/seasonHistory.ts'=>'b02ac23f2e0169a373c8afa870a49b9d608540908ca748ed68063fd2b3973a15',
    'app/client/src/game/seasonLaunch.ts'=>'10a5d0fac8f4a69c698cb8393810276cd59e6fc0ea4fd12ee46da1688b1a0d12',
    'app/client/src/game/seasonTransition.ts'=>'7239f13723ffebbf4eed06400cc90b28aa41b10a0aefa3c40131fee44d12c1e1',
    'app/client/src/game/squadAdvice.ts'=>'81436d49b084f04eb530b4406928737ab1eaeb294fa34f5cde8bbfe3a4381587',
    'app/client/src/game/squadPresentation.ts'=>'3acee0f04f9013e2035248237d9579f99098eac148aeb3bb008a50d715894f69',
    'app/client/src/game/teamTactics.ts'=>'78f83eeb70f85a7831b587eba74cc21f572314b5d663c2202eb5d01e221cef00',
    'app/client/src/game/transferBid.ts'=>'ac06365872acff79911705c56b3c909607d9ee667ace4b71e15105c447e0bb1c',
    'app/client/src/game/transferShortlist.ts'=>'8ec0be0348b78b1efb79b5ffac5c63d6b9806cdb089d93dd7c8e19bd241ddeb5',
    'app/client/src/game/weeklyFinanceRecovery.ts'=>'70de4b44eb45ca2481c73d1c4a53edc37c54c3c9a697c55e8be7025256b8e986',
    'app/client/src/main.tsx'=>'293bf4a8b3a657585b994a72dcc642f95cf43549da781d74bba7c0a0b3400749',
    'app/client/src/platform/README.md'=>'f8a3d1fe25c5ac431c964089685115973b37d6595e0160d630c1789acf905b44',
    'app/client/src/platform/careerTransport.test.ts'=>'f65df528989d84c5ebca552f04cb6f8622ed255c2abc958d36c759bd04f1b4b5',
    'app/client/src/platform/careerTransport.ts'=>'c861e1bae9ee05852c82ec80fca04b422214e240af2759fbf0773e2f7eefa474',
    'app/client/src/platform/localGameCapture.test.ts'=>'0c5eda2588b3fde15db174a2b86adb71d97fcd075287be43366d78ee3291e4cf',
    'app/client/src/platform/localGamePlatform.test.ts'=>'0fc1a88d50aab342c6ee2b066d8e4db9cdbaf0b7e6288e70d76802d64e4500b1',
    'app/client/src/platform/localGamePlatform.ts'=>'0b09a0bd19f99784433ba69b7c5658b4936f464dbcaaeabd3a5a64dbfe699b4e',
    'app/client/src/platform/nativeCareerLoad.test.ts'=>'b7b8ba1586e919a906b03428160730187da4df74e96bbdf039dcaf1e9bd4111a',
    'app/client/src/platform/nativeCareerLoad.ts'=>'0becd911e5c76e12ea9853278fab2ab258f310c163bfc81e97fc02fb6f29f227',
    'app/client/src/platform/nativeClubDecisions.test.ts'=>'7044c487c64040c28ea3030e6c1ca793aad306a44a51c7045671d11fe898f638',
    'app/client/src/platform/nativeClubDecisions.ts'=>'0dbc2b47337fdfd84db9544be07f9858e94325ffde3befe9e5dbdaaab3263854',
    'app/client/src/platform/nativeFirstFriendly.test.ts'=>'ce903749451a837362fcf9806adb53fbefab62b92ef423583c8a746dfc0763ad',
    'app/client/src/platform/nativeFirstFriendly.ts'=>'66b51d48dad8cedbfe9747406f4665f580ca5d56d98b6a4c1b46b64fd3e3a438',
    'app/client/src/platform/nativeFourthFriendlyFlow.test.ts'=>'61cf67549a187e54ef105e63f763232f7405b45c8704bd6b22b0acd1a6c3fb24',
    'app/client/src/platform/nativeNextFriendlyFlow.test.ts'=>'07ba6e8f2fd84a5e766d2098aedef519141ad7fcd72f1ba218538759bb3369c6',
    'app/client/src/platform/nativeOfferReview.test.ts'=>'f46a4f1e26056536340d281e152f1383991e39123053cfa5a0e10672164f66b9',
    'app/client/src/platform/nativeOfferReview.ts'=>'f94022bed5b24412b02b09f4efee4b45af2c57cb7a0dadfa2a9aa57491a9e254',
    'app/client/src/platform/nativeReadSession.test.ts'=>'9e111e5325e95a5455d21dcca28ffc6d4bd9a31ad13a54448a8a9bc5fe2f2956',
    'app/client/src/platform/nativeReadSession.ts'=>'cac27c036483d74ea8beec227aa1c0994ff25b87e9f19ca669a7ea5b42098628',
    'app/client/src/platform/nativeThirdFriendlyFlow.test.ts'=>'0dc9fa8db741602de9c6226d63657e4379c6d1c5d76d9034f89bd466bc07fc30',
    'app/client/src/platform/nativeWeeklyAccounts.test.ts'=>'d7f6631f57b7455c0c7e8b87d996b3cb0d575bc4daa7f7d3e024dad5126620d2',
    'app/client/src/platform/nativeWeeklyAccounts.ts'=>'d8297a3ad7e43319dddd75c7a33a90915ef38c05b522ab1d4072693b4043cf7a',
    'app/client/src/platform/playerGamePlatform.test.ts'=>'3ae3f3b1b2fdb3ed244dbbf9330bf6f330972dbb7bb368d2f10364baa1978909',
    'app/client/src/platform/playerGamePlatform.ts'=>'a765c844b2d01427ec9af0a3ac59fef93e542210ab2e6126034ca7d7324254ee',
    'app/client/src/platform/upstreamProvenance.test.ts'=>'1411e349011a15edb75bdd1b50cc1fa45693fead3f5016604232b8ac8e2984e8',
    'app/client/tsconfig.app.json'=>'8db4f38115727fd8194a6663a150f8b2b381c243b78ce9ca9e3212d629acf075',
    'app/client/tsconfig.json'=>'57fd7d3b4e628246cd4cf793b3ce3ad6cd707a0e36192e41891005fc7e1fcee2',
    'app/client/upstream.json'=>'5ca8e7c7a27d38ccd30c6129bd090a7b69fc48c493fc8a97516886978c341eae',
    'app/client/vite.config.ts'=>'556a0b944229b147c165b3cff35713a92834d2e6b2db7ae9d1d7260da2b8782e',
    'app/tools/capture_local_aftermath_oracles.php'=>'8b89cfd06efdad3d61ea15c71d16bc745fdc7a2940fa10f5948d4a2ed7a1ea36',
    'app/tools/capture_local_choice_oracles.php'=>'77cf909bd7a6fbd3c48faac1ddee4c653a469d19a879621e3e530e2c46cb8088',
    'app/tools/capture_local_living_oracles.php'=>'bad8c396fe480b41e4368349f32f16ee070d26a37ceb2e94cb627b9ffe4e95b3',
    'app/tools/capture_local_match_oracles.php'=>'ac136befa7d5e40c3901a93e08982b97e4af45900707b406501ebecd11d7ea88',
    'app/tools/capture_local_projection_oracles.php'=>'8fa3582202e93de4edee42e3db709c70d3465dd8a88aa05c222a713c1172d176',
    'app/tools/capture_local_swift_oracles.php'=>'249b18ec97304ea5d97c561dcf7be904723cb0cb7454d250e1e7a36c0f80e289',
    'app/tools/capture_local_weekly_branch_oracles.php'=>'252f35d0e9b84b17bdb3481825ced53699a0ba566fb022fed2493e787f6de928',
    'app/tools/capture_local_world_oracles.php'=>'4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99',
    'app/tools/generate_local_rule_manifest.py'=>'b00a8648daea05c3b41e152e08a6c36a1fb94641716114387121906e93f34d39',
    'app/tools/native_pending_match_relay.py'=>'8c7bd09569c9bcb5be48d342aa545a01c6a5a852c329c90b6ace6ebacef49681',
    'app/tools/test_fourth_friendly_http.py'=>'84cf64d51affc56256f4ca16870acb94ac845c9ddb620215ac5df2b5c383e481',
    'app/tools/test_fourth_friendly_http_oracles.py'=>'5cc78a7edd789dca27795892549cda90e611c998f943c9f7c06478f309a3bf5b',
    'app/tools/test_native_pending_match_relay.py'=>'9df307e71a536b312898cfea2fff5da547b90854a6517a4be06cccd739db1527',
    'app/tools/test_native_pending_match_wire.py'=>'07b2f399d0d9f4394dddf5d67d57d7dcc4fa6b4299e2ddfe050c190937c13965',
    'app/tools/test_next_friendly_http.py'=>'d6edb3f7f26e74552e80e39e605a82f115e0b47ff0d82fddaa0fb434b8166fb3',
    'app/tools/test_offer_review_http.py'=>'30002e9231c05d0242ac56d7584e674405562dae71e4bd522ddf8a45189cbb07',
    'app/tools/test_offer_review_http_oracles.py'=>'0be6c9d2ed43bcc9268a1bd736c3d3b2e6d0a600c2328e95c16a55f14f0b27ce',
    'app/tools/test_signed_apple_wire.py'=>'984e7f2841b36cb5bace64aa9a546638b8a931369070d82f61fd1f01db99e66e',
    'app/tools/test_third_friendly_http.py'=>'1f37cdb265a9b0cc936fdb09b72f2dc35a749b1d0ab7e0b65fe71cb4f37b2bcb',
    'app/tools/test_third_friendly_http_oracles.py'=>'173cc0591e8f1ada5a184a0e79e5117ab5ee7162dcc247d733a665a3d20d3149',
    'fixtures/local-world002/README.md'=>'52e9e233a54ba1b987b7c336fe76bfc391ebd3519d953e63aa307cc8e9f28fc3',
    'fixtures/local-world002/worldfactory-v1.json'=>'c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123',
];

const EURO_SOURCE = [
    'web/backend/app/Domain/Football/EuropeanCompetitionScheduler.php'=>'e2205f20ebe99ad556fa6434516eba667ab6dbcd5f3360661c374df66bac740d',
    'web/backend/app/Domain/Football/LeagueTableRanking.php'=>'a83ce50c651d7d993a8b294409535a964a5c33c8ba1696b70a5dfee44a04df6f',
    'web/backend/app/Domain/Football/SeededRandom.php'=>'077744ccf94c7574e382305506dde2de770b3e01eb5cb3c72c591d59302cb6b8',
    'web/backend/app/Domain/Football/TwoLegTie.php'=>'f156d27092ce9b8b3dc7f2b28aed7eb7ba85beafa23c69a4f11a7b34c9c6ae65',
    'web/backend/app/Infrastructure/Persistence/SnapshotCodec.php'=>'7a2caa705e848f9a62ea4e74d66dd456af69d81dff34660d64ca89ae25d53d99',
];
try{$o=getopt('',['oracle-root:','world-fixture:','output:','verify']);$root=isset($o['oracle-root'])?realpath($o['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required immutable --oracle-root.');}$repo=dirname(__DIR__,3);$world=$o['world-fixture']??$repo.'/fixtures/local-world002/worldfactory-v1.json';$output=$o['output']??__DIR__.'/european-competition-oracle.json';echo json_encode(euroCapture($root,$world,$output,array_key_exists('verify',$o)),JSON_THROW_ON_ERROR)."\n";}catch(Throwable$e){fwrite(STDERR,$e::class.': '.$e->getMessage()."\n");exit(1);}
