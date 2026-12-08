<?php

declare(strict_types=1);
/** Development-only actual persisted-copy projections; never a gameplay dependency. */
const PROJECTION_COMMIT='3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const PROJECTION_WORLD_TOOL_SHA='4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99';
const PROJECTION_D_SHA='4fae5e14e61b0be8625884108fb3206229ef1acdc8616be4ba36210823800ad7';
const PROJECTION_CHOICES_SHA='dab62971f071ebdb3343b2f98252ec52890151929c4b088bcd67b0744a0f46de';
const PROJECTION_JSON=JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE|JSON_PRESERVE_ZERO_FRACTION|JSON_THROW_ON_ERROR;
// The only global path adapter, fixed to the actual read-only oracle's resources.
if(!function_exists('resource_path')) {
    function resource_path($path='') { return $GLOBALS['projection_resource_root'].($path===''?'':'/'.$path); }
}
function projectionProcess(array $args): string
{
    $p=proc_open($args,[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes);if(!is_resource($p)){throw new RuntimeException('Cannot start controlled source process.');}
    fclose($pipes[0]);$out=stream_get_contents($pipes[1]);stream_get_contents($pipes[2]);fclose($pipes[1]);fclose($pipes[2]);if(proc_close($p)!==0||!is_string($out)){throw new RuntimeException('Controlled source process failed; trace suppressed.');}return trim($out);
}
function projectionHash(array $value,App\Infrastructure\Persistence\SnapshotCodec $codec):string{return hash('sha256',$codec->canonicalBytes($value));}
function projectionFloats(mixed $value,App\Infrastructure\Persistence\SnapshotCodec $codec,array $path=[]):array
{
    if(is_float($value)){return [['path'=>$path,'php_type'=>'float','ieee754_be_hex'=>bin2hex(pack('E',$value)),'json'=>json_encode($value,JSON_THROW_ON_ERROR),'canonical'=>$codec->canonicalBytes(['value'=>$value])]];}
    $rows=[];if(is_array($value)){foreach($value as$key=>$child){$rows=[...$rows,...projectionFloats($child,$codec,[...$path,$key])];}}return $rows;
}
function projectionDatabase(): array
{
    $container = new Illuminate\Container\Container;
    $container->instance('config', new Illuminate\Config\Repository(['database' => ['connections' => []]]));
    Illuminate\Container\Container::setInstance($container);
    Illuminate\Support\Facades\Facade::clearResolvedInstances();
    Illuminate\Support\Facades\Facade::setFacadeApplication($container);
    $database = new Illuminate\Database\Capsule\Manager($container);
    $database->addConnection(['driver' => 'sqlite', 'database' => ':memory:', 'prefix' => '', 'foreign_key_constraints' => true]);
    $database->setAsGlobal();
    $database->bootEloquent();
    $connection = $database->getConnection();
    if ($connection->getConfig('database') !== ':memory:' || $connection->getPdo()->getAttribute(PDO::ATTR_DRIVER_NAME) !== 'sqlite') {
        throw new RuntimeException('Oracle requires fresh SQLite :memory: only.');
    }
    foreach ($connection->select('PRAGMA database_list') as $entry) {
        if ($entry->file !== '') {
            throw new RuntimeException('Filesystem-backed database forbidden.');
        }
    }
    $container->instance('db', $database->getDatabaseManager());
    $schema = $connection->getSchemaBuilder();
    $schema->create('careers', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->id();
        $table->unsignedBigInteger('user_id'); // Synthetic control identifier; no account exists.
        $table->string('name');
        $table->string('club_name');
        $table->integer('season')->default(1);
        $table->integer('game_week')->default(1);
        $table->bigInteger('balance_minor')->default(0);
        $table->integer('save_schema_version')->default(1);
        $table->unsignedBigInteger('optimistic_version')->default(0);
        $table->string('game_data_version');
        $table->bigInteger('base_seed');
        $table->timestamp('last_played_at')->nullable();
        $table->timestamps();
    });
    $schema->create('career_snapshots', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->id();
        $table->unsignedBigInteger('career_id');
        $table->string('kind');
        $table->unsignedBigInteger('generation');
        $table->integer('schema_version');
        $table->string('compression');
        $table->unsignedBigInteger('uncompressed_length');
        $table->string('checksum');
        $table->binary('payload');
        $table->string('idempotency_key')->nullable();
        $table->timestamp('created_at')->nullable();
        $table->unique(['career_id', 'generation']);
        $table->unique(['career_id', 'idempotency_key']);
    });
    $schema->create('career_heads', function (Illuminate\Database\Schema\Blueprint $table): void {
        $table->unsignedBigInteger('career_id')->primary();
        $table->unsignedBigInteger('current_snapshot_id')->nullable();
        $table->unsignedBigInteger('previous_snapshot_id')->nullable();
        $table->unsignedBigInteger('optimistic_version')->default(0);
        $table->string('recovery_status')->default('healthy');
        $table->timestamps();
    });
    $names = array_values(array_filter(array_map(fn ($entry): string => $entry->name, $connection->select("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name")), fn (string $name): bool => ! str_starts_with($name, 'sqlite_')));
    if ($names !== ['career_heads', 'career_snapshots', 'careers']) {
        throw new RuntimeException('Unexpected oracle database table.');
    }

    return [$container, $database];
}


/** Raw binary payload/timestamp rows are compared internally, never exported as unstable hashes. */
function projectionRows(Illuminate\Database\Capsule\Manager $db): string
{
    $rows=[];foreach(['careers','career_heads','career_snapshots']as$table){$key=$table==='career_heads'?'career_id':'id';$rows[$table]=array_map(fn($r):array=>(array)$r,$db->getConnection()->table($table)->orderBy($key)->get()->all());}return hash('sha256',serialize($rows));
}
function projectionAdapters(Illuminate\Container\Container $container):void
{
    $identity=(object)['controlled_projection_identity'=>true];
    $gate=new Illuminate\Auth\Access\Gate($container,fn()=>$identity);
    $gate->guessPolicyNamesUsing(fn()=>[]); // Controlled view-only test predicate, not production account policy acceptance.
    $gate->before(fn($user,string $ability)=>$ability==='view'?null:false);
    $gate->define('view',fn($user,$subject):bool=>$user===$identity&&$subject instanceof App\Models\Career&&(int)$subject->user_id===1);
    $container->instance(Illuminate\Contracts\Auth\Access\Gate::class,$gate);
    $factory=(new ReflectionClass(Illuminate\Routing\ResponseFactory::class))->newInstanceWithoutConstructor();
    $container->instance(Illuminate\Contracts\Routing\ResponseFactory::class,$factory);
}
function projectionInput(string $directory,string $id,array $world,string $origin,string $stage,string $expectedHash,App\Infrastructure\Persistence\SnapshotCodec $codec):array
{
    if(projectionHash($world,$codec)!==$expectedHash){throw new RuntimeException('Actual source input hash mismatch: '.$id);}
    $path=$directory.'/'.$id.'.json';$bytes=json_encode(['id'=>$id,'input'=>['world'=>$world,'origin'=>$origin,'stage'=>$stage],'source_world_sha256'=>$expectedHash],PROJECTION_JSON);
    if(file_put_contents($path,$bytes)!==strlen($bytes)){throw new RuntimeException('Cannot stage controlled input.');}return ['id'=>$id,'path'=>$path];
}
function projectionPrepare(string $root,string $directory,App\Infrastructure\Persistence\SnapshotCodec $codec):array
{
    $tool=__DIR__.'/capture_local_world_oracles.php';if(hash_file('sha256',$tool)!==PROJECTION_WORLD_TOOL_SHA){throw new RuntimeException('Reviewed WorldFactory CLI changed.');}
    $fresh=$directory.'/fresh-worlds.json';projectionProcess([PHP_BINARY,'-d','memory_limit=512M',$tool,'--oracle-root='.$root,'--output='.$fresh]);
    $generated=json_decode(file_get_contents($fresh),true,flags:JSON_THROW_ON_ERROR);unlink($fresh);$oracle=$generated['oracle'];if($oracle['commit']!==PROJECTION_COMMIT){throw new RuntimeException('Unexpected source revision.');}
    $inputs=[];$baseHashes=[];foreach([0,1]as$index){$r=$generated['cases'][$index];$id=$index===0?'pre-custom':'pre-existing';$baseHashes[$index]=$r['canonical_sha256'];$inputs[]=projectionInput($directory,$id,$r['expected_world'],'actual fresh WorldFactory CLI:'.$r['id'],'pre-friendly',$r['canonical_sha256'],$codec);}unset($generated,$r);
    $dPath=dirname(__DIR__,2).'/fixtures/local-aftermath004/aftermath-weekly-v1.json';if(hash_file('sha256',$dPath)!==PROJECTION_D_SHA){throw new RuntimeException('Committed D fixture changed.');}
    $d=json_decode(file_get_contents($dPath),true,flags:JSON_THROW_ON_ERROR);
    foreach([0,1]as$i){if($d['cases'][$i]['base_world_sha256']!==$baseHashes[$i]){throw new RuntimeException('Fresh generation differs from committed D base.');}}
    foreach([['post-friendly',0,'expected_post_match_world','post_match_sha256','post-friendly'],['post-weekly',0,'expected_post_weekly_world','post_weekly_sha256','post-weekly'],['expired-post-weekly',2,'expected_post_weekly_world','post_weekly_sha256','post-weekly-expired']]as[$id,$i,$field,$hash,$stage]){$r=$d['cases'][$i];$inputs[]=projectionInput($directory,$id,$r[$field],'committed actual D:'.$r['id'],$stage,$r[$hash],$codec);}unset($d,$r);
    $choicePath=dirname(__DIR__,2).'/fixtures/local-choices007/club-choices-v1.json';if(hash_file('sha256',$choicePath)!==PROJECTION_CHOICES_SHA){throw new RuntimeException('Committed choices fixture changed.');}
    $choices=json_decode(file_get_contents($choicePath),true,flags:JSON_THROW_ON_ERROR);
    foreach([['post-renewal-agreed','renew-reject-then-explicit-agree',1],['post-final-release','renew-three-rejections-final-release',2],['post-youth-signing','academy-four-explicit-choices',1],['post-keep-open','keep-offers-open-then-stale-and-zero-rejected',0]]as[$id,$caseId,$stepIndex]){
        $case=array_find($choices['cases'],fn(array$c):bool=>$c['id']===$caseId);$s=$case['steps'][$stepIndex]??null;
        if(!is_array($s)||$s['error_class']!==null||!is_array($s['expected_world'])){throw new RuntimeException('Selected actual successful choice missing.');}
        $inputs[]=projectionInput($directory,$id,$s['expected_world'],'committed actual choice:'.$caseId.':step'.$stepIndex,'post-choice',$s['committed_world_sha256'],$codec);
    }unset($choices,$case,$s);
    return [$inputs,$oracle];
}
function projectionCase(array $record,App\Infrastructure\Persistence\SnapshotCodec $codec):array
{
    [$container,$db]=projectionDatabase();projectionAdapters($container);
    try{
        $snapshots=new App\Application\Careers\SnapshotService($codec,new App\Infrastructure\Persistence\SaveMigratorRegistry);$container->instance(App\Application\Careers\SnapshotService::class,$snapshots);
        $supplied=$record['input']['world'];$suppliedHash=projectionHash($supplied,$codec);$career=new App\Models\Career;
        $career->forceFill(['user_id'=>1,'name'=>'Controlled projection oracle','club_name'=>$supplied['clubs'][$supplied['human_club_key']]['name'],'season'=>$supplied['calendar']['season'],'game_week'=>$supplied['calendar']['week'],'game_data_version'=>$supplied['game_data_version'],'base_seed'=>$supplied['base_seed']])->save();
        $head=new App\Models\CareerHead;$head->forceFill(['career_id'=>$career->getKey()])->save();$snapshot=$snapshots->commit($career,['football'=>$supplied],'autosave',0,'controlled-projection-input');
        $loaded=$snapshots->load($career)['football'];$loadedHash=projectionHash($loaded,$codec);if($loadedHash!==$suppliedHash){throw new RuntimeException('Canonical Snapshot input changed game values.');}
        if(!Illuminate\Support\Facades\Gate::allows('view',$career)||Illuminate\Support\Facades\Gate::allows('update',$career)){throw new RuntimeException('Controlled Gate is not view-only.');}
        $rowsBefore=projectionRows($db);$careerBefore=$career->getAttributes();$request=Illuminate\Http\Request::create('/controlled-projection','GET');$request->attributes->set('request_id','controlled-meta-not-exported');
        $controller=new App\Http\Controllers\Api\V1\FootballWorldController;$cups=$container->make(App\Domain\Football\CupScheduler::class);$europe=$container->make(App\Domain\Football\EuropeanCompetitionScheduler::class);
        $football=[];$methodPurity=[];
        foreach(['club','squad','divisions','fixtures','calendar']as$method){
            $response=match($method){
                'club'=>$controller->club($request,$career,$snapshots),
                'squad'=>$controller->squad($request,$career,$snapshots,$container->make(App\Domain\Football\InternationalDuty::class),$cups),
                'divisions'=>$controller->divisions($request,$career,$snapshots,$container->make(App\Domain\Football\ClubRecords::class)),
                'fixtures'=>$controller->fixtures($request,$career,$snapshots,$cups,$europe),
                'calendar'=>$controller->calendar($request,$career,$snapshots,$cups,$europe),
            };
            if($response->getStatusCode()!==200){throw new RuntimeException('Actual controller projection did not succeed.');}
            // getOriginalContent retains PHP1.0 type; getData/encoded wire JSON would erase it.
            $original=$response->getOriginalContent();if(!is_array($original)||!is_array($original['data']??null)){throw new RuntimeException('Actual DATA envelope unavailable.');}$football[$method]=$original['data'];unset($response,$original);
            if(projectionRows($db)!==$rowsBefore){throw new RuntimeException('Read projection mutated stored rows: '.$method);}$methodPurity[$method]=true;
        }
        $economy=$container->make(App\Application\Careers\EconomyService::class)->view($career);if(projectionRows($db)!==$rowsBefore){throw new RuntimeException('Economy read mutated stored rows.');}$methodPurity['economy']=true;
        $living=$container->make(App\Application\Careers\LivingCareerService::class)->view($career);if(projectionRows($db)!==$rowsBefore){throw new RuntimeException('Living read mutated stored rows.');}$methodPurity['living']=true;
        $after=$snapshots->load($career)['football'];if(projectionHash($after,$codec)!==$loadedHash||projectionRows($db)!==$rowsBefore||$career->getAttributes()!==$careerBefore||projectionHash($supplied,$codec)!==$suppliedHash){throw new RuntimeException('Read purity/world/head/career invariant failed.');}
        $expected=['football'=>$football,'economy'=>$economy,'living'=>$living];$hashes=[];$floats=[];foreach($expected as$family=>$value){$hashes[$family]=projectionHash($value,$codec);$floats[$family]=projectionFloats($value,$codec);}
        return ['id'=>$record['id'],'input'=>['world'=>$loaded,'origin'=>$record['input']['origin'],'stage'=>$record['input']['stage']],'input_sha256'=>$suppliedHash,'loaded_world_sha256'=>$loadedHash,'expected'=>$expected,'canonical_hashes'=>$hashes,'float_paths'=>$floats,'float_count'=>array_sum(array_map('count',$floats)),'stored_world_sha256_after'=>projectionHash($after,$codec),'read_purity'=>['all_seven_methods'=>$methodPurity,'input_unchanged'=>true,'raw_database_rows_unchanged'=>true,'career_attributes_unchanged'=>true,'snapshot_count'=>$db->getConnection()->table('career_snapshots')->count(),'head_generation'=>(int)$db->getConnection()->table('career_heads')->value('optimistic_version'),'payload_checksum'=>$snapshot->checksum]];
    }finally{$db->getDatabaseManager()->disconnect();}
}
function projectionCapture(string $root,string $output,bool $verify):array
{
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64-bit PHP512M.');}
    if(projectionProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==PROJECTION_COMMIT||projectionProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Oracle source fence mismatch.');}
    $GLOBALS['projection_resource_root']=$root.'/web/backend/resources';require $root.'/web/backend/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');
    $directory=sys_get_temp_dir().'/gaffer-projection-'.bin2hex(random_bytes(8));if(!mkdir($directory,0700)){throw new RuntimeException('Cannot allocate controlled scratch.');}$candidate=null;$stream=null;
    try{
        $codec=new App\Infrastructure\Persistence\SnapshotCodec;[$inputs,$oracle]=projectionPrepare($root,$directory,$codec);
        if(!is_dir(dirname($output))){throw new RuntimeException('Output parent missing.');}$candidate=tempnam(dirname($output),'.projection-candidate-');if($candidate===false){throw new RuntimeException('Cannot allocate atomic candidate.');}$stream=fopen($candidate,'wb');if($stream===false){throw new RuntimeException('Cannot write candidate.');}fwrite($stream,'{"schema_version":1,"cases":[');$count=0;$floatCounts=[];
        foreach($inputs as$entry){$record=json_decode(file_get_contents($entry['path']),true,flags:JSON_THROW_ON_ERROR);$case=projectionCase($record,$codec);$bytes=json_encode($case,PROJECTION_JSON);if($count>0){fwrite($stream,',');}if(fwrite($stream,$bytes)!==strlen($bytes)){throw new RuntimeException('Short projection write.');}$count++;$floatCounts[$case['id']]=$case['float_count'];unset($record,$case,$bytes);gc_collect_cycles();}
        foreach(get_declared_classes()as$class){if(!str_starts_with($class,'App\\')){continue;}$file=realpath((new ReflectionClass($class))->getFileName());if(!is_string($file)||!str_starts_with($file,$root.'/web/backend/app/')){throw new RuntimeException('Source class outside pinned root.');}$oracle['source_pins'][substr($file,strlen($root)+1)]=hash_file('sha256',$file);}
        ksort($oracle['source_pins'],SORT_STRING);$oracle['input_pins']=['aftermath'=>PROJECTION_D_SHA,'choices'=>PROJECTION_CHOICES_SHA];$oracle['world_capture_source_sha256']=PROJECTION_WORLD_TOOL_SHA;$oracle['capture_boundary']='Actual seven public view methods over canonical actual SnapshotService memory-only copies; controlled view-only Gate and actual JsonResponse original content, no domain replacement/Application/account/network';$oracle['response_adapter']='Constructor-free actual ResponseFactory.json; getOriginalContent DATA before wire decoding; request meta omitted';$oracle['context_tables']=['careers','career_heads','career_snapshots'];$oracle['runtime_icu_version']=INTL_ICU_VERSION;$oracle['runtime_icu_data_version']=defined('INTL_ICU_DATA_VERSION')?INTL_ICU_DATA_VERSION:null;
        if(projectionProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==PROJECTION_COMMIT||projectionProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Oracle source changed.');}
        $tail='],"oracle":'.json_encode($oracle,PROJECTION_JSON)."}\n";if(fwrite($stream,$tail)!==strlen($tail)){throw new RuntimeException('Short projection footer.');}fflush($stream);fclose($stream);$stream=null;$sha=hash_file('sha256',$candidate);$size=filesize($candidate);
        if($verify){if(!is_file($output)||!hash_equals($sha,hash_file('sha256',$output))){throw new RuntimeException('Actual public projection fixture mismatch.');}}
        elseif(!rename($candidate,$output)){throw new RuntimeException('Cannot publish complete projection fixture.');}
        return ['result'=>$verify?'verified':'captured','sha256'=>$sha,'bytes'=>$size,'cases'=>$count,'source_pins'=>count($oracle['source_pins']),'float_counts'=>$floatCounts,'peak_memory_bytes'=>memory_get_peak_usage(true)];
    }finally{if(is_resource($stream)){fclose($stream);}if(is_string($candidate)&&is_file($candidate)){unlink($candidate);}foreach(glob($directory.'/*')?:[]as$path){unlink($path);}rmdir($directory);}
}
try{$options=getopt('',['oracle-root:','output:','verify']);$root=isset($options['oracle-root'])?realpath($options['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required pinned --oracle-root.');}$output=$options['output']??dirname(__DIR__,2).'/fixtures/local-projection009/ui-projections-v1.json';echo json_encode(projectionCapture($root,$output,array_key_exists('verify',$options)),JSON_THROW_ON_ERROR)."\n";}catch(Throwable$error){fwrite(STDERR,$error::class.': '.$error->getMessage()."\n");exit(1);}
