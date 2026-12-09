<?php

declare(strict_types=1);
/** Unselected developer-only oracle. No installed game or private profile is read. */
const NEXT_ORACLE_COMMIT='3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const NEXT_SELECTED_BASE='f0023b6129313cbd2d15d7cce95a5c982ffe6827';
const NEXT_WORLD_TOOL_SHA='4030a4a1ea01934a0d8aa75fe6e65f252a2d344dc57ba165c5b9f49c23d02a99';
const NEXT_D_HELPER_SHA='8b89cfd06efdad3d61ea15c71d16bc745fdc7a2940fa10f5948d4a2ed7a1ea36';
const NEXT_SELECTED_PINS=[
    'app/apple/LocalController/LocalActionPlan.swift'=>'2901007a05d8721ef99c8aa96b92a8eea4959d8891d0f847341212de670e9c60',
    'app/apple/LocalController/LocalContinuationRules.swift'=>'4cb075481a45a5693a02884e6ca0408a7b9ddbba87d8223d4a1d56ceebbe17d2',
    'app/apple/LocalController/LocalGameController.swift'=>'78cdf595fb780fa1bc9f811f34da308f380cc1197a1028089d38962a1aed77e4',
    'app/apple/LocalController/LocalSnapshotAssembler.swift'=>'219c601be33b8551d9fede5d5ff5aaf08e4011cb21d0fd45023f38efa8fd8f72',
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
    'app/apple/LocalGameEngine/LocalStore/LocalGameStore.swift'=>'937e1e057fbf45e8d0bf9f0df66683e545728f7efc6d330de929aea2b3881974',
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
    'app/apple/TheGaffer/LocalAppleAuthorization.swift'=>'fb7238a7dfae87dd9a8c7ad3e471b2fe16182afa97ec34072c8c12d64321fde7',
    'app/apple/TheGaffer/LocalBridgeRequest.swift'=>'54ea19ee693a62e148b5c0d3fae08ec7be3c47759a806ecdb35a04718ca563c2',
    'app/apple/TheGaffer/LocalGameStoragePolicy.swift'=>'e265379f096aa39209e6258ba4ff6da9bbf9f41c7792901776141e6d03e535e3',
    'app/apple/TheGaffer/LocalGameWebBridge.swift'=>'dbc223846a289284d0277a54a7340195c94155d1cd6420bfe367d90ad27b7ca7',
    'app/apple/TheGaffer/LocalNativeConnection.swift'=>'23e416dd830a8b8ad45bc8a455a3887a6719119da83da1a1273dd8ac0852cad8',
    'app/apple/TheGaffer/LocalNativeIdentity.swift'=>'ecf6e9fff05032aa34783f7979ff88c51d238b9e3743b5e7e9a48b6a9111c7cb',
    'app/apple/TheGaffer/LocalRuleManifest.swift'=>'09eea6563d2e6a66425f86949190a6b16e12fe1163123d3ed729b174cc71a7b7',
    'app/apple/TheGaffer/TheGafferApp.swift'=>'1707184257fccbc4343b20472d0d1cd64dab622abc003e74d67048b99608328c',
    'app/apple/TheGaffer/LocalProtectedOpen.c'=>'9e31ec9d0ffd6c70935b7fcdb8031bf130e9f5c05842d4aae803495ffff59297',
    'app/apple/TheGaffer/LocalProtectedOpen.h'=>'26a4ad405b072f317412f4ae6101cfcf70f15ffae8b6db629dafbc1f93226c22',
    'app/apple/LocalRulesInputs.xcfilelist'=>'4baea3b280ea5e60f841f10e416bbc7bfd65aabea878fc7762be204f0d499033',
    'app/apple/TheGaffer.xcodeproj/project.pbxproj'=>'e6c9500079e6c4c92c8c2ee9d0d25e9d69d9325ede4eafe4fbc078718f388c61',
];
function aftermathProcess(array $arguments): string
{
    $process = proc_open($arguments, [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
    if (! is_resource($process)) {
        throw new RuntimeException('Cannot start controlled oracle process.');
    }
    fclose($pipes[0]);
    $stdout = stream_get_contents($pipes[1]);
    stream_get_contents($pipes[2]);
    fclose($pipes[1]);
    fclose($pipes[2]);
    if (proc_close($process) !== 0 || ! is_string($stdout)) {
        throw new RuntimeException('Controlled oracle process failed; no trace/body emitted.');
    }

    return trim($stdout);
}

function aftermathHash(array $value, App\Infrastructure\Persistence\SnapshotCodec $codec): string
{
    return hash('sha256', $codec->canonicalBytes($value));
}

function aftermathDatabase(): array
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

function aftermathService(Illuminate\Container\Container $container, App\Application\Careers\SnapshotService $snapshots): App\Application\Careers\PlayMatchService
{
    $container->instance(App\Application\Careers\SnapshotService::class, $snapshots);
    $reflection = new ReflectionClass(App\Application\Careers\PlayMatchService::class);
    $service = $reflection->newInstanceWithoutConstructor();
    foreach ([
        'snapshots' => $snapshots,
        'matches' => $container->make(App\Domain\Football\Match\SpatialMatchEngine::class),
        'seasons' => $container->make(App\Domain\Football\SeasonEngine::class),
        'projector' => new App\Domain\Football\TimelineProjector,
        'living' => $container->make(App\Domain\Football\LivingCareerEngine::class),
        'cups' => $container->make(App\Domain\Football\CupScheduler::class),
        'europe' => new App\Domain\Football\EuropeanCompetitionScheduler,
        'confidence' => new App\Domain\Football\SquadConfidence,
        'economy' => $container->make(App\Application\Careers\EconomyService::class),
        'development' => new App\Domain\Football\Match\PostMatchDevelopment,
        'stadiums' => new App\Domain\Football\Match\StadiumPresentation,
    ] as $property => $dependency) {
        $reflection->getProperty($property)->setValue($service, $dependency);
    }
    // The unkeyed branch must never touch the deliberately uninitialized protocol dependencies.
    return $service;
}

function aftermathFloats(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec, array $path = []): array
{
    if (is_float($value)) {
        return [['path' => $path, 'php_type' => 'float', 'ieee754_be_hex' => bin2hex(pack('E', $value)), 'canonical' => $codec->canonicalBytes(['value' => $value])]];
    }
    $rows = [];
    if (is_array($value)) {
        foreach ($value as $key => $child) {
            $rows = [...$rows, ...aftermathFloats($child, $codec, [...$path, $key])];
        }
    }
    return $rows;
}

function nextClone(array $world):array
{
    $copy=unserialize(serialize($world),['allowed_classes'=>false]);if(!is_array($copy)||$copy!==$world){throw new RuntimeException('Controlled copy changed rule data.');}return $copy;
}
function nextProtect(string $repo):void
{
    foreach(NEXT_SELECTED_PINS as$path=>$sha){if(!is_file($repo.'/'.$path)||!hash_equals($sha,hash_file('sha256',$repo.'/'.$path))){throw new RuntimeException('Selected source changed: '.$path);}}
}
function nextPrefixes(array $world,App\Infrastructure\Persistence\SnapshotCodec $codec):array
{
    $rows=[];foreach($world['calendar']['friendly_results']??[]as$slot=>$result){$report=$world['calendar']['friendly_match_reports'][$slot]??null;if(!is_array($report)){throw new RuntimeException('Retained source report missing.');}$rows[]=['slot'=>$slot,'result_sha256'=>aftermathHash($result,$codec),'report_sha256'=>aftermathHash($report,$codec)];}return $rows;
}
function nextAssertPrefix(array $before,array $after):void
{
    if(array_slice($after,0,count($before))!==$before){throw new RuntimeException('Existing friendly prefix changed.');}
}
function nextCommit(App\Application\Careers\SnapshotService $snapshots,App\Models\Career $career,array $world,string $key):array
{
    $snapshots->commit($career,['football'=>$world],'autosave',(int)$career->optimistic_version,$key);return $snapshots->load($career)['football'];
}
function nextChoices(array $world,int $round,App\Application\Careers\SnapshotService $snapshots,App\Models\Career $career,Illuminate\Container\Container $container,App\Infrastructure\Persistence\SnapshotCodec $codec):array
{
    $economy=$container->make(App\Application\Careers\EconomyService::class);$living=$container->make(App\Domain\Football\LivingCareerEngine::class);$pending=new App\Domain\Football\ClubDecisionProjection;$batch=new App\Domain\Football\OfferReviewProjection;$actions=[];$initial=$world;
    $apply=function(string $operation,array $args)use(&$world,&$actions,$round,$snapshots,$career,$economy,$living,$pending,$batch,$codec):void{
        $before=$world;$prefix=nextPrefixes($before,$codec);$beforeHash=aftermathHash($before,$codec);$slots=array_fill(0,11,null);$slots[8]=$operation;$slots[9]=$args['player_key']??$args['trialist_key']??null;
        switch($operation){
            case 'release-expired-player':$pending->pendingTarget($world,$slots);$economy->applyContractDecision($world,['operation'=>$operation,...$args]);break;
            case 'retain-trialist':$pending->pendingTarget($world,$slots);$living->retainTrialist($world,$args['trialist_key']);break;
            case 'release-trialist':$pending->pendingTarget($world,$slots);$living->releaseTrialist($world,$args['trialist_key']);break;
            case 'keep-offers-open':$keys=$args['offer_keys'];if(count($keys)<1||count($keys)>10){throw new RuntimeException('Explicit review batch unsupported.');}$batch->batch($world,$keys);$economy->applyOfferReview($world,$keys);break;
            default:throw new RuntimeException('Unknown explicit test choice.');
        }
        $world=nextCommit($snapshots,$career,$world,'controlled-choice-'.$round.'-'.count($actions));nextAssertPrefix($prefix,nextPrefixes($world,$codec));
        $actions[]=['operation'=>$operation,'arguments'=>$args,'before_world_sha256'=>$beforeHash,'after_world_sha256'=>aftermathHash($world,$codec),'outcome'=>$operation==='release-expired-player'?($world['economy']['last_contract_outcome']??null):null];
    };
    // A declared test-user schedule, not an automatic runtime choice policy.
    $expired=array_values(array_filter($world['players'],fn(array$p):bool=>$p['club_key']===$world['human_club_key']&&$p['age']>=18&&App\Domain\Football\ContractClock::isExpired($world,$p)));
    foreach($expired as$p){$apply('release-expired-player',['player_key'=>$p['player_key']]);}
    $reviews=array_values(array_filter($world['living']['youth']['trialists'],fn(array$t):bool=>$t['review_pending']===true));
    foreach($reviews as$t){$operation=$round<3?'retain-trialist':'release-trialist';$apply($operation,['trialist_key'=>$t['trialist_key']]);}
    $keys=array_column(array_filter($world['economy']['incoming_offers'],fn(array$o):bool=>$o['status']==='pending'&&!($o['reviewed']??false)),'offer_key');
    if($keys!==[]){$apply('keep-offers-open',['offer_keys'=>array_values($keys)]);}
    $stillExpired=array_filter($world['players'],fn(array$p):bool=>$p['club_key']===$world['human_club_key']&&$p['age']>=18&&App\Domain\Football\ContractClock::isExpired($world,$p));
    $stillReviews=array_filter($world['living']['youth']['trialists'],fn(array$t):bool=>$t['review_pending']===true);
    if($stillExpired!==[]||$stillReviews!==[]){throw new RuntimeException('Explicit test choices did not resolve real required queues.');}
    return ['before_world_sha256'=>aftermathHash($initial,$codec),'actions'=>$actions,'expected_world'=>$world,'world_sha256'=>aftermathHash($world,$codec)];
}
function nextCaptureCase(array $factoryCase,$stream,bool $comma,App\Infrastructure\Persistence\SnapshotCodec $codec):array
{
    [$container,$database]=aftermathDatabase();
    try{
        $world=$factoryCase['expected_world'];$initialHash=aftermathHash($world,$codec);if($initialHash!==$factoryCase['canonical_sha256']){throw new RuntimeException('Fresh world hash mismatch.');}
        $snapshots=new App\Application\Careers\SnapshotService($codec,new App\Infrastructure\Persistence\SaveMigratorRegistry);$container->instance(App\Application\Careers\SnapshotService::class,$snapshots);
        $career=new App\Models\Career;$career->forceFill(['user_id'=>1,'name'=>'Controlled four-friendly oracle','club_name'=>$world['clubs'][$world['human_club_key']]['name'],'game_data_version'=>$world['game_data_version'],'base_seed'=>$world['base_seed']])->save();
        $head=new App\Models\CareerHead;$head->forceFill(['career_id'=>$career->getKey()])->save();$world=nextCommit($snapshots,$career,$world,'controlled-initial');
        $service=aftermathService($container,$snapshots);$seasons=$container->make(App\Domain\Football\SeasonEngine::class);$economy=$container->make(App\Application\Careers\EconomyService::class);$fixtureMethod=new ReflectionMethod($service,'friendlyFixture');
        $competitiveHash=aftermathHash(['fixtures'=>$world['fixtures'],'tables'=>$world['tables']],$codec);
        if($comma){fwrite($stream,',');}$start=['id'=>$factoryCase['id'],'input'=>$factoryCase['input'],'initial_world'=>$world,'initial_world_sha256'=>aftermathHash($world,$codec),'scenario'=>'Actual four friendlies; separate weekly then explicit senior-release/academy-continue(first3)-release(last)/KeepOpen test actions; not runtime auto-policy'];
        $opening=json_encode($start,JSON_THROW_ON_ERROR|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE);fwrite($stream,substr($opening,0,-1).',"rounds":[');unset($start,$opening);
        $metrics=[];
        for($slot=0;$slot<4;$slot++){
            $world=$snapshots->load($career)['football'];$before=nextClone($world);$prefixBefore=nextPrefixes($before,$codec);$selectionWorld=nextClone($before);$selection=$seasons->selection($selectionWorld,$before['human_club_key']);
            if(aftermathHash($selectionWorld,$codec)!==aftermathHash($before,$codec)){throw new RuntimeException('Human source selection unexpectedly mutated input.');}
            $index=$slot-4;$fixture=$fixtureMethod->invoke($service,$before,$index);if(!is_array($fixture)){throw new RuntimeException('Actual next fixture missing.');}
            $seed=App\Application\Careers\SeededMatchKey::forFriendly((int)$before['base_seed'],$slot);$public=$service->play($career,$index,$selection,'full',(int)$career->optimistic_version);
            $post=$snapshots->load($career)['football'];$compact=$post['calendar']['friendly_match_reports'][$slot];$side=$fixture['home_club_key']===$before['human_club_key']?'home':'away';
            if(($compact['live_management']['side']??null)!==$side||$compact['live_management']['lineup']!==$selection['starting']||$public['fixture_index']!==$index||$public['competition_round']!==$fixture['round']){throw new RuntimeException('Actual managed side/selection/report binding mismatch.');}
            $postPrefix=nextPrefixes($post,$codec);nextAssertPrefix($prefixBefore,$postPrefix);
            $weeklyWorld=nextClone($post);$weeklyReturn=$economy->processWeeklyTick($weeklyWorld);$weeklyWorld=nextCommit($snapshots,$career,$weeklyWorld,'controlled-weekly-'.$slot);$weeklyPrefix=nextPrefixes($weeklyWorld,$codec);nextAssertPrefix($postPrefix,$weeklyPrefix);
            $choices=nextChoices(nextClone($weeklyWorld),$slot,$snapshots,$career,$container,$codec);$final=$choices['expected_world'];$finalPrefix=nextPrefixes($final,$codec);nextAssertPrefix($postPrefix,$finalPrefix);
            if(aftermathHash(['fixtures'=>$final['fixtures'],'tables'=>$final['tables']],$codec)!==$competitiveHash){throw new RuntimeException('Friendly flow changed competitive fixtures/tables.');}
            $floatPaths=[];foreach(['post_match'=>$post,'public'=>$public,'compact'=>$compact,'post_weekly'=>$weeklyWorld,'weekly_return'=>$weeklyReturn,'post_choices'=>$final]as$kind=>$value){$floatPaths[$kind]=aftermathFloats($value,$codec);}
            $record=['slot'=>$slot,'fixture_index'=>$index,'actual_fixture'=>$fixture,'match_seed'=>$seed,'human_side'=>$side,'selection'=>$selection,'before_world_sha256'=>aftermathHash($before,$codec),'expected_post_match_world'=>$post,'post_match_sha256'=>aftermathHash($post,$codec),'expected_public'=>$public,'public_sha256'=>aftermathHash($public,$codec),'expected_compact'=>$compact,'compact_sha256'=>aftermathHash($compact,$codec),'weekly'=>['before_world_sha256'=>aftermathHash($post,$codec),'expected_return'=>$weeklyReturn,'expected_world'=>$weeklyWorld,'world_sha256'=>aftermathHash($weeklyWorld,$codec)],'choices'=>$choices,'retained_prefix_hashes'=>['before'=>$prefixBefore,'post_match'=>$postPrefix,'post_weekly'=>$weeklyPrefix,'post_choices'=>$finalPrefix],'float_paths'=>$floatPaths,'float_count'=>array_sum(array_map('count',$floatPaths)),'observed'=>['clocks'=>['match_tick'=>$final['calendar']['tick'],'contract_tick'=>$final['calendar']['contract_tick'],'week'=>$final['calendar']['week'],'market_tick'=>$final['economy']['market_tick']],'managed_matches_played'=>$final['managed_matches_played'],'friendly_results'=>count($final['calendar']['friendly_results']),'public_frames'=>count($public['frames']),'public_actions'=>count($public['timeline']),'final_seed'=>$public['final_seed'],'competitive_fixture_table_sha256'=>$competitiveHash]];
            if($slot>0){fwrite($stream,',');}$bytes=json_encode($record,JSON_THROW_ON_ERROR|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE);if(fwrite($stream,$bytes)!==strlen($bytes)){throw new RuntimeException('Short streamed round write.');}
            $metrics[]=['slot'=>$slot,'index'=>$index,'human_side'=>$side,'score'=>[$public['home_goals'],$public['away_goals']],'frames'=>count($public['frames']),'actions'=>count($public['timeline']),'choices'=>count($choices['actions']),'float_count'=>$record['float_count']];
            unset($world,$before,$selectionWorld,$selection,$fixture,$public,$post,$compact,$weeklyWorld,$choices,$final,$record,$bytes,$floatPaths);gc_collect_cycles();
        }
        $world=$snapshots->load($career)['football'];$tail='],"final_world_sha256":'.json_encode(aftermathHash($world,$codec)).',"final_retained_prefix_hashes":'.json_encode(nextPrefixes($world,$codec),JSON_THROW_ON_ERROR).'}';fwrite($stream,$tail);
        if(count($world['calendar']['friendly_results'])!==4||array_any($world['fixtures'],fn(array$f):bool=>$f['home_goals']!==null)){throw new RuntimeException('Actual final friendly/competitive boundary invalid.');}
        return ['id'=>$factoryCase['id'],'human_club_key'=>$world['human_club_key'],'rounds'=>$metrics,'source_snapshot_count'=>$database->getConnection()->table('career_snapshots')->count()];
    }finally{$database->getDatabaseManager()->disconnect();}
}
function nextCapture(string $root,string $output,bool $verify):array
{
    if(PHP_INT_SIZE!==8||ini_get('memory_limit')!=='512M'){throw new RuntimeException('Requires64-bit PHP512M.');}
    $repo=dirname(__DIR__,3);nextProtect($repo);
    if(aftermathProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==NEXT_ORACLE_COMMIT||aftermathProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Immutable PHP source fence mismatch.');}
    $worldTool=$repo.'/app/tools/capture_local_world_oracles.php';$helper=$repo.'/app/tools/capture_local_aftermath_oracles.php';if(hash_file('sha256',$worldTool)!==NEXT_WORLD_TOOL_SHA||hash_file('sha256',$helper)!==NEXT_D_HELPER_SHA){throw new RuntimeException('Reviewed source generation/bootstrap changed.');}
    $dir=sys_get_temp_dir().'/gaffer-nextfriendly-'.bin2hex(random_bytes(8));if(!mkdir($dir,0700)){throw new RuntimeException('Cannot allocate scratch.');}$stream=null;$candidate=null;
    try{
        $fresh=$dir.'/fresh.json';aftermathProcess([PHP_BINARY,'-d','memory_limit=512M',$worldTool,'--oracle-root='.$root,'--output='.$fresh]);$data=json_decode(file_get_contents($fresh),true,flags:JSON_THROW_ON_ERROR);unlink($fresh);$oracle=$data['oracle'];$inputs=[];
        foreach([0,5]as$index){$case=$data['cases'][$index];if($case['expected_world']===null||($index===5&&$case['expected_world']['human_club_key']===0)){throw new RuntimeException('Actual chosen factory world unavailable.');}$path=$dir.'/input-'.$index.'.json';file_put_contents($path,json_encode($case,JSON_THROW_ON_ERROR|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE));$inputs[]=$path;}unset($data,$case);
        require $root.'/web/backend/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');$codec=new App\Infrastructure\Persistence\SnapshotCodec;
        if(!is_dir(dirname($output))){throw new RuntimeException('Output parent missing.');}$candidate=tempnam(dirname($output),'.nextfriendly-');if($candidate===false){throw new RuntimeException('Cannot allocate atomic output.');}$stream=fopen($candidate,'wb');if($stream===false){throw new RuntimeException('Cannot open output.');}fwrite($stream,'{"schema_version":1,"cases":[');$metrics=[];
        foreach($inputs as$i=>$path){$case=json_decode(file_get_contents($path),true,flags:JSON_THROW_ON_ERROR);$metrics[]=nextCaptureCase($case,$stream,$i>0,$codec);unset($case);gc_collect_cycles();}
        foreach(get_declared_classes()as$class){if(!str_starts_with($class,'App\\')){continue;}$file=realpath((new ReflectionClass($class))->getFileName());if(!is_string($file)||!str_starts_with($file,$root.'/web/backend/app/')){throw new RuntimeException('App class outside immutable source.');}$oracle['source_pins'][substr($file,strlen($root)+1)]=hash_file('sha256',$file);}
        ksort($oracle['source_pins'],SORT_STRING);$oracle['capture_boundary']='Actual unkeyed PlayMatchService sequential4friendlies, distinct actual weekly ticks and explicit test-user choices; guarded memory-only developer snapshots, no accounts/network/wallet/remote gameplay authority';$oracle['selected_source_base']=NEXT_SELECTED_BASE;$oracle['selected_source_pins']=NEXT_SELECTED_PINS;$oracle['world_capture_source_sha256']=NEXT_WORLD_TOOL_SHA;$oracle['D_bootstrap_source_sha256']=NEXT_D_HELPER_SHA;$oracle['runtime_icu_version']=INTL_ICU_VERSION;$oracle['runtime_icu_data_version']=defined('INTL_ICU_DATA_VERSION')?INTL_ICU_DATA_VERSION:null;
        nextProtect($repo);if(aftermathProcess(['git','--no-optional-locks','-C',$root,'rev-parse','HEAD'])!==NEXT_ORACLE_COMMIT||aftermathProcess(['git','--no-optional-locks','-C',$root,'status','--porcelain','--untracked-files=no'])!==''){throw new RuntimeException('Immutable PHP source changed.');}
        fwrite($stream,'],"oracle":'.json_encode($oracle,JSON_THROW_ON_ERROR|JSON_UNESCAPED_SLASHES|JSON_UNESCAPED_UNICODE)."}\n");fflush($stream);fclose($stream);$stream=null;$sha=hash_file('sha256',$candidate);$size=filesize($candidate);
        if($verify){if(!is_file($output)||!hash_equals($sha,hash_file('sha256',$output))){throw new RuntimeException('Four-friendly fixture mismatch.');}}elseif(!rename($candidate,$output)){throw new RuntimeException('Cannot publish completed oracle.');}
        return ['result'=>$verify?'verified':'captured','sha256'=>$sha,'bytes'=>$size,'cases'=>$metrics,'source_pins'=>count($oracle['source_pins']),'protected_selected_files'=>count(NEXT_SELECTED_PINS),'peak_memory_bytes'=>memory_get_peak_usage(true)];
    }finally{if(is_resource($stream)){fclose($stream);}if(is_string($candidate)&&is_file($candidate)){unlink($candidate);}foreach(glob($dir.'/*')?:[]as$path){unlink($path);}rmdir($dir);}
}
try{$options=getopt('',['oracle-root:','output:','verify']);$root=isset($options['oracle-root'])?realpath($options['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required immutable --oracle-root.');}$output=$options['output']??__DIR__.'/next-friendly-oracle.json';echo json_encode(nextCapture($root,$output,array_key_exists('verify',$options)),JSON_THROW_ON_ERROR)."\n";}catch(Throwable$e){fwrite(STDERR,$e::class.': '.$e->getMessage()."\n");exit(1);}
