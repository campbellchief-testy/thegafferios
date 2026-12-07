<?php
// Pure constructed-row probe: no database, engine, HTTP or head repair.
require $argv[1].'/web/backend/vendor/autoload.php';
use App\Application\Careers\MatchReceiptService;
use App\Domain\Football\Match\MatchIntentCanonicalizer;
use App\Domain\Football\Match\MatchReportIdentity;
use App\Infrastructure\Persistence\SnapshotCodec;
use App\Infrastructure\Persistence\SaveMigratorRegistry;
use App\Models\Career;
use App\Models\CareerSnapshot;
$root=$argv[1];$fixtures=$argv[2];
$vector=json_decode(file_get_contents($root.'/web/contracts/match-intent-vectors.json'),true,flags:JSON_THROW_ON_ERROR)['vectors'][0];
$input=$vector['input'];$account=$input['account_id'];$id=$input['career_id'];unset($input['account_id'],$input['career_id']);
$intents=new MatchIntentCanonicalizer;$intent=$intents->canonicalize($account,$id,$input);
$report=json_decode(file_get_contents($fixtures.'/reports/seed-36896.json'),true,flags:JSON_THROW_ON_ERROR);$report['report_version']=2;
$identity=new MatchReportIdentity;$effect=$identity->project($report,0,19);$codec=new SnapshotCodec;$service=new MatchReceiptService($codec,$intents,$identity,new SaveMigratorRegistry);
$career=new Career;$career->forceFill(['id'=>$id,'user_id'=>$account,'game_data_version'=>'fixture-v1']);
$metadata=['schema_version'=>1,'family'=>'career-match','account_id'=>$account,'career_id'=>$id,'operation_id'=>$input['operation_id'],'intent_sha256'=>$intent['intent_sha256'],'canonical_intent'=>$intent['canonical'],'expected_version'=>3,'result_version'=>4,'completed_at'=>'2026-12-07T20:00:00.000000Z','effect'=>$effect];
$base=['schema_version'=>1,'game_data_version'=>'fixture-v1','state'=>['football'=>['clubs'=>[0=>['name'=>$report['home_club']],19=>['name'=>$report['away_club']]],'calendar'=>['friendly_match_reports'=>[$report],'friendly_results'=>[['home_club_key'=>0,'away_club_key'=>19,'home_goals'=>$report['home_goals'],'away_goals'=>$report['away_goals']]]]]],'match_operation'=>$metadata];
$cases=['valid'=>$base,'missing_game_data'=>$base,'changed_game_data'=>$base,'unsupported_matching_schema'=>$base];unset($cases['missing_game_data']['game_data_version']);$cases['changed_game_data']['game_data_version']='different-v9';$cases['unsupported_matching_schema']['schema_version']=65535;
$result=[];
foreach($cases as $name=>$envelope){$row=new CareerSnapshot;$row->forceFill([...$codec->encode($envelope),'career_id'=>$id,'kind'=>'autosave','idempotency_key'=>$service->key($input['operation_id']),'generation'=>4,'schema_version'=>$envelope['schema_version']]);$row->syncOriginal();try{$r=$service->completed($career,$input['operation_id'],$row);$result[$name]=$r['status'];}catch(Throwable $e){$result[$name]=get_class($e);}}
echo json_encode($result,JSON_PRETTY_PRINT|JSON_THROW_ON_ERROR)."\n";
