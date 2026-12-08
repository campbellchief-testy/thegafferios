"""Controlled real-CSRF fourth-friendly HTTP proof; no native/UI/socket-loss claim."""
import argparse
from datetime import datetime, timedelta
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import traceback

BACKEND_REVISION = 'd59c10f2a995e21dd91d3c22d8e7ef18c4be3b4e'
RECEIPT_KEYS = {'schema_version','family','account_id','career_id','operation_id','intent_sha256','expected_version','result_version','status','effect','completed_at'}
EFFECT_KEYS = {'fixture_index','fixture_date','competition','competition_round','home_club_key','away_club_key','home_club','away_club','home_goals','away_goals','penalties','engine_version','final_seed','report_version','action_count','action_ids_sha256','report_identity_sha256'}
SUMMARY_KEYS = {'schema_version','representation','account_id','career_id','operation_id','intent_sha256','expected_version','result_version','effect','timeline'}
FIELDS = ['positioning','possession','passing','aggression','defence','offside','marking']
MAXIMUM = 9007199254740991


def digest(prefix, value):
    return hashlib.sha256((prefix+'\n'+json.dumps(value,ensure_ascii=True,separators=(',',':'))+'\n').encode('ascii')).hexdigest()


def strict(value, expected):
    assert type(value) is type(expected)
    if type(value) is dict:
        assert all(type(key) is str for key in value) and set(value)==set(expected)
        for key in value:
            strict(value[key],expected[key])
    elif type(value) is list:
        assert len(value)==len(expected)
        for actual,wanted in zip(value,expected):
            strict(actual,wanted)
    else:
        assert value == expected


def integer(value, minimum=0, maximum=MAXIMUM):
    assert type(value) is int and minimum <= value <= maximum


def text(value, limit=4096):
    assert type(value) is str and 0 < len(value.encode('utf-8')) <= limit


def validate_match(canonical, expected, full, receipt, summary):
    """Only recorded original intent and authenticated public evidence; no DB input."""
    assert type(canonical) is list and len(canonical)==14
    assert type(expected) is dict and set(expected)=={'home_club_key','away_club_key','home_club','away_club','fixture_date'}
    assert type(full) is dict and type(receipt) is dict and set(receipt)==RECEIPT_KEYS
    assert type(summary) is dict and set(summary)==SUMMARY_KEYS
    for key,value in {'schema_version':1,'family':'career-match','account_id':canonical[2],'career_id':canonical[3],'operation_id':canonical[4],'expected_version':canonical[5],'result_version':canonical[5]+1,'intent_sha256':digest('career-match:v1',canonical),'status':'completed'}.items():
        strict(receipt[key],value)
    for key in ['schema_version','account_id','career_id','expected_version','result_version']:
        integer(receipt[key],1)
    date=receipt['completed_at'];assert type(date) is str and re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z',date)
    assert datetime.strptime(date,'%Y-%m-%dT%H:%M:%S.%fZ').strftime('%Y-%m-%dT%H:%M:%S.%fZ')==date
    effect=receipt['effect'];assert type(effect) is dict and set(effect)==EFFECT_KEYS
    strict(effect['report_version'],2);strict(effect['fixture_index'],canonical[6]);assert canonical[6] in [-3,-2,-1]
    strict(effect['competition_round'],canonical[6]+5);strict(effect['competition'],'Pre-season friendly');strict(effect['engine_version'],'spatial_v1');strict(effect['penalties'],None)
    for key in ['home_club_key','away_club_key']:
        integer(expected[key]);strict(effect[key],expected[key])
    assert expected['home_club_key']!=expected['away_club_key']
    for key in ['home_club','away_club','fixture_date']:
        text(expected[key]);strict(effect[key],expected[key])
    for key in ['fixture_index','competition_round','competition','engine_version','fixture_date','home_club','away_club','home_goals','away_goals','final_seed','penalties']:
        assert key in full
        strict(full[key],effect[key])
    if 'report_version' in full:
        strict(full['report_version'],2)
    for key in ['home_goals','away_goals','action_count']:
        integer(effect[key])
    integer(effect['final_seed'],0,65535)
    assert type(full.get('frames')) is list and full['frames']
    timeline=full.get('timeline');assert type(timeline) is list and len(timeline)<=1000
    projection=[];ids=[]
    for index,action in enumerate(timeline):
        assert type(action) is dict
        strict(action['action_id'],f'A{index+1:03d}');integer(action['minute'],0,180);text(action['commentary'])
        ids.append(action['action_id']);projection.append({k:action[k] for k in ['action_id','minute','commentary']})
    strict(effect['action_count'],len(ids));strict(effect['action_ids_sha256'],digest('career-match-actions:v1',ids))
    values=[effect[k] for k in ['report_version','fixture_index','fixture_date','competition','competition_round','home_club_key','away_club_key','home_club','away_club','home_goals','away_goals']]
    strict(effect['report_identity_sha256'],digest('career-match-report:v1',values+[None,'spatial_v1',effect['final_seed'],len(ids),effect['action_ids_sha256']]))
    for key in ['schema_version','account_id','career_id','operation_id','intent_sha256','expected_version','result_version']:
        strict(summary[key],receipt[key])
    strict(summary['representation'],'compact')
    # JSON encoding preserves bool/int kinds and rejects unknown effect/action keys.
    strict(json.dumps(summary['effect'],sort_keys=True),json.dumps(effect,sort_keys=True))
    assert type(summary['timeline']) is list
    for action in summary['timeline']:
        assert type(action) is dict and set(action)=={'action_id','minute','commentary'}
    strict(json.dumps(summary['timeline'],sort_keys=True),json.dumps(projection,sort_keys=True))
    return {'frame_count':len(full['frames']),'action_count':len(ids),'report_identity_sha256':effect['report_identity_sha256']}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--backend',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--port',type=int,default=18852)
    args=parser.parse_args();backend=args.backend.resolve();evidence=args.evidence.resolve();web=backend/'web'
    assert 1024<=args.port<=65535 and backend!=Path('/Users/lukecampbell/GitHub/thegafferweb')
    assert subprocess.check_output(['git','-C',str(backend),'rev-parse','HEAD'],text=True).strip()==BACKEND_REVISION
    assert subprocess.run(['git','-C',str(backend),'symbolic-ref','-q','HEAD'],capture_output=True).returncode==1
    assert not subprocess.check_output(['git','-C',str(backend),'status','--porcelain','--untracked-files=no'],text=True)
    assert (web/'frontend/dist/index.html').is_file() and (web/'backend/vendor/autoload.php').is_file()
    loader='$loader=require $argv[1]; echo $loader->findFile("App\\\\Application\\\\Careers\\\\NextFriendlyAdmission");'
    resolved=subprocess.check_output(['php','-r',loader,str(web/'backend/vendor/autoload.php')],text=True)
    assert Path(resolved).resolve()==web/'backend/app/Application/Careers/NextFriendlyAdmission.php'
    assert (web/'backend/vendor').resolve()==web/'backend/vendor'
    lock=json.loads((web/'backend/composer.lock').read_text())
    installed=json.loads((web/'backend/vendor/composer/installed.json').read_text())['packages']
    package=lambda row:(row['version'],row.get('source',{}).get('reference'),row.get('dist',{}).get('reference'))
    wanted={row['name']:package(row) for row in lock['packages']+lock['packages-dev']}
    assert len(wanted)==120 and wanted=={row['name']:package(row) for row in installed}
    app=Path(__file__).resolve().parents[1]
    protected=app/'tools/test_next_friendly_http.py'
    assert hashlib.sha256(protected.read_bytes()).hexdigest()=='d6edb3f7f26e74552e80e39e605a82f115e0b47ff0d82fddaa0fb434b8166fb3'
    paths=sorted(set(list((web/'backend/app/Application/Careers').glob('*.php'))+list((web/'backend/app/Domain/Football').rglob('*.php'))+list((web/'backend/app/Infrastructure/Persistence').glob('*.php'))+list((web/'backend/app/Http/Requests').glob('*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*Match*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*Weekly*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*Decision*.php'))+[web/'backend/composer.lock',web/'frontend/dist/index.html',web/'contracts/next-friendly-intent-vectors.json',web/'contracts/third-friendly-intent-vectors.json',web/'contracts/fourth-friendly-intent-vectors.json']))
    paths += [web/'tools/financial_receipt_oracle.py',web/'tools/native_journey_fixture.py',web/'tools/native_apple_fixture.py',web/'tools/session_probe.php',web/'tools/test_real_session.py',web/'backend/vendor/autoload.php',*sorted((web/'backend/vendor/composer').glob('autoload*.php')),web/'backend/vendor/composer/installed.json',web/'backend/vendor/composer/installed.php']
    pins={str(p.relative_to(web)):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    own_paths=[Path(__file__).resolve(),app/'tools/test_fourth_friendly_http_oracles.py',protected,app/'tools/test_third_friendly_http.py',app/'tools/test_third_friendly_http_oracles.py']
    own={str(p.relative_to(app)):hashlib.sha256(p.read_bytes()).hexdigest() for p in own_paths}
    evidence.mkdir(parents=True,exist_ok=False)
    sys.path.insert(0,str(web/'tools'))
    import test_real_session as session
    import native_journey_fixture as journey
    from financial_receipt_oracle import observe
    original=journey.smoke_journey
    password=os.environ.get('GAFFER_PROBE_PASSWORD') or secrets.token_urlsafe(32)
    previous_password=os.environ.get('GAFFER_PROBE_PASSWORD');os.environ['GAFFER_PROBE_PASSWORD']=password

    def extended(base,control,client_type,report):
        clients=[];calls=[];checks=[];history=[];originals=[];stages={}
        class Capture(client_type):
            def __init__(self,base):
                super().__init__(base);clients.append(self)
            def request(self,path,body=None,token='current'):
                response=super().request(path,body,token)
                calls.append({'method':'GET' if body is None else 'POST','path':path,'status':response[0],'kind':'existing-first-fixture'})
                return response
        original(base,control,Capture,report)
        # The original fixture also creates an unauthenticated outsider; first client is owner.
        client=clients[0];export=report['public_export'];account=export['account_id'];career=export['career']['id'];path=f'/api/v1/careers/{career}'
        def request(endpoint,body=None,token='current',kind='read',caller=None):
            response=client_type.request(client if caller is None else caller,endpoint,body,token)
            calls.append({'method':'GET' if body is None else 'POST','path':endpoint,'status':response[0],'kind':kind,**({'operation_id':body['operation_id']} if body and 'operation_id' in body else {})})
            return response
        def check(name,response,status=200):
            strict(response[0],status);checks.append({'name':name,'status':status})
            return response[2]['data'] if status in [200,201] else response[2]
        def saved(version):
            value=check(f'owned save version{version}',request(path));strict(value['career']['id'],career);strict(value['career']['version'],version)
            return value
        def stage(version):
            value=saved(version)
            models={name:check(f'stage{version} public {name}',request(path+suffix)) for name,suffix in [('club','/football/club'),('squad','/football/squad'),('divisions','/football/divisions'),('fixtures','/football/fixtures'),('calendar','/football/calendar'),('economy','/economy'),('living','/living-career')]}
            wallet=check(f'stage{version} wallet',request('/api/v1/me/credits'));strict(wallet['balance'],499)
            # Workspace-only controlled PUBLIC response for exact client fixture extraction.
            # Sanitized committed evidence omits this full save, retaining only its hash.
            stages[str(version)]={'saved':value,'models':models,'credits':wallet}
            return models
        def make(index,version,sequence):
            selection=control('journey-selection');strict(selection['career_id'],career);strict(selection['version'],version)
            defaults=json.loads((web/'contracts/next-friendly-intent-vectors.json').read_text())['vectors'][0]['canonical'][11]
            operation=f'00000000-abcd-4000-8000-{sequence:012d}'
            command={**selection['selection'],'tactics':dict(zip(FIELDS,defaults)),'operation_id':operation,'expected_version':version,'fixture_index':index,'playback_mode':'full'}
            canonical=['career-match',1,account,career,operation,version,index,'full',command['formation'],command['starting'],command['bench'],defaults,[],[]]
            originals.append({'canonical':canonical,'body_sha256':hashlib.sha256(json.dumps(command,sort_keys=True).encode()).hexdigest()})
            return command,canonical
        def deny(version,reason,index=-2):
            body,_=make(index,version,200070+version+(-index)*100);before=control('apple-state')
            value=check(f'fixture{index} blocked at{version}',request(path+'/matches',body,kind='explicit-stage-negative'),409)
            strict(value['error']['code'],'match_rejected');strict(value['error']['details']['reason'],reason);strict(control('apple-state'),before)
        def csrf(endpoint,body):
            before=control('apple-state');check('real missing CSRF',request(endpoint,body,None,kind='csrf-negative'),419);strict(control('apple-state'),before)
        def play(index,version,sequence):
            before_save=saved(version);world=before_save['state']['football'];slot=index+4;human=world['human_club_key'];opponent=world['calendar']['friendly_opponents'][slot]
            integer(human);integer(opponent);home,away=(human,opponent) if slot%2==0 else (opponent,human)
            clubs=world['clubs'];profile=lambda key: clubs[key] if type(clubs) is list else clubs[str(key)]
            date=(datetime.strptime(world['fixtures'][0]['date'],'%Y-%m-%d')-timedelta(weeks=4-slot)).strftime('%Y-%m-%d')
            expected={'home_club_key':home,'away_club_key':away,'home_club':profile(home)['name'],'away_club':profile(away)['name'],'fixture_date':date}
            body,canonical=make(index,version,sequence);csrf(path+'/matches',body)
            full=check(f'original match{index}',request(path+'/matches',body,kind='original-mutation'))['match']
            receipt=check('owned original receipt',request(path+'/matches/'+body['operation_id']))
            summary=check('owned original compact',request(path+'/matches/'+body['operation_id']+'/summary'))
            metrics=validate_match(canonical,expected,full,receipt,summary)
            saved(version+1)
            history.append({'receipt':receipt,'summary':summary,'original_full_report':full,'original_command':body,'public_expected':expected})
            return body,receipt,metrics
        def weekly(match,version,sequence):
            operation=f'00000000-abcd-4000-8000-{sequence:012d}';endpoint=path+'/matches/'+match+'/weekly-accounts';body={'operation_id':operation,'expected_version':version}
            canonical=['career-weekly-accounts',1,account,career,operation,version,match];originals.append({'canonical':canonical})
            csrf(endpoint,body);receipt=check('original source weekly',request(endpoint,body,kind='original-mutation'))
            strict(observe(receipt,canonical)['state'],'exact_original_operation_observed')
            strict(receipt['effect']['closing_market_tick'],receipt['effect']['opening_market_tick']+1)
            categories=[row['category'] for row in receipt['effect']['entries']]
            assert all(categories.count(k)==1 for k in ['wages','gate-and-commercial','television-income','operating-costs'])
            saved(version+1);history[-1]['weekly']=receipt
            return receipt
        deny(7,'prior_cycle_unsettled');deny(7,'prior_cycle_unsettled',-1)
        second_body,second,second_metrics=play(-3,7,200002);deny(8,'prior_cycle_unattributed');deny(8,'prior_cycle_unattributed',-1)
        second_weekly=weekly(second['operation_id'],8,200003);strict(second_weekly['effect']['opening_market_tick'],1);deny(9,'required_decisions_pending')
        living=check('actual second review',request(path+'/living-career'))
        target=next(row for row in living['youth']['trialists'] if row['review_pending'] is True)
        strict(target['trial_matches_remaining'],0)
        operation='00000000-abcd-4000-8000-000000200004';endpoint=path+'/matches/'+second['operation_id']+'/club-decisions'
        release={'operation_id':operation,'expected_version':9,'weekly_operation_id':second_weekly['operation_id'],'action':'release-trialist','trialist_key':target['trialist_key']}
        canonical=['career-club-decision',1,account,career,operation,9,second['operation_id'],second_weekly['operation_id'],'release-trialist',target['trialist_key'],[]];originals.append({'canonical':canonical})
        csrf(endpoint,release);released=check('explicit exhausted trialist release',request(endpoint,release,kind='original-mutation'));strict(observe(released,canonical,2)['state'],'exact_original_operation_observed')
        release_endpoint=endpoint
        strict(released['effect']['academy_outcome'],'released');strict(released['effect']['expired_contract_count'],0);strict(released['effect']['pending_academy_review_count'],0);stage(10)
        deny(10,'prior_cycle_unsettled',-1)
        third_body,third,third_metrics=play(-2,10,200005);stage(11);deny(11,'prior_cycle_unattributed',-1)
        third_weekly=weekly(third['operation_id'],11,200006);strict(third_weekly['effect']['opening_market_tick'],2)
        final_models=stage(12)
        strict(final_models['living']['youth']['pending_review_count'],0)
        # Scripted test choices are explicit writes, using actual public quotes.
        # Versions derive receipts; no decision is silently waived to reach fourth.
        version=12;third_decisions=[]
        due=[row for row in final_models['economy']['squad_contracts'] if row['is_owned'] and row['age']>=18 and row['renewal']['expired']]
        assert len(due)<=35
        for i,row in enumerate(due):
            deny(version,'required_decisions_pending',-1)
            operation=f'00000000-abcd-4000-8000-{200110+i:012d}'
            renewal=row['renewal'];endpoint=path+'/matches/'+third['operation_id']+'/club-decisions'
            offer={'player_key':row['selection_key'],'weekly_wage_minor_units':renewal['minimum_weekly_wage_minor_units'],'years':3,'signing_fee_minor_units':renewal['minimum_signing_fee_minor_units']}
            body={'operation_id':operation,'expected_version':version,'weekly_operation_id':third_weekly['operation_id'],'action':'renew',**offer}
            canonical=['career-club-decision',1,account,career,operation,version,third['operation_id'],third_weekly['operation_id'],'renew',offer['player_key'],[offer[k] for k in ['weekly_wage_minor_units','years','signing_fee_minor_units']]]
            originals.append({'canonical':canonical});csrf(endpoint,body)
            decision=check('explicit third-source senior renewal',request(endpoint,body,kind='original-mutation'))
            strict(observe(decision,canonical,3)['state'],'exact_original_operation_observed')
            strict(decision['effect']['contract_outcome']['status'],'agreed')
            version=decision['result_version'];third_decisions.append(decision)
        before_fourth=stage(version)
        strict(before_fourth['living']['youth']['pending_review_count'],0)
        assert not any(row['is_owned'] and row['age']>=18 and row['renewal']['expired'] for row in before_fourth['economy']['squad_contracts'])
        prior_world=saved(version)['state']['football']
        fourth_body,fourth,fourth_metrics=play(-1,version,200007);stage(version+1)
        fourth_weekly=weekly(fourth['operation_id'],version+1,200008)
        strict(fourth_weekly['effect']['opening_market_tick'],3)
        final_version=version+2;final_models=stage(final_version)
        after_world=saved(final_version)['state']['football']
        strict(after_world['calendar']['stage'],prior_world['calendar']['stage'])
        strict(after_world['fixtures'],prior_world['fixtures'])
        strict(final_models['divisions'],before_fourth['divisions'])
        strict(after_world['calendar']['tick'],prior_world['calendar']['tick']+1)
        strict(after_world['calendar']['contract_tick'],prior_world['calendar']['contract_tick']+1)
        assert after_world['calendar']['stage']=='pre-season'

        other=client_type(base)
        bootstrap=request('/',kind='other-owner-bootstrap',caller=other)
        strict(bootstrap[0],200)  # Application shell is HTML, not an API data envelope.
        checks.append({'name':'other owner CSRF bootstrap','status':200})
        check('other owner actual login',request('/api/v1/auth/login',{'email':'alpha@session-probe.example.test','password':password},kind='other-owner-login',caller=other))
        other_id=check('other identity',request('/api/v1/auth/me',kind='other-owner',caller=other))['id'];integer(other_id,1);assert other_id!=account
        before=control('apple-state')
        for suffix in ['', '/summary', '/weekly-accounts/'+fourth_weekly['operation_id']]:
            value=check('other owner opaque receipt',request(path+'/matches/'+fourth['operation_id']+suffix,kind='other-owner-negative',caller=other),404);strict(value['error']['code'],'not_found')
        value=check('other owner opaque POST',request(path+'/matches',fourth_body,kind='other-owner-negative',caller=other),404);strict(value['error']['code'],'not_found')
        unknown=check('unknown career opaque POST',request('/api/v1/careers/999999/matches',fourth_body,kind='other-owner-negative',caller=other),404);strict(unknown['error'],value['error']);strict(control('apple-state'),before)
        before=control('apple-state')
        old=[{'receipt':export['match_receipt'],'summary':export['compact_summary'],'weekly':report['weekly_receipt']},*history]
        for item in old:
            match=item['receipt']['operation_id'];base_path=path+'/matches/'+match
            strict(check('historical match unchanged',request(base_path)),item['receipt']);strict(check('historical summary unchanged',request(base_path+'/summary')),item['summary'])
            strict(check('historical weekly unchanged',request(base_path+'/weekly-accounts/'+item['weekly']['operation_id'])),item['weekly'])
        for receipt in report['decision_receipts']:
            strict(check('first decision unchanged',request(path+'/matches/'+export['match_receipt']['operation_id']+'/club-decisions/'+receipt['operation_id'])),receipt)
        strict(check('second release unchanged',request(release_endpoint+'/'+released['operation_id'])),released)
        replay=check('known completed original replay',request(path+'/matches',fourth_body,kind='explicit-known-completed-replay'),409);strict(replay['error']['details']['reason'],'operation_completed');strict(replay['error']['details']['receipt_path'],path+'/matches/'+fourth['operation_id'])
        duplicate=check('fresh weekly UUID cannot repeat source',request(path+'/matches/'+fourth['operation_id']+'/weekly-accounts',{'operation_id':'00000000-abcd-4000-8000-000000200099','expected_version':final_version},kind='explicit-known-source-negative'),409);strict(duplicate['error']['details']['reason'],'source_already_settled')
        final=saved(final_version)
        for suffix in ['/football/club','/football/squad','/football/divisions','/football/fixtures','/football/calendar','/economy','/living-career']:
            check('saved Office projection',request(path+suffix))
        fixtures=check('four actual public results',request(path+'/football/fixtures'))['fixtures']
        assert len([row for row in fixtures if row['fixture_index'] in [-4,-3,-2,-1] and type(row['home_goals']) is int])==4
        credits=check('current credits499',request('/api/v1/me/credits'));strict(credits['balance'],499);strict(credits['unlimited'],False)
        strict(sum(row['type']=='career_load_consumption' for row in credits['history']),1)
        strict(control('apple-state'),before)
        for receipt in third_decisions:
            strict(check('third-source renewal unchanged',request(path+'/matches/'+third['operation_id']+'/club-decisions/'+receipt['operation_id'])),receipt)
        strict(control('apple-state'),before)
        positive_ids=[second_body['operation_id'],second_weekly['operation_id'],released['operation_id'],third_body['operation_id'],third_weekly['operation_id'],fourth_body['operation_id'],fourth_weekly['operation_id'],*[row['operation_id'] for row in third_decisions]]
        assert all(sum(call['kind']=='original-mutation' and call.get('operation_id')==key for call in calls)==1 for key in positive_ids)
        report['fourth_friendly']={'checks':checks,'request_calls':calls,'recorded_originals':originals,'second_metrics':second_metrics,'third_metrics':third_metrics,'fourth_metrics':fourth_metrics,'third_decisions':third_decisions,'history':history,'public_stages':stages,'release_receipt':released,'final_version':final_version,'closing_credits':499,'domain_read_and_replay_hashes_unchanged':True,'counter_scope':'Client.request invocations, separately labelled negatives/replay; no network relay/fault/native attempt claim'}

    try:
        journey.smoke_journey=extended
        sys.argv=[sys.argv[0],'--apple-native-smoke','--journey-fixture','FIX-J02-v1','--port',str(args.port),'--fixture-config',str(evidence/'public-config.json'),'--fixture-evidence',str(evidence/'backend.json')]
        session.main()
        result=json.loads((evidence/'backend.json').read_text());assert result['smoke_result']=='PASS'
        state=result['backend_effects'];strict(state['balance'],499);strict(state['grants'],[{'amount':500,'balance_after':500}]);strict(state['careers'],[{'id':result['public_export']['career']['id'],'version':result['fourth_friendly']['final_version']}])
        assert pins=={str(p.relative_to(web)):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
        assert own=={str(p.relative_to(app)):hashlib.sha256(p.read_bytes()).hexdigest() for p in own_paths}
        for name,value in result['source']['sha256'].items():
            assert hashlib.sha256((web/name).read_bytes()).hexdigest()==value
        source={'backend_revision':BACKEND_REVISION,'installed_packages_verified':len(wanted),'runtime_sha256':pins,'proof_sha256':own,'fixture_source':result['source'],'attribution':'Executing developer/coordinator controlled HTTP, not native/UI/liveApple/socketloss'}
        (evidence/'source.json').write_text(json.dumps(source,indent=2)+'\n')
        summary={'result':'PASS','first_cycle_http_checks':len(result['checks']),'fourth_extension_http_checks':len(result['fourth_friendly']['checks']),'final_version':result['fourth_friendly']['final_version'],'balance':499,'registration_grants':1,'evidence_scope':'Actual HTTP/CSRF/engine, controlled signed provider; no native/UI/socket loss'}
        (evidence/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary))
    finally:
        journey.smoke_journey=original
        if previous_password is None:os.environ.pop('GAFFER_PROBE_PASSWORD',None)
        else:os.environ['GAFFER_PROBE_PASSWORD']=previous_password


if __name__=='__main__':
    try:main()
    except Exception as error:
        print(json.dumps({'result':'FAIL','code':'controlled_fourth_http_failed','type':type(error).__name__,'frames':[{'file':Path(f.filename).name,'line':f.lineno} for f in traceback.extract_tb(error.__traceback__)]}));sys.exit(1)
