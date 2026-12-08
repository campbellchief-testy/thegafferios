<?php

declare(strict_types=1);
/** Development-only actual choice methods; the installed game has no PHP dependency. */
const CHOICE_ORACLE_COMMIT='3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const CHOICE_D_TOOL_SHA='8b89cfd06efdad3d61ea15c71d16bc745fdc7a2940fa10f5948d4a2ed7a1ea36';
function choiceProcess(array $args): string
{
    $p=proc_open($args,[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes);if(!is_resource($p)){throw new RuntimeException('Cannot start controlled source process.');}
    fclose($pipes[0]);$out=stream_get_contents($pipes[1]);stream_get_contents($pipes[2]);fclose($pipes[1]);fclose($pipes[2]);if(proc_close($p)!==0||!is_string($out)){throw new RuntimeException('Controlled source process failed; trace suppressed.');}return trim($out);
}
function choiceHash(array $value,App\Infrastructure\Persistence\SnapshotCodec $codec):string{return hash('sha256',$codec->canonicalBytes($value));}
function choiceFloats(mixed $value,App\Infrastructure\Persistence\SnapshotCodec $codec,array $path=[]):array
{
    if(is_float($value)){return [['path'=>$path,'php_type'=>'float','ieee754_be_hex'=>bin2hex(pack('E',$value)),'canonical'=>$codec->canonicalBytes(['value'=>$value])]];}
    $rows=[];if(is_array($value)){foreach($value as $key=>$child){$rows=[...$rows,...choiceFloats($child,$codec,[...$path,$key])];}}return $rows;
}
/** Snapshot by value without PHP reference aliasing; preserve every scalar type and array order. */
function choiceClone(array $world):array
{
    $copy=unserialize(serialize($world),['allowed_classes'=>false]);if(!is_array($copy)||$copy!==$world){throw new RuntimeException('Controlled world copy changed values.');}return $copy;
}
function choiceMutate(array &$world,array $changes):void
{
    foreach($changes as $change){$node=&$world;$path=$change['path'];$key=array_pop($path);foreach($path as $segment){if(!isset($node[$segment])||!is_array($node[$segment])){throw new RuntimeException('Invalid declared choice input path.');}$node=&$node[$segment];}if(($change['remove']??false)===true){unset($node[$key]);}else{$node[$key]=$change['value'];}unset($node);}
}
function choiceCapture(string $root):array
{
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64-bit PHP512M.');}
    $tool=__DIR__.'/capture_local_aftermath_oracles.php';if(hash_file('sha256',$tool)!==CHOICE_D_TOOL_SHA){throw new RuntimeException('Reviewed D source changed.');}
    $scratch=tempnam(sys_get_temp_dir(),'gaffer-choice-source-');if($scratch===false){throw new RuntimeException('Cannot allocate scratch.');}
    try{choiceProcess([PHP_BINARY,'-d','memory_limit=512M',$tool,'--oracle-root='.$root,'--output='.$scratch]);$d=json_decode(file_get_contents($scratch),true,flags:JSON_THROW_ON_ERROR);}finally{unlink($scratch);}
    $oracle=$d['oracle'];if($oracle['commit']!==CHOICE_ORACLE_COMMIT){throw new RuntimeException('Unexpected source revision.');}
    $contexts=[];foreach(['normal'=>0,'expired'=>2]as$id=>$index){$contexts[$id]=['world'=>$d['cases'][$index]['expected_post_weekly_world'],'canonical_sha256'=>$d['cases'][$index]['post_weekly_sha256'],'factory_input'=>$d['cases'][$index]['input'],'source_case_id'=>$d['cases'][$index]['id']];}
    $frames=$d['cases'][2]['expected_report']['frames'];$catalogue=$d['country_catalogue'];unset($d);
    require $root.'/web/backend/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');
    $container=new Illuminate\Container\Container;$ref=new ReflectionClass(App\Application\Careers\EconomyService::class);$economy=$ref->newInstanceWithoutConstructor();
    foreach(['incomingInterest'=>App\Domain\Football\IncomingTransferInterest::class,'computerTransfers'=>App\Domain\Football\ComputerTransferMarket::class,'transferDestinations'=>App\Domain\Football\TransferDestination::class]as$field=>$class){$ref->getProperty($field)->setValue($economy,$container->make($class));}
    $living=$container->make(App\Domain\Football\LivingCareerEngine::class);$pending=new App\Domain\Football\ClubDecisionProjection;$batch=new App\Domain\Football\OfferReviewProjection;$codec=new App\Infrastructure\Persistence\SnapshotCodec;
    $integer=new ReflectionMethod(App\Domain\Football\ClubDecisionIntent::class,'integer');$integerOwner=new App\Domain\Football\ClubDecisionIntent;
    $guard=function(array $world,string $action,mixed $target)use($pending):array{$slots=array_fill(0,11,null);$slots[8]=$action;$slots[9]=$target;return $pending->pendingTarget($world,$slots);};
    $quote=function(array $world,int $key)use($guard,$economy,$ref):array{
        $world=choiceClone($world);$guard($world,'renew',$key);$ref->getMethod('ensureEconomy')->invokeArgs($economy,[&$world]);$p=array_find($world['players'],fn(array $p):bool=>$p['player_key']===$key);$c=$p['contract'];
        return ['status'=>$c['renewal_status']??'available','expired'=>$p['age']>=18&&App\Domain\Football\ContractClock::isExpired($world,$p),'attempts'=>$c['renewal_attempts']??0,'attempts_remaining'=>max(0,3-($c['renewal_attempts']??0)),'minimum_weekly_wage_minor_units'=>$ref->getMethod('renewalDemand')->invoke($economy,$world,$p),'minimum_signing_fee_minor_units'=>$ref->getMethod('renewalSigningFee')->invoke($economy,$world,$p)];
    };
    $cases=[];$run=function(string $id,string $contextId,array $changes,array $operations)use(&$cases,$contexts,$economy,$living,$batch,$guard,$quote,$integer,$integerOwner,$codec):void{
        $world=choiceClone($contexts[$contextId]['world']);choiceMutate($world,$changes);$pre=choiceHash($world,$codec);$steps=[];
        foreach($operations as$operation){
            $action=$operation['action'];$args=$operation['arguments']??[];$before=choiceClone($world);$attempt=choiceClone($world);$error=null;$qBefore=null;$qError=null;$qAfter=null;
            if(in_array($action,['renew','release-expired-player'],true)){
                try{$qBefore=$quote($before,$args['player_key']);}catch(DomainException|UnexpectedValueException$e){$qError=$e::class;}
            }
            if(($args['terms_mode']??null)==='explicit-current-quote'){
                if($qBefore===null){throw new RuntimeException('No actual quote for explicit offer.');}unset($args['terms_mode']);$args['weekly_wage_minor_units']=$qBefore['minimum_weekly_wage_minor_units'];$args['signing_fee_minor_units']=$qBefore['minimum_signing_fee_minor_units'];
            }
            try{
                if($action==='renew'){
                    // Source app field validation precedes pending-target/business rejection; no identity protocol is invoked.
                    if(!$integer->invoke($integerOwner,$args['weekly_wage_minor_units'],1)||!$integer->invoke($integerOwner,$args['years'],1,5)||!$integer->invoke($integerOwner,$args['signing_fee_minor_units'],0)){throw new InvalidArgumentException('Invalid explicit contract offer terms.');}
                }
                if(in_array($action,['renew','release-expired-player','retain-trialist','sign-trialist','release-trialist'],true)){$target=$args['player_key']??$args['trialist_key'];$guard($attempt,$action,$target);}
                switch($action){
                    case 'renew':case 'release-expired-player':$economy->applyContractDecision($attempt,['operation'=>$action,...$args]);break;
                    case 'retain-trialist':$living->retainTrialist($attempt,$args['trialist_key']);break;
                    case 'sign-trialist':$living->signTrialist($attempt,$args['trialist_key']);break;
                    case 'release-trialist':$living->releaseTrialist($attempt,$args['trialist_key']);break;
                    case 'keep-offers-open':
                        $keys=$args['offer_keys'];if(!array_is_list($keys)||count($keys)<1||count($keys)>10||count(array_unique($keys,SORT_STRING))!==count($keys)){throw new InvalidArgumentException('Invalid explicit review batch.');}
                        foreach($keys as$key){if(!is_string($key)||preg_match('/^[A-Za-z0-9._-]{1,50}$/D',$key)!==1){throw new InvalidArgumentException('Invalid raw offer key.');}}
                        $batch->batch($attempt,$keys);$economy->applyOfferReview($attempt,$keys);break;
                    default:throw new RuntimeException('Unknown declared explicit choice.');
                }
            }catch(DomainException|UnexpectedValueException|InvalidArgumentException$e){if(($operation['expected_error']??null)!==$e::class){throw $e;}$error=$e::class;}
            if(isset($operation['expected_error'])&&$error===null){throw new RuntimeException('Expected choice rejection absent: '.$id);}
            if($error===null){$world=choiceClone($attempt);}
            if(in_array($action,['renew','release-expired-player'],true)){
                try{$qAfter=$quote($world,$args['player_key']);}catch(DomainException|UnexpectedValueException$e){/* Removed or no longer expired target has no current quote. */}
            }
            $floats=['world'=>choiceFloats($world,$codec),'quote_before'=>choiceFloats($qBefore,$codec),'quote_after'=>choiceFloats($qAfter,$codec)];
            $steps[]=['action'=>$action,'arguments'=>$args,'quote_before'=>$qBefore,'quote_error_class'=>$qError,'quote_after'=>$qAfter,'error_class'=>$error,'raw_attempt_sha256'=>choiceHash($attempt,$codec),'raw_attempt_mutated'=>$attempt!==$before,'committed_world_sha256'=>choiceHash($world,$codec),'expected_world'=>$error===null?choiceClone($world):null,'outcome'=>in_array($action,['renew','release-expired-player'],true)?($world['economy']['last_contract_outcome']??null):null,'float_paths'=>$floats,'float_count'=>array_sum(array_map('count',$floats))];
        }
        $cases[]=['id'=>$id,'input'=>['context_id'=>$contextId,'declared_mutations'=>$changes,'derived'=>$changes!==[]],'pre_world_sha256'=>$pre,'steps'=>$steps];
    };
    $expired=$contexts['expired']['world'];$normal=$contexts['normal']['world'];$human=$expired['human_club_key'];
    $player=array_find($expired['players'],fn(array$p):bool=>$p['club_key']===$human&&$p['age']>=18&&App\Domain\Football\ContractClock::isExpired($expired,$p));if($player===null){throw new RuntimeException('Actual expired senior absent.');}$key=$player['player_key'];$playerIndex=array_find_key($expired['players'],fn(array$p):bool=>$p['player_key']===$key);
    $low=['action'=>'renew','arguments'=>['player_key'=>$key,'weekly_wage_minor_units'=>1,'years'=>1,'signing_fee_minor_units'=>0]];
    $framed=[['path'=>['calendar','friendly_match_reports',0,'frames'],'value'=>$frames]];
    $run('renew-reject-then-explicit-agree','expired',$framed,[$low,['action'=>'renew','arguments'=>['player_key'=>$key,'years'=>2,'terms_mode'=>'explicit-current-quote']]]);
    $run('renew-three-rejections-final-release','expired',[],[$low,$low,$low,['action'=>'renew','arguments'=>$low['arguments'],'expected_error'=>DomainException::class]]);
    $run('expired-explicit-release-keeps-prior-attempt','expired',[],[$low,['action'=>'release-expired-player','arguments'=>['player_key'=>$key]]]);
    $trials=$normal['living']['youth']['trialists'];if(count($trials)!==4){throw new RuntimeException('Actual four academy prospects absent.');}
    $run('academy-four-explicit-choices','normal',[],[['action'=>'retain-trialist','arguments'=>['trialist_key'=>$trials[0]['trialist_key']]],['action'=>'sign-trialist','arguments'=>['trialist_key'=>$trials[1]['trialist_key']]],['action'=>'release-trialist','arguments'=>['trialist_key'=>$trials[2]['trialist_key']]],['action'=>'release-trialist','arguments'=>['trialist_key'=>$trials[3]['trialist_key']]]]);
    $ops=[['id'=>'invalid-years-before-low-wage','changes'=>[],'action'=>'renew','arguments'=>['player_key'=>$key,'weekly_wage_minor_units'=>1,'years'=>0,'signing_fee_minor_units'=>0],'error'=>InvalidArgumentException::class],['id'=>'unexpired-senior','changes'=>[['path'=>['players',$playerIndex,'contract','expires_tick'],'value'=>100]],'action'=>'renew','arguments'=>$low['arguments'],'error'=>DomainException::class],['id'=>'youth-contract-target','changes'=>[['path'=>['players',$playerIndex,'age'],'value'=>17]],'action'=>'renew','arguments'=>$low['arguments'],'error'=>DomainException::class],['id'=>'nonowned-senior','changes'=>[['path'=>['players',$playerIndex,'club_key'],'value'=>1]],'action'=>'release-expired-player','arguments'=>['player_key'=>$key],'error'=>DomainException::class],['id'=>'stale-player','changes'=>[],'action'=>'release-expired-player','arguments'=>['player_key'=>999999],'error'=>DomainException::class]];
    foreach($ops as$o){$run($o['id'],'expired',$o['changes'],[['action'=>$o['action'],'arguments'=>$o['arguments'],'expected_error'=>$o['error']]]);}
    $run('accepted-terms-but-no-available-fee-funds','expired',[...$framed,['path'=>['economy','cash_minor_units'],'value'=>0],['path'=>['economy','transfer_budget_minor_units'],'value'=>0]],[['action'=>'renew','arguments'=>['player_key'=>$key,'years'=>1,'terms_mode'=>'explicit-current-quote'],'expected_error'=>DomainException::class]]);
    $run('academy-ended-continue-rejected','normal',[['path'=>['living','youth','trialists',0,'trial_matches_remaining'],'value'=>0]],[['action'=>'retain-trialist','arguments'=>['trialist_key'=>$trials[0]['trialist_key']],'expected_error'=>DomainException::class]]);
    $run('academy-no-pending-review','normal',[['path'=>['living','youth','trialists',0,'review_pending'],'value'=>false]],[['action'=>'sign-trialist','arguments'=>['trialist_key'=>$trials[0]['trialist_key']],'expected_error'=>DomainException::class]]);
    $run('academy-corrupt-review-flag','normal',[['path'=>['living','youth','trialists',0,'review_pending'],'value'=>0]],[['action'=>'release-trialist','arguments'=>['trialist_key'=>$trials[0]['trialist_key']],'expected_error'=>UnexpectedValueException::class]]);
    $changes=[];$count=0;foreach($normal['players']as$i=>$p){if($p['club_key']===$human&&$count++<10){$changes[]=['path'=>['players',$i,'age'],'value'=>17];}}
    $run('academy-under18-limit10','normal',$changes,[['action'=>'sign-trialist','arguments'=>['trialist_key'=>$trials[0]['trialist_key']],'expected_error'=>DomainException::class]]);
    $owned=array_values(array_filter($normal['players'],fn(array$p):bool=>$p['club_key']===$human));$players=$normal['players'];$next=max(array_column($players,'player_key'))+1;
    for($i=count($owned);$i<35;$i++){$copy=$owned[0];$copy['player_key']=$next++;$copy['age']=25;$copy['name']='Controlled roster capacity '.$i;$players[]=$copy;}
    $run('academy-overall-squad-limit35','normal',[['path'=>['players'],'value'=>$players]],[['action'=>'sign-trialist','arguments'=>['trialist_key'=>$trials[0]['trialist_key']],'expected_error'=>DomainException::class]]);
    $offers=array_values(array_filter($normal['economy']['incoming_offers'],fn(array$o):bool=>$o['status']==='pending'&&!($o['reviewed']??false)));if($offers===[]){throw new RuntimeException('Actual pending offer absent.');}
    $reviewWorld=$normal['economy']['incoming_offers'];$first=$offers[0];$reviewWorld[0]['reviewed']=false;
    $targetPlayer=array_find($normal['players'],fn(array$p):bool=>$p['player_key']===$first['player_key']);$destination=$container->make(App\Domain\Football\TransferDestination::class);$buyer=array_find_key($normal['clubs'],fn(array$c):bool=>$c['club_key']!==$first['club_key']&&$destination->playerWillConsider($normal,$targetPlayer,$c['club_key']));if(!is_int($buyer)){throw new RuntimeException('Actual second eligible buyer absent.');}
    $second=$first;$second['offer_key']='controlled-second-offer';$second['club_key']=$buyer;unset($second['reviewed']);$reviewWorld[]=$second;
    $changes=[['path'=>['economy','incoming_offers'],'value'=>$reviewWorld]];$keys=array_column(array_filter($reviewWorld,fn(array$o):bool=>$o['status']==='pending'&&!($o['reviewed']??false)),'offer_key');
    $run('keep-offers-open-then-stale-and-zero-rejected','normal',$changes,[['action'=>'keep-offers-open','arguments'=>['offer_keys'=>$keys]],['action'=>'keep-offers-open','arguments'=>['offer_keys'=>$keys],'expected_error'=>DomainException::class],['action'=>'keep-offers-open','arguments'=>['offer_keys'=>[]],'expected_error'=>InvalidArgumentException::class]]);
    $run('keep-open-incomplete-batch','normal',$changes,[['action'=>'keep-offers-open','arguments'=>['offer_keys'=>[$keys[0]]],'expected_error'=>DomainException::class]]);
    $run('keep-open-stale-key','normal',$changes,[['action'=>'keep-offers-open','arguments'=>['offer_keys'=>[$keys[0],'missing-offer']],'expected_error'=>DomainException::class]]);
    $eleven=[];for($i=0;$i<11;$i++){$offer=$first;$offer['offer_key']='controlled-batch-'.$i;unset($offer['reviewed']);$eleven[]=$offer;}
    $run('keep-open-unsupported-over10','normal',[['path'=>['economy','incoming_offers'],'value'=>$eleven]],[['action'=>'keep-offers-open','arguments'=>['offer_keys'=>array_slice(array_column($eleven,'offer_key'),0,10)],'expected_error'=>DomainException::class]]);
    $bad=$reviewWorld;$bad[0]['reviewed']=0;$run('keep-open-corrupt-reviewed-flag','normal',[['path'=>['economy','incoming_offers'],'value'=>$bad]],[['action'=>'keep-offers-open','arguments'=>['offer_keys'=>$keys],'expected_error'=>UnexpectedValueException::class]]);
    foreach(get_declared_classes()as$class){if(!str_starts_with($class,'App\\')){continue;}$file=realpath((new ReflectionClass($class))->getFileName());if(!is_string($file)||!str_starts_with($file,$root.'/web/backend/app/')){throw new RuntimeException('Source class outside pinned root.');}$oracle['source_pins'][substr($file,strlen($root)+1)]=hash_file('sha256',$file);}
    ksort($oracle['source_pins'],SORT_STRING);$oracle['aftermath_capture_source_sha256']=CHOICE_D_TOOL_SHA;$oracle['capture_boundary']='Actual pure methods and target/batch guards on copy; publish only successful return; no parent DB/Application/account/HTTP or remote identity/receipt';$oracle['input_guard_context']='Renew terms use actual ClubDecisionIntent private integer predicate; keep-open1..10 matches source app contract while bare batch permitszero. No canonical identity is created.';
    if(choiceProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==CHOICE_ORACLE_COMMIT||choiceProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Oracle source fence changed.');}
    return ['schema_version'=>1,'oracle'=>$oracle,'country_catalogue'=>$catalogue,'contexts'=>$contexts,'cases'=>$cases];
}
try{$options=getopt('',['oracle-root:','output:','verify']);$root=isset($options['oracle-root'])?realpath($options['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required pinned --oracle-root.');}$output=$options['output']??dirname(__DIR__,2).'/fixtures/local-choices007/club-choices-v1.json';$fixture=choiceCapture($root);$bytes=json_encode($fixture,JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE|JSON_THROW_ON_ERROR)."\n";if(array_key_exists('verify',$options)){if(!is_file($output)||!hash_equals(hash('sha256',$bytes),hash_file('sha256',$output))){throw new RuntimeException('Choice fixture mismatch.');}}elseif(!is_dir(dirname($output))||file_put_contents($output,$bytes)!==strlen($bytes)){throw new RuntimeException('Cannot write requested fixture.');}echo json_encode(['result'=>array_key_exists('verify',$options)?'verified':'captured','sha256'=>hash('sha256',$bytes),'bytes'=>strlen($bytes),'cases'=>count($fixture['cases']),'source_pins'=>count($fixture['oracle']['source_pins']),'peak_memory_bytes'=>memory_get_peak_usage(true)],JSON_THROW_ON_ERROR)."\n";}catch(Throwable$error){fwrite(STDERR,$error::class.': '.$error->getMessage()."\n");exit(1);}
