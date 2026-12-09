<?php

declare(strict_types=1);
/** Unselected development-only actual-source oracle. No gameplay, account, database or network. */
const DOMESTIC_REVISION = '3bb0dc5576841afe3cd68cf4910514b552dc1c67';
const DOMESTIC_WORLD_SHA = 'c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123';
const DOMESTIC_MAX_FILE = 100_000_000;
const DOMESTIC_PROTECTED = [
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


function domesticGit(string $root, array $args): string
{
    $p = proc_open(['git', '--no-optional-locks', '-C', $root, ...$args], [0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']], $pipes);
    if (!is_resource($p)) { throw new RuntimeException('Cannot inspect immutable source.'); }
    fclose($pipes[0]); $text=stream_get_contents($pipes[1]); stream_get_contents($pipes[2]); fclose($pipes[1]); fclose($pipes[2]);
    if (proc_close($p)!==0 || !is_string($text)) { throw new RuntimeException('Immutable source inspection failed.'); }
    return trim($text);
}
function domesticFence(string $repo, string $root): array
{
    if (domesticGit($root,['rev-parse','HEAD'])!==DOMESTIC_REVISION || domesticGit($root,['status','--porcelain','--untracked-files=no'])!=='') { throw new RuntimeException('Oracle root is not clean at PHP3bb.'); }
    $pins = DOMESTIC_PROTECTED;
    foreach ($pins as $path=>$sha) { if (!is_file($repo.'/'.$path) || hash_file('sha256',$repo.'/'.$path)!==$sha) { throw new RuntimeException('Protected selected source changed: '.$path); } }
    $source = [
        'web/backend/app/Domain/Football/CupScheduler.php'=>'abaaa63d45d634bd2dfe97e1942fb5378e5efb1b52f39f7150a508ef4d156b68',
        'web/backend/app/Domain/Football/ClubRecords.php'=>'6fd1c23d14bd038f4d06287cd6323ac3942ce7d5a541ffdf3fbd9d9903ff534f',
        'web/backend/app/Domain/Football/SeededRandom.php'=>'077744ccf94c7574e382305506dde2de770b3e01eb5cb3c72c591d59302cb6b8',
        'web/backend/app/Infrastructure/Persistence/SnapshotCodec.php'=>'7a2caa705e848f9a62ea4e74d66dd456af69d81dff34660d64ca89ae25d53d99',
    ];
    foreach ($source as $path=>$sha) { if (!is_file($root.'/'.$path) || hash_file('sha256',$root.'/'.$path)!==$sha) { throw new RuntimeException('Actual PHP rule/codec source changed.'); } }
    return $source;
}
function domesticHash(array $world, App\Infrastructure\Persistence\SnapshotCodec $codec): string { return hash('sha256',$codec->canonicalBytes($world)); }
function domesticClone(array $world): array { return unserialize(serialize($world),['allowed_classes'=>false]); }
function domesticPatch(array &$world, array $patches): void
{
    foreach ($patches as $patch) {
        $path=$patch['path']; if ($path===[]) { throw new RuntimeException('No root replacement patch.'); }
        $leaf=array_pop($path);$target=&$world;
        foreach ($path as $key) { if (!isset($target[$key]) || !is_array($target[$key])) { throw new RuntimeException('Declared patch parent missing.'); } $target=&$target[$key]; }
        if ($patch['remove']??false) { unset($target[$leaf]); } else { $target[$leaf]=$patch['value']; }
        unset($target);
    }
}
function domesticFloats(mixed $value, App\Infrastructure\Persistence\SnapshotCodec $codec, array $path=[]): array
{
    if (is_float($value)) { return [['path'=>$path,'php_type'=>'float','ieee754_be_hex'=>bin2hex(pack('E',$value)),'canonical'=>$codec->canonicalBytes(['value'=>$value])]]; }
    $out=[];if (is_array($value)) { foreach ($value as $k=>$v) { foreach (domesticFloats($v,$codec,[...$path,$k]) as $entry) { $out[]=$entry; } } }return $out;
}
function domesticSet(array $path, mixed $value): array { return ['path'=>$path,'value'=>$value]; }
function domesticRemove(array $path): array { return ['path'=>$path,'remove'=>true]; }
function domesticComplete(array $world, string $name, bool $oneAwayNull=false): array
{
    $patches=[];foreach ($world['cups'][$name]['fixture_indexes'] as $ordinal=>$i) {
        $patches[]=domesticSet(['fixtures',$i,'home_goals'],1);
        $patches[]=domesticSet(['fixtures',$i,'away_goals'],$oneAwayNull&&$ordinal===0?null:0);
        $patches[]=domesticSet(['fixtures',$i,'winner_club_key'],$world['fixtures'][$i]['home_club_key']);
    }return $patches;
}
function domesticFinal(array $world, string $name, bool $played, int $round=6, bool $flag=true): array
{
    $i=$world['cups'][$name]['fixture_indexes'][0];$winner=$world['fixtures'][$i]['home_club_key'];
    return [domesticSet(['cups',$name,'current_round'],$round),domesticSet(['cups',$name,'fixture_indexes'],[$i]),domesticSet(['cups',$name,'byes'],[]),domesticSet(['cups',$name,'rounds'],[$round=>[$i]]),domesticSet(['fixtures',$i,'round'],$round),domesticSet(['fixtures',$i,'is_final'],$flag),domesticSet(['fixtures',$i,'date'],'1999-01-01'),domesticSet(['fixtures',$i,'home_goals'],$played?1:null),domesticSet(['fixtures',$i,'away_goals'],$played?0:null),domesticSet(['fixtures',$i,'winner_club_key'],$played?$winner:null)];
}
function domesticCase(string $id, string $context, array $patches, array $operations, string $branch): array
{
    return ['id'=>$id,'context_id'=>$context,'declared_patches'=>$patches,'operations'=>$operations,'source_branch'=>$branch,'derived_input'=>$patches!==[],'input_score_notice'=>'Any declared score/winner edits are scheduler inputs, never claimed played match outputs.'];
}
function domesticScenarios(array $custom, array $euro): array
{
    $cases=[];
    foreach (['custom0'=>$custom,'euro-nonzero'=>$euro] as $id=>$world) {
        $cases[]=domesticCase('entry-refresh-'.$id,$id,[],['refreshEntryRounds'],'actual English/nonzero-Euro entry refresh');
        $cases[]=domesticCase('append-missing-opening-'.$id,$id,[domesticRemove(['cups','FA Cup','fixture_indexes']),domesticRemove(['cups','League Cup','fixture_indexes'])],['ensureInitialDraws','ensureInitialDraws'],'missing both active draws append; repeat source ensure');
    }
    $world=$custom;$fa=$world['cups']['FA Cup']['fixture_indexes'];$lc=$world['cups']['League Cup']['fixture_indexes'];
    $cases[]=domesticCase('correct-opening-membership','custom0',[domesticSet(['fixtures',$fa[0],'home_club_key'],$world['fixtures'][$fa[0]]['away_club_key']),domesticSet(['fixtures',$fa[0],'away_club_key'],$world['fixtures'][$fa[0]]['home_club_key'])],['ensureInitialDraws'],'correct participant SET preserves existing side order');
    $cases[]=domesticCase('repair-wrong-opening-members','custom0',[domesticSet(['fixtures',$fa[0],'home_club_key'],-999),domesticSet(['fixtures',$lc[0],'away_club_key'],-998)],['ensureInitialDraws'],'replace malformed membership in place, both cups');
    $power=[domesticRemove(['cups','FA Cup','fixture_indexes']),domesticRemove(['cups','League Cup','fixture_indexes'])];
    foreach ($world['clubs'] as $i=>$club) { if ($club['division']==='English non-league') { $power[]=domesticSet(['clubs',$i,'division'],'European non-league'); } }
    foreach ($world['divisions'] as $i=>$division) { if ($division['name']==='Euro Super League') { $power[]=domesticSet(['divisions',$i,'clubs'],[]); } }
    $cases[]=domesticCase('exact-power-opening','custom0',$power,['ensureInitialDraws'],'derived 64 domestic entrants, exact power-of-two draw');
    $cases[]=domesticCase('opening-played-wrong-round','custom0',[domesticSet(['fixtures',$fa[0],'home_goals'],0),domesticSet(['fixtures',$fa[0],'home_club_key'],-999),domesticSet(['cups','League Cup','current_round'],5),domesticSet(['fixtures',$lc[0],'home_club_key'],-998)],['ensureInitialDraws'],'played FA opening and wrong-round League opening must not repair membership');
    $cases[]=domesticCase('opening-empty-wrong-count','custom0',[domesticSet(['cups','FA Cup','fixture_indexes'],[]),domesticSet(['cups','League Cup','fixture_indexes'],[$lc[0]]),domesticSet(['fixtures',$lc[0],'home_club_key'],-999)],['ensureInitialDraws'],'empty FA indexes and wrong-count League opening');
    $cases[]=domesticCase('legacy-final-and-unflagged','custom0',[...domesticFinal($world,'FA Cup',false),...domesticFinal($world,'League Cup',false,6,false)],['ensureInitialDraws'],'repair true unplayed legacy final only; remove rounds6 and add7');
    $multi=domesticFinal($world,'League Cup',false);$multi[]=domesticSet(['cups','League Cup','fixture_indexes'],array_slice($lc,0,2));
    $cases[]=domesticCase('legacy-played-and-multiple','custom0',[...domesticFinal($world,'FA Cup',true),...$multi],['ensureInitialDraws'],'played flagged final and multiple active fixture guards');
    $cases[]=domesticCase('legacy-wrong-round','custom0',[...domesticFinal($world,'FA Cup',false,5),...domesticFinal($world,'League Cup',false,5)],['ensureInitialDraws'],'wrong legacy source round never promoted');
    $mixed=[domesticSet(['calendar','season'],3),domesticSet(['fixtures',$fa[0],'home_goals'],0),...domesticComplete($world,'League Cup')];
    foreach ([...$fa,...$lc] as $i) { $mixed[]=domesticSet(['fixtures',$i,'date'],'1999-01-01'); }
    $cases[]=domesticCase('mixed-active-dates-season3','custom0',$mixed,['ensureInitialDraws'],'any unplayed FA rewrites ALL FA dates incl played; all-played League dates untouched');
    $cases[]=domesticCase('advance-incomplete-and-winner','custom0',[domesticSet(['cups','League Cup','winner'],$world['fixtures'][$lc[0]]['home_club_key']),domesticRemove(['club_records'])],['advanceCompletedRounds'],'incomplete active round blocks; already set winner does not backfill honour');
    $cases[]=domesticCase('advance-winners-and-byes','custom0',[...domesticComplete($world,'FA Cup',true),...domesticComplete($world,'League Cup')],['advanceCompletedRounds'],'home-score-only completion, winners then byes ordered, append one round per cup');
    $cases[]=domesticCase('both-final-missing-records','custom0',[...domesticFinal($world,'FA Cup',true,7),...domesticFinal($world,'League Cup',true,7),domesticRemove(['club_records'])],['advanceCompletedRounds','advanceCompletedRounds'],'both winners, all-club defaults and repeat honour dedup');
    $prepared=domesticClone($world);(new App\Domain\Football\ClubRecords)->ensure($prepared);
    $faWinner=$world['fixtures'][$fa[0]]['home_club_key'];unset($prepared['club_records'][$faWinner]['season_history']);
    $prepared['club_records'][$faWinner]['honours'][]=(int)$world['calendar']['season'].':FA Cup';$prepared['club_records'][$faWinner]['fa_cup_wins']=9;
    $cases[]=domesticCase('final-existing-honour-missing-history','custom0',[...domesticFinal($world,'FA Cup',true,7),...domesticFinal($world,'League Cup',true,7),domesticSet(['club_records'],$prepared['club_records'])],['advanceCompletedRounds'],'existing FA honour preserves9 wins; ensure repairs missing season_history; League recorded');
    return $cases;
}
function domesticCapture(string $root, string $worldFile, string $output, bool $verify): array
{
    if (PHP_INT_SIZE!==8 || ini_get('memory_limit')!=='512M') { throw new RuntimeException('Requires64bit PHP memory_limit=512M.'); }
    $repo=dirname(__DIR__,3);$source=domesticFence($repo,$root);
    if (!is_file($worldFile) || hash_file('sha256',$worldFile)!==DOMESTIC_WORLD_SHA) { throw new RuntimeException('Actual accepted WorldB input hash mismatch.'); }
    $factory=json_decode(file_get_contents($worldFile),true,flags:JSON_THROW_ON_ERROR);
    $contexts=[];foreach ([0=>'custom0',5=>'euro-nonzero'] as $i=>$id) { $case=$factory['cases'][$i];$contexts[$id]=['id'=>$id,'factory_input'=>$case['input'],'world'=>$case['expected_world'],'canonical_sha256'=>$case['canonical_sha256']]; }
    $inputOracle=$factory['oracle'];unset($factory);
    $backend=$root.'/web/backend';$lock=json_decode(file_get_contents($backend.'/composer.lock'),true,flags:JSON_THROW_ON_ERROR);$installed=json_decode(file_get_contents($backend.'/vendor/composer/installed.json'),true,flags:JSON_THROW_ON_ERROR)['packages'];$locked=array_column([...$lock['packages'],...$lock['packages-dev']],null,'name');$packages=[];
    foreach ($installed as $p) { $want=$locked[$p['name']]??null;if (!is_array($want)||$p['version']!==$want['version']||($p['source']['reference']??null)!==($want['source']['reference']??null)||($p['dist']['reference']??null)!==($want['dist']['reference']??null)) { throw new RuntimeException('Physical Composer package/lock mismatch.'); }$packages[$p['name']]=['version'=>$p['version'],'source_reference'=>$p['source']['reference']??null,'dist_reference'=>$p['dist']['reference']??null]; }
    require $backend.'/vendor/autoload.php';date_default_timezone_set('UTC');ini_set('serialize_precision','-1');
    $codec=new App\Infrastructure\Persistence\SnapshotCodec;$scheduler=new App\Domain\Football\CupScheduler(new App\Domain\Football\ClubRecords);
    foreach ($contexts as $c) { if (domesticHash($c['world'],$codec)!==$c['canonical_sha256']) { throw new RuntimeException('Actual source input canonical hash mismatch.'); } }
    $scenarios=domesticScenarios($contexts['custom0']['world'],$contexts['euro-nonzero']['world']);
    if (!is_dir(dirname($output))) { throw new RuntimeException('Output parent missing.'); }
    $candidate=tempnam(dirname($output),'.domestic014-');if ($candidate===false) { throw new RuntimeException('Cannot allocate complete output.'); }$stream=fopen($candidate,'wb');if ($stream===false) { throw new RuntimeException('Cannot open candidate.'); }
    $write=function(mixed $v)use($stream):void { $bytes=json_encode($v,JSON_THROW_ON_ERROR|JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES);if(fwrite($stream,$bytes)!==strlen($bytes)){throw new RuntimeException('Incomplete oracle write.');} };
    $metrics=[];$steps=0;
    try {
        fwrite($stream,'{"schema_version":1,"contexts":');$write(array_values($contexts));fwrite($stream,',"cases":[');
        foreach ($scenarios as $ordinal=>$scenario) {
            $world=domesticClone($contexts[$scenario['context_id']]['world']);domesticPatch($world,$scenario['declared_patches']);
            $inputWorld=$world;$row=$scenario;unset($row['operations']);$row['input_world_sha256']=domesticHash($world,$codec);$row['steps']=[];
            foreach ($scenario['operations'] as $operation) {
                $before=domesticHash($world,$codec);$returned=$scheduler->{$operation}($world);$floats=domesticFloats($world,$codec);
                $row['steps'][]=['operation'=>$operation,'before_world_sha256'=>$before,'expected_return'=>$returned,'expected_world'=>$world,'world_sha256'=>domesticHash($world,$codec),'float_paths'=>$floats,'float_count'=>count($floats)];$steps++;
            }
            // Same complete reconstructed-case shape the Swift runner will decode; reject before publishing any fixture.
            $caseBytes=json_encode(['input_world'=>$inputWorld,...$row],JSON_THROW_ON_ERROR|JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES);
            if(strlen($caseBytes)>16_777_216){throw new RuntimeException('Complete reconstructed case exceeds existing16MiB value limit; no publish or cap increase.');}
            $caseWidth=strlen($caseBytes);unset($caseBytes,$inputWorld);
            if ($ordinal>0) { fwrite($stream,','); }$write($row);$metrics[]=['id'=>$row['id'],'steps'=>count($row['steps']),'complete_case_bytes'=>$caseWidth];unset($row,$world);gc_collect_cycles();
            if (ftell($stream)>DOMESTIC_MAX_FILE) { throw new RuntimeException('Complete oracle exceeds existing100MB file limit; request exact data-only partitions, no publish or trimming.'); }
        }
        fwrite($stream,'],"predicates":');$predicates=[];
        foreach (['FA Cup','League Cup','European Cup',"Cup Winners' Cup",'UEFA Cup','Premier League','Unknown'] as $name) {
            foreach ([6,7,'7','7.9','7e0',null] as $round) { foreach ([true,false,1,'1'] as $flag) { $fixture=['competition'=>$name,'round'=>$round,'is_final'=>$flag];$predicates[]=['fixture'=>$fixture,'is_final'=>$scheduler->isFinal($fixture),'is_watchable_final'=>$scheduler->isWatchableFinal($fixture)]; } }
        }
        $write($predicates);fwrite($stream,',"reserved":');$reserved=[];
        foreach ([0,1,3] as $season) { foreach (['FA Cup','League Cup','Unknown'] as $name) { $world=domesticClone($contexts['custom0']['world']);$world['calendar']['season']=$season;$before=domesticHash($world,$codec);$value=$scheduler->reservedRounds($world,$name);if(domesticHash($world,$codec)!==$before){throw new RuntimeException('Source read mutated its input.');}$reserved[]=['season'=>$season,'competition'=>$name,'expected'=>$value]; } }$write($reserved);
        foreach (get_declared_classes() as $class) { if(!str_starts_with($class,'App\\')){continue;}$path=realpath((new ReflectionClass($class))->getFileName());if(!is_string($path)||!str_starts_with($path,$backend.'/app/')){throw new RuntimeException('App class outside immutable root.');}$source[substr($path,strlen($root)+1)]=hash_file('sha256',$path); }
        ksort($source,SORT_STRING);ksort($packages,SORT_STRING);
        $oracle=['php_revision'=>DOMESTIC_REVISION,'php_version'=>PHP_VERSION,'php_int_size'=>PHP_INT_SIZE,'source_pins'=>$source,'capture_tool_sha256'=>hash_file('sha256',__FILE__),'input_world_fixture_sha256'=>DOMESTIC_WORLD_SHA,'accepted_world_input_oracle'=>$inputOracle,'composer_lock_sha256'=>hash_file('sha256',$backend.'/composer.lock'),'autoload_sha256'=>hash_file('sha256',$backend.'/vendor/autoload.php'),'installed_json_sha256'=>hash_file('sha256',$backend.'/vendor/composer/installed.json'),'packages'=>$packages,'protected_selected_base'=>'639c70a637db2b733920e89edf790f37b9fbdae4','protected_selected_pins'=>DOMESTIC_PROTECTED,'boundary'=>'Only actual CupScheduler public methods and ClubRecords ensure/cupWinner on immutable accepted or declared-derived full worlds; no game simulation/clock/weekly/account/database/network. Complete preworld reconstructs from full context plus exact patches, validated by canonical hash; full expected postworlds preserved.'];
        domesticFence($repo,$root);fwrite($stream,',"oracle":');$write($oracle);fwrite($stream,"}\n");fflush($stream);fclose($stream);$stream=null;
        $size=filesize($candidate);if($size>DOMESTIC_MAX_FILE){throw new RuntimeException('Complete oracle exceeds existing100MB limit; no publication.');}$sha=hash_file('sha256',$candidate);
        if($verify){if(!is_file($output)||hash_file('sha256',$output)!==$sha){throw new RuntimeException('Oracle mismatch; original output unchanged.');}}elseif(!rename($candidate,$output)){throw new RuntimeException('Cannot publish complete oracle.');}
        return ['result'=>$verify?'verified':'captured','sha256'=>$sha,'bytes'=>$size,'cases'=>$metrics,'steps'=>$steps,'predicate_cases'=>count($predicates),'reserved_cases'=>count($reserved),'peak_memory_bytes'=>memory_get_peak_usage(true)];
    } finally { if(is_resource($stream)){fclose($stream);}if(is_file($candidate)){unlink($candidate);} }
}
try {
    $options=getopt('',['oracle-root:','world-fixture:','output:','verify']);$root=isset($options['oracle-root'])?realpath($options['oracle-root']):false;if($root===false){throw new InvalidArgumentException('Required immutable --oracle-root.');}
    $repo=dirname(__DIR__,3);$world=$options['world-fixture']??$repo.'/fixtures/local-world002/worldfactory-v1.json';$output=$options['output']??__DIR__.'/domestic-cup-oracle.json';
    echo json_encode(domesticCapture($root,$world,$output,array_key_exists('verify',$options)),JSON_THROW_ON_ERROR)."\n";
} catch(Throwable $error) { fwrite(STDERR,$error::class.': '.$error->getMessage()."\n");exit(1); }
