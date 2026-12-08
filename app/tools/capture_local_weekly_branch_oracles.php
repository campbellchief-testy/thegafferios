<?php

declare(strict_types=1);

/** Development-only real weekly branches; never a local-game dependency. */
const WEEKLY_BRANCH_COMMIT='3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const WEEKLY_AFTERMATH_TOOL_SHA='8b89cfd06efdad3d61ea15c71d16bc745fdc7a2940fa10f5948d4a2ed7a1ea36';
function weeklyBranchProcess(array $args): string
{
    $p=proc_open($args,[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes);
    if(!is_resource($p)){throw new RuntimeException('Cannot start controlled source process.');}
    fclose($pipes[0]);$out=stream_get_contents($pipes[1]);stream_get_contents($pipes[2]);fclose($pipes[1]);fclose($pipes[2]);
    if(proc_close($p)!==0||!is_string($out)){throw new RuntimeException('Controlled source process failed; trace suppressed.');}return trim($out);
}
function weeklyBranchHash(array $value,App\Infrastructure\Persistence\SnapshotCodec $codec): string{return hash('sha256',$codec->canonicalBytes($value));}
function weeklyBranchFloats(mixed $value,App\Infrastructure\Persistence\SnapshotCodec $codec,array $path=[]): array
{
    if(is_float($value)){return [['path'=>$path,'php_type'=>'float','ieee754_be_hex'=>bin2hex(pack('E',$value)),'canonical'=>$codec->canonicalBytes(['value'=>$value])]];}
    $rows=[];if(is_array($value)){foreach($value as $key=>$child){$rows=[...$rows,...weeklyBranchFloats($child,$codec,[...$path,$key])];}}return $rows;
}
function weeklyBranchSet(array &$world,array &$mutations,array $path,mixed $value,bool $remove=false): void
{
    $mutations[]=$remove?['path'=>$path,'remove'=>true]:['path'=>$path,'value'=>$value];$node=&$world;$key=array_pop($path);
    foreach($path as $segment){if(!isset($node[$segment])||!is_array($node[$segment])){throw new RuntimeException('Declared branch input path is not an array.');}$node=&$node[$segment];}
    if($remove){unset($node[$key]);}else{$node[$key]=$value;}unset($node);
}
function weeklyBranchCapture(string $root): array
{
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64-bit PHP512M.');}
    $tool=__DIR__.'/capture_local_aftermath_oracles.php';if(hash_file('sha256',$tool)!==WEEKLY_AFTERMATH_TOOL_SHA){throw new RuntimeException('Reviewed D capture changed.');}
    $temp=tempnam(sys_get_temp_dir(),'gaffer-weekly-source-');if($temp===false){throw new RuntimeException('Cannot allocate controlled scratch.');}
    try{weeklyBranchProcess([PHP_BINARY,'-d','memory_limit=512M',$tool,'--oracle-root='.$root,'--output='.$temp]);$d=json_decode(file_get_contents($temp),true,flags:JSON_THROW_ON_ERROR);}finally{unlink($temp);}
    $oracle=$d['oracle'];if($oracle['commit']!==WEEKLY_BRANCH_COMMIT){throw new RuntimeException('Unexpected source revision.');}
    $contexts=[];foreach([0,2] as $index){$contexts[]=['id'=>$d['cases'][$index]['id'],'world'=>$d['cases'][$index]['expected_post_match_world'],'sha256'=>$d['cases'][$index]['post_match_sha256']];}unset($d);
    require $root.'/web/backend/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');
    $container=new Illuminate\Container\Container;$reflection=new ReflectionClass(App\Application\Careers\EconomyService::class);$service=$reflection->newInstanceWithoutConstructor();
    foreach(['incomingInterest'=>App\Domain\Football\IncomingTransferInterest::class,'computerTransfers'=>App\Domain\Football\ComputerTransferMarket::class,'transferDestinations'=>App\Domain\Football\TransferDestination::class] as $property=>$class){$reflection->getProperty($property)->setValue($service,$container->make($class));}
    // snapshots deliberately uninitialized: this pure method must never access remote persistence.
    $ensure=$reflection->getMethod('ensureEconomy');$codec=new App\Infrastructure\Persistence\SnapshotCodec;$cases=[];
    foreach(['monthly-interest','chairman-support','wage-forced-sale','overdraft-auto-sale','model1-null-defaults-ledger-cap','allocation-reduced','allocation-injected'] as $id){
        $context=$contexts[$id==='model1-null-defaults-ledger-cap'?1:0];$world=$context['world'];
        $ensure->invokeArgs($service,[&$world]);$normalizedHash=weeklyBranchHash($world,$codec);$mutations=[];$human=$world['human_club_key'];
        $set=function(array $path,mixed $value)use(&$world,&$mutations):void{weeklyBranchSet($world,$mutations,$path,$value);};
        $remove=function(array $path)use(&$world,&$mutations):void{weeklyBranchSet($world,$mutations,$path,null,true);};
        $set(['economy','chairman_support','next_review_tick'],100);
        if($id==='monthly-interest'){$set(['economy','market_tick'],3);$set(['economy','cash_minor_units'],-600000000);}
        if($id==='chairman-support'){
            $set(['economy','market_tick'],1);$set(['economy','cash_minor_units'],-600000000);$set(['economy','chairman_support','next_review_tick'],2);
            $set(['living','board','chairman_profile','wealth'],'Mega rich');$set(['living','board','chairman_profile','ambition'],100);$set(['living','board','chairman_profile','prudence'],0);
        }
        if($id==='wage-forced-sale'){
            $set(['economy','cash_minor_units'],5000000000);$set(['economy','wage_budget_minor_units'],1);$set(['economy','budget_review','over_budget_weeks'],100);
            foreach($world['players'] as $index=>$player){if($player['club_key']===$human){$set(['players',$index,'listed'],false);}}
        }
        if($id==='overdraft-auto-sale'){
            $set(['economy','market_tick'],1);$set(['economy','cash_minor_units'],-$world['economy']['overdraft_limit_minor_units']-500000000);$set(['economy','wage_budget_minor_units'],10000000000);
            $eligible=array_values(array_filter($world['players'],fn(array $p):bool=>$p['club_key']===$human&&$p['age']>=18));
            usort($eligible,fn(array $a,array $b):int=>App\Domain\Football\PlayerValuation::forPlayer($b)<=>App\Domain\Football\PlayerValuation::forPlayer($a));$player=$eligible[0];
            $buyers=array_keys(array_filter($world['clubs'],fn(array $club):bool=>$container->make(App\Domain\Football\TransferDestination::class)->playerWillConsider($world,$player,$club['club_key'])));
            if($buyers===[]){throw new RuntimeException('No actual eligible buyer for branch input.');}
            $set(['economy','incoming_offers'],[['offer_key'=>'controlled-overdraft-offer','player_key'=>$player['player_key'],'club_key'=>$buyers[0],'amount_minor_units'=>App\Domain\Football\PlayerValuation::forPlayer($player),'status'=>'pending']]);
        }
        if($id==='model1-null-defaults-ledger-cap'){
            $set(['economy','financial_model_version'],1);$set(['economy','cash_minor_units'],100000000);$set(['economy','market_tick'],1);
            foreach(['base_wage_budget_minor_units','budget_allocations','free_agent_negotiations','last_interest_report','computer_transfers','overdraft_review','chairman_support','transfer_history'] as $field){$set(['economy',$field],null);}
            $set(['economy','ledger'],array_map(fn(int $i):array=>['tick'=>0,'category'=>'controlled-history','amount_minor_units'=>0,'balance_minor_units'=>100000000,'description'=>'Explicit zero-amount historical input '.$i],range(1,270)));
            $playerIndex=array_find_key($world['players'],fn(array $p):bool=>$p['club_key']===$human&&$p['age']>=18);
            foreach(['weekly_wage_minor_units','promised_role','renewal_cooldown_until_tick'] as $field){$set(['players',$playerIndex,'contract',$field],null);}
            $set(['players',$playerIndex,'listed'],null);$set(['players',$playerIndex,'transfer_history'],null);
            if($world['economy']['free_agents']!==[]){$set(['economy','free_agents',0,'compensation_minor_units'],123456);}
            $set(['economy','pending_bids'],[['player_key'=>$world['players'][20]['player_key'],'player_name'=>$world['players'][20]['name'],'amount_minor_units'=>1000000,'market_tick'=>0,'status'=>'contract_pending','rejection_reason'=>null,'minimum_weekly_wage_minor_units'=>100000,'minimum_signing_fee_minor_units'=>650000,'agent_fee_minor_units'=>50000,'reputation_concern'=>false,'requested_years'=>3,'recommended_promised_role'=>'Squad player']]);
        }
        if(in_array($id,['allocation-reduced','allocation-injected'],true)){
            $set(['economy','cash_minor_units'],0);$set(['economy','transfer_budget_minor_units'],100000000);$set(['economy','wage_budget_minor_units'],10000000000);$remove(['economy','budget_review','transfer_allocation_funded']);
            if($id==='allocation-reduced'){$set(['clubs',$human,'reputation'],'Minnow');$set(['clubs',$human,'chairman_profile','ambition'],0);$set(['clubs',$human,'chairman_profile','prudence'],100);}
        }
        $input=$world;$preHash=weeklyBranchHash($input,$codec);$returned=$service->processWeeklyTick($world);
        $categories=array_column($returned['entries'],'category');$changedOwners=[];$beforePlayers=array_column($input['players'],null,'player_key');
        foreach($world['players'] as $player){if($player['club_key']!==$beforePlayers[$player['player_key']]['club_key']){$changedOwners[]=['player_key'=>$player['player_key'],'before'=>$beforePlayers[$player['player_key']]['club_key'],'after'=>$player['club_key']];}}
        $required=match($id){'monthly-interest'=>'overdraft-interest','chairman-support'=>'chairman-contribution','wage-forced-sale'=>'forced-player-sale','overdraft-auto-sale'=>'chairman-player-sale','allocation-reduced'=>'board-budget-reduction','allocation-injected'=>'chairman-cash-injection',default=>null};
        $branchEntries=$required===null?[]:array_values(array_filter($world['economy']['ledger'],fn(array $e):bool=>$e['category']===$required));
        $priorBranchEntries=$required===null?[]:array_values(array_filter($input['economy']['ledger'],fn(array $e):bool=>$e['category']===$required));
        if($required!==null&&count($branchEntries)<=count($priorBranchEntries)){throw new RuntimeException('Actual input did not exercise declared branch: '.$id);}
        if($id==='model1-null-defaults-ledger-cap'&&($world['economy']['financial_model_version']!==2||count($world['economy']['ledger'])!==260)){throw new RuntimeException('Actual model/default/cap branch not exercised.');}
        $floats=['world'=>weeklyBranchFloats($world,$codec),'finance'=>weeklyBranchFloats($returned,$codec)];
        $cases[]=['id'=>$id,'input'=>['world'=>$input,'source_context_id'=>$context['id'],'source_post_match_sha256'=>$context['sha256'],'source_normalization'=>'actual private EconomyService.ensureEconomy on fresh post-match copy','normalized_world_sha256'=>$normalizedHash,'declared_mutations'=>$mutations],'pre_world_sha256'=>$preHash,'expected_world'=>$world,'canonical_sha256'=>weeklyBranchHash($world,$codec),'expected_finance'=>$returned,'finance_sha256'=>weeklyBranchHash($returned,$codec),'float_paths'=>$floats,'float_count'=>array_sum(array_map('count',$floats)),'observed'=>['categories'=>$categories,'full_ledger_categories'=>array_column($world['economy']['ledger'],'category'),'new_required_branch_entries'=>array_slice($branchEntries,count($priorBranchEntries)),'changed_owners'=>$changedOwners,'ledger_count'=>count($world['economy']['ledger']),'financial_model_version'=>$world['economy']['financial_model_version'],'market_tick'=>$world['economy']['market_tick'],'chairman_support'=>$world['economy']['chairman_support'],'allocation_decision'=>$world['economy']['budget_review']['transfer_allocation_decision']??null]];
        unset($world,$input);
    }
    foreach(get_declared_classes() as $class){if(!str_starts_with($class,'App\\')){continue;}$file=realpath((new ReflectionClass($class))->getFileName());if(!is_string($file)||!str_starts_with($file,$root.'/web/backend/app/')){throw new RuntimeException('App source outside pinned root.');}$oracle['source_pins'][substr($file,strlen($root)+1)]=hash_file('sha256',$file);}
    ksort($oracle['source_pins'],SORT_STRING);$oracle['aftermath_capture_source_sha256']=WEEKLY_AFTERMATH_TOOL_SHA;$oracle['capture_boundary']='Plain Container and actual pure EconomyService methods; parent has no DB/Application/account/network; unchanged D subprocess uses guarded memory-only developer scaffolding';
    if(weeklyBranchProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==WEEKLY_BRANCH_COMMIT||weeklyBranchProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Oracle source fence changed.');}
    return ['schema_version'=>1,'oracle'=>$oracle,'cases'=>$cases];
}
try{
    $options=getopt('',['oracle-root:','output:','verify']);$root=isset($options['oracle-root'])?realpath($options['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required --oracle-root pinned checkout.');}
    $output=$options['output']??dirname(__DIR__,2).'/fixtures/local-economy006/weekly-branches-v1.json';$fixture=weeklyBranchCapture($root);$bytes=json_encode($fixture,JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE|JSON_THROW_ON_ERROR)."\n";
    if(array_key_exists('verify',$options)){if(!is_file($output)||!hash_equals(hash('sha256',$bytes),hash_file('sha256',$output))){throw new RuntimeException('Weekly branch fixture mismatch.');}}
    elseif(!is_dir(dirname($output))||file_put_contents($output,$bytes)!==strlen($bytes)){throw new RuntimeException('Cannot write requested fixture.');}
    echo json_encode(['result'=>array_key_exists('verify',$options)?'verified':'captured','sha256'=>hash('sha256',$bytes),'bytes'=>strlen($bytes),'cases'=>count($fixture['cases']),'source_pins'=>count($fixture['oracle']['source_pins']),'peak_memory_bytes'=>memory_get_peak_usage(true)],JSON_THROW_ON_ERROR)."\n";
}catch(Throwable $error){fwrite(STDERR,$error::class.': '.$error->getMessage()."\n");exit(1);}
