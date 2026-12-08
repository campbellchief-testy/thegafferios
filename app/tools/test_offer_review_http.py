"""Controlled real-CSRF offer-review and fourth-friendly HTTP proof; no native/UI/socket-loss claim."""
import argparse
import copy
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
import threading

from test_fourth_friendly_http import validate_match, strict, integer, text, digest, FIELDS, MAXIMUM, RECEIPT_KEYS

BACKEND_REVISION = '1a49933aa044f568484566f9dcf01495b24c47b7'
REVIEW_EFFECT_KEYS = {'source_match_operation_id','weekly_operation_id','offer_keys','reviewed_offers','pending_offer_count','unreviewed_pending_offer_count'}
REVIEW_OFFER_KEYS = {'offer_key','selection_key','club_name','amount_minor_units','status','reviewed'}


def validate_review(canonical, before, economy, receipt, after):
    """Bind recorded original and owned public state; only reviewed flags may change."""
    assert type(canonical) is list and len(canonical)==9
    strict(canonical[0],'career-offer-review');strict(canonical[1],1)
    for index in [2,3]:integer(canonical[index],1)
    integer(canonical[5],1,MAXIMUM-1)
    for index in [4,6,7]:
        assert type(canonical[index]) is str and re.fullmatch(r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',canonical[index])
    keys=canonical[8];assert type(keys) is list and 1<=len(keys)<=10
    assert all(type(key) is str and re.fullmatch(r'[A-Za-z0-9._-]{1,50}',key) for key in keys) and len(set(keys))==len(keys)
    assert type(receipt) is dict and set(receipt)==RECEIPT_KEYS
    for key,value in {'schema_version':1,'family':'career-offer-review','account_id':canonical[2],'career_id':canonical[3],'operation_id':canonical[4],'expected_version':canonical[5],'result_version':canonical[5]+1,'intent_sha256':digest('career-offer-review:v1',canonical),'status':'completed'}.items():strict(receipt[key],value)
    date=receipt['completed_at'];assert type(date) is str and re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{6}Z',date)
    assert datetime.strptime(date,'%Y-%m-%dT%H:%M:%S.%fZ').strftime('%Y-%m-%dT%H:%M:%S.%fZ')==date
    effect=receipt['effect'];assert type(effect) is dict and set(effect)==REVIEW_EFFECT_KEYS
    strict(effect['source_match_operation_id'],canonical[6]);strict(effect['weekly_operation_id'],canonical[7]);strict(effect['offer_keys'],keys)
    world=before['state']['football'];raw_offers=world['economy']['incoming_offers']
    assert type(raw_offers) is list
    raw_pending=[];raw_unreviewed=[];seen=set()
    for row in raw_offers:
        assert type(row) is dict and type(row['offer_key']) is str and re.fullmatch(r'[A-Za-z0-9._-]{1,50}',row['offer_key'])
        assert row['offer_key'] not in seen;seen.add(row['offer_key'])
        assert type(row['status']) is str and row['status']
        if 'reviewed' in row:assert type(row['reviewed']) is bool
        for field in ['player_key','club_key','amount_minor_units']:integer(row[field],1 if field=='amount_minor_units' else 0)
        if row['status']=='pending':
            raw_pending.append(row)
            if row.get('reviewed') is not True:raw_unreviewed.append(row)
    strict([row['offer_key'] for row in raw_unreviewed],keys)
    offers=economy['incoming_offers'];assert type(offers) is list
    pending=[];unreviewed=[]
    for offer in offers:
        assert type(offer) is dict
        if 'reviewed' in offer:assert type(offer['reviewed']) is bool
        if offer['status']=='pending':
            pending.append(offer)
            if offer.get('reviewed') is not True:unreviewed.append(offer)
    strict([row['offer_key'] for row in pending],[row['offer_key'] for row in raw_pending])
    strict([row['offer_key'] for row in unreviewed],keys)
    expected=[];clubs=world['clubs'];integer(world['human_club_key'])
    for row,raw in zip(unreviewed,raw_unreviewed):
        players=[player for player in world['players'] if player['player_key']==raw['player_key']]
        assert len(players)==1;strict(players[0]['player_key'],raw['player_key']);strict(players[0]['club_key'],world['human_club_key'])
        assert raw['club_key']!=world['human_club_key']
        buyer=clubs[raw['club_key']] if type(clubs) is list else clubs[str(raw['club_key'])]
        text(buyer['name']);strict(row['selection_key'],raw['player_key']);strict(row['amount_minor_units'],raw['amount_minor_units']);strict(row['club_name'],buyer['name'])
        expected.append({'offer_key':raw['offer_key'],'selection_key':raw['player_key'],'club_name':buyer['name'],'amount_minor_units':raw['amount_minor_units'],'status':'pending','reviewed':True})
    assert type(effect['reviewed_offers']) is list
    for row in effect['reviewed_offers']:assert type(row) is dict and set(row)==REVIEW_OFFER_KEYS
    strict(effect['reviewed_offers'],expected);strict(effect['pending_offer_count'],len(pending));strict(effect['unreviewed_pending_offer_count'],0)
    strict(before['career']['id'],canonical[3]);strict(before['career']['version'],canonical[5]);strict(after['career']['id'],canonical[3]);strict(after['career']['version'],canonical[5]+1)
    wanted=copy.deepcopy(before['state']);raw=wanted['football']['economy']['incoming_offers'];assert type(raw) is list
    for key in keys:
        selected=[row for row in raw if row['offer_key']==key];assert len(selected)==1
        row=selected[0];strict(row['status'],'pending');assert 'reviewed' not in row or type(row['reviewed']) is bool and row['reviewed'] is False
        row['reviewed']=True
    strict(after['state'],wanted)
    return {'reviewed_offer_count':len(keys),'pending_offer_count':len(pending),'only_reviewed_flags_changed':True}


def is_fixture_server(command,port):
    if type(command) not in [list,tuple] or len(command)<4 or Path(command[0]).name!='php':return False
    return list(command[-3:-1])==['-S',f'127.0.0.1:{port}'] and Path(command[-1]).name=='session_probe.php' and list(command[:-3]) in [[command[0]],[command[0],'-d','memory_limit=512M']]


def classify_memory_fatal(raw):
    match=re.search(rb'Allowed memory size of ([0-9]+) bytes exhausted \(tried to allocate ([0-9]+) bytes\) in ([^\r\n]+) on line ([0-9]+)',raw)
    if match is None:return None
    name=Path(os.fsdecode(match[3])).name
    if re.fullmatch(r'[A-Za-z0-9_.-]{1,128}',name) is None:return None
    return {'event':'php_memory_exhausted','limit_bytes':int(match[1]),'allocation_bytes':int(match[2]),'file':name,'line':int(match[4])}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--backend',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--port',type=int,default=18856)
    args=parser.parse_args();backend=args.backend.resolve();evidence=args.evidence.resolve();web=backend/'web'
    assert 1024<=args.port<=65535 and backend!=Path('/Users/lukecampbell/GitHub/thegafferweb')
    assert subprocess.check_output(['git','-C',str(backend),'rev-parse','HEAD'],text=True).strip()==BACKEND_REVISION
    assert subprocess.run(['git','-C',str(backend),'symbolic-ref','-q','HEAD'],capture_output=True).returncode==1
    assert not subprocess.check_output(['git','-C',str(backend),'status','--porcelain','--untracked-files=no'],text=True)
    assert (web/'frontend/dist/index.html').is_file() and (web/'backend/vendor/autoload.php').is_file()
    loader='$loader=require $argv[1]; echo $loader->findFile($argv[2]);'
    for name in ['NextFriendlyAdmission','OfferReviewService','OfferReviewReceiptService']:
        resolved=subprocess.check_output(['php','-d','memory_limit=512M','-r',loader,str(web/'backend/vendor/autoload.php'),'App\\Application\\Careers\\'+name],text=True)
        assert Path(resolved).resolve()==web/'backend/app/Application/Careers'/f'{name}.php'
    assert (web/'backend/vendor').resolve()==web/'backend/vendor'
    lock=json.loads((web/'backend/composer.lock').read_text())
    installed=json.loads((web/'backend/vendor/composer/installed.json').read_text())['packages']
    package=lambda row:(row['version'],row.get('source',{}).get('reference'),row.get('dist',{}).get('reference'))
    wanted={row['name']:package(row) for row in lock['packages']+lock['packages-dev']}
    assert len(wanted)==120 and wanted=={row['name']:package(row) for row in installed}
    app=Path(__file__).resolve().parents[1]
    protected=app/'tools/test_next_friendly_http.py'
    assert hashlib.sha256(protected.read_bytes()).hexdigest()=='d6edb3f7f26e74552e80e39e605a82f115e0b47ff0d82fddaa0fb434b8166fb3'
    paths=sorted(set(list((web/'backend/app/Application/Careers').glob('*.php'))+list((web/'backend/app/Domain/Football').rglob('*.php'))+list((web/'backend/app/Infrastructure/Persistence').glob('*.php'))+list((web/'backend/app/Http/Requests').glob('*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*Match*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*Weekly*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*Decision*.php'))+list((web/'backend/app/Http/Controllers/Api/V1').glob('*OfferReview*.php'))+[web/'backend/composer.lock',web/'frontend/dist/index.html',web/'contracts/next-friendly-intent-vectors.json',web/'contracts/third-friendly-intent-vectors.json',web/'contracts/fourth-friendly-intent-vectors.json',web/'contracts/offer-review-intent-vectors.json',web/'backend/routes/web.php']))
    paths += [web/'backend/composer.json',web/'backend/phpunit.xml',web/'tools/test_php_test_memory.py',web/'tools/financial_receipt_oracle.py',web/'tools/native_journey_fixture.py',web/'tools/native_apple_fixture.py',web/'tools/session_probe.php',web/'tools/test_real_session.py',web/'backend/vendor/autoload.php',*sorted((web/'backend/vendor/composer').glob('autoload*.php')),web/'backend/vendor/composer/installed.json',web/'backend/vendor/composer/installed.php']
    pins={str(p.relative_to(web)):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    own_paths=[Path(__file__).resolve(),app/'tools/test_offer_review_http_oracles.py',app/'tools/test_fourth_friendly_http.py',app/'tools/test_fourth_friendly_http_oracles.py',protected,app/'tools/test_third_friendly_http.py',app/'tools/test_third_friendly_http_oracles.py']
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
        clients=[];calls=[];checks=[];history=[];originals=[];stages={};review_effect_pairs=[]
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
            if type(response[0]) is not int or response[0]!=status:
                error=response[2].get('error',{}) if type(response[2]) is dict else {}
                details=error.get('details',{}) if type(error) is dict else {}
                safe=lambda value:value if type(value) is str and re.fullmatch(r'[A-Za-z0-9_-]{1,128}',value) else None
                failure={'failed_check':name,'expected_status':status,'actual_status':response[0],'error_code':safe(error.get('code')) if type(error) is dict else None,'reason':safe(details.get('reason')) if type(details) is dict else None,'logical_calls':calls,'backend_effects':control('apple-state')}
                (evidence/'failure.json').write_text(json.dumps(failure,indent=2)+'\n')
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
        before_review=saved(version);review_economy=before_fourth['economy']
        offers=review_economy['incoming_offers']
        for row in offers:
            if 'reviewed' in row:assert type(row['reviewed']) is bool
        keys=[row['offer_key'] for row in offers if row['status']=='pending' and row.get('reviewed') is not True]
        assert 1<=len(keys)<=10
        review_operation='00000000-abcd-4000-8000-000000230001';review_path=path+'/offer-reviews'
        review_body={'operation_id':review_operation,'expected_version':version,'source_match_operation_id':third['operation_id'],'weekly_operation_id':third_weekly['operation_id'],'offer_keys':keys}
        review_canonical=['career-offer-review',1,account,career,review_operation,version,third['operation_id'],third_weekly['operation_id'],keys]
        originals.append({'canonical':review_canonical})
        review_before=control('apple-state')
        check('review real missing CSRF',request(review_path,review_body,None,kind='csrf-negative'),419)
        review_after=control('apple-state');strict(review_after,review_before);review_effect_pairs.append({'name':'review missing CSRF','before':review_before,'after':review_after})
        review_receipt=check('original explicit Keep offers open',request(review_path,review_body,kind='original-mutation'))
        after_review=saved(version+1)
        review_metrics=validate_review(review_canonical,before_review,review_economy,review_receipt,after_review)
        strict(check('owned original review receipt',request(review_path+'/'+review_operation)),review_receipt)
        version=review_receipt['result_version'];review_models=stage(version)
        strict(review_models['economy']['incoming_offers'],[{**row,'reviewed':True} if row['offer_key'] in keys else row for row in offers])
        review_before=control('apple-state')
        replay=check('known completed review replay',request(review_path,review_body,kind='explicit-known-completed-replay'),409);strict(replay['error']['details']['reason'],'operation_completed')
        changed={**review_body,'offer_keys':list(reversed(keys)) if len(keys)>1 else [keys[0]+'-changed']}
        conflict=check('changed original review conflict',request(review_path,changed,kind='explicit-known-completed-replay'),409);strict(conflict['error']['details']['reason'],'operation_conflict')
        repeat=check('fresh review cannot repeat inbox',request(review_path,{**review_body,'operation_id':'00000000-abcd-4000-8000-000000230002','expected_version':version},kind='explicit-known-source-negative'),409);strict(repeat['error']['details']['reason'],'inbox_already_reviewed')
        absent=check('owned unknown review nonterminal',request(review_path+'/00000000-abcd-4000-8000-000000230003'))
        strict(absent,{'schema_version':1,'family':'career-offer-review','account_id':account,'career_id':career,'operation_id':'00000000-abcd-4000-8000-000000230003','intent_sha256':None,'expected_version':None,'result_version':None,'status':'not_observed','effect':None,'completed_at':None})
        review_after=control('apple-state');strict(review_after,review_before);review_effect_pairs.append({'name':'review reads/replay/conflict/source-once','before':review_before,'after':review_after})
        prior_world=after_review['state']['football']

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
        denied=check('other owner opaque review GET',request(review_path+'/'+review_operation,kind='other-owner-negative',caller=other),404);strict(denied['error']['code'],'not_found')
        denied=check('other owner opaque review POST',request(review_path,review_body,kind='other-owner-negative',caller=other),404);strict(denied['error']['code'],'not_found')
        for suffix in ['', '/summary', '/weekly-accounts/'+fourth_weekly['operation_id']]:
            value=check('other owner opaque receipt',request(path+'/matches/'+fourth['operation_id']+suffix,kind='other-owner-negative',caller=other),404);strict(value['error']['code'],'not_found')
        value=check('other owner opaque POST',request(path+'/matches',fourth_body,kind='other-owner-negative',caller=other),404);strict(value['error']['code'],'not_found')
        unknown=check('unknown career opaque POST',request('/api/v1/careers/999999/matches',fourth_body,kind='other-owner-negative',caller=other),404);strict(unknown['error'],value['error']);owner_after=control('apple-state');strict(owner_after,before);review_effect_pairs.append({'name':'other-owner opaque reads and POST','before':before,'after':owner_after})
        before=control('apple-state')
        strict(check('review history after fourth unchanged',request(review_path+'/'+review_operation)),review_receipt)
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
        positive_ids=[review_operation,second_body['operation_id'],second_weekly['operation_id'],released['operation_id'],third_body['operation_id'],third_weekly['operation_id'],fourth_body['operation_id'],fourth_weekly['operation_id'],*[row['operation_id'] for row in third_decisions]]
        assert all(sum(call['kind']=='original-mutation' and call.get('operation_id')==key for call in calls)==1 for key in positive_ids)
        report['offer_review']={'checks':checks,'request_calls':calls,'recorded_originals':originals,'second_metrics':second_metrics,'third_metrics':third_metrics,'fourth_metrics':fourth_metrics,'third_decisions':third_decisions,'review_receipt':review_receipt,'review_canonical':review_canonical,'review_metrics':review_metrics,'review_effect_pairs':review_effect_pairs,'history':history,'public_stages':stages,'release_receipt':released,'final_version':final_version,'closing_credits':499,'domain_read_and_replay_hashes_unchanged':True,'counter_scope':'Client.request invocations, separately labelled negatives/replay; no network relay/fault/native attempt claim'}

    original_popen=subprocess.Popen;memory_events=[];diagnostic_threads=[]
    def diagnostic_popen(*arguments,**options):
        command=arguments[0] if arguments else options.get('args')
        server=is_fixture_server(command,args.port)
        if server:
            assert options.get('stderr')==subprocess.DEVNULL
            options={**options,'stderr':subprocess.PIPE}
        child=original_popen(*arguments,**options)
        if server:
            def drain():
                with child.stderr:
                    while True:
                        raw=child.stderr.readline(16384)
                        if not raw:break
                        event=classify_memory_fatal(raw)
                        if event is not None:memory_events.append(event)
            thread=threading.Thread(target=drain,daemon=True);diagnostic_threads.append(thread);thread.start()
        return child
    try:
        subprocess.Popen=diagnostic_popen
        journey.smoke_journey=extended
        sys.argv=[sys.argv[0],'--apple-native-smoke','--journey-fixture','FIX-J02-v1','--port',str(args.port),'--fixture-config',str(evidence/'public-config.json'),'--fixture-evidence',str(evidence/'backend.json')]
        session.main()
        result=json.loads((evidence/'backend.json').read_text());assert result['smoke_result']=='PASS'
        state=result['backend_effects'];strict(state['balance'],499);strict(state['grants'],[{'amount':500,'balance_after':500}]);strict(state['careers'],[{'id':result['public_export']['career']['id'],'version':result['offer_review']['final_version']}])
        assert pins=={str(p.relative_to(web)):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
        assert own=={str(p.relative_to(app)):hashlib.sha256(p.read_bytes()).hexdigest() for p in own_paths}
        for name,value in result['source']['sha256'].items():
            assert hashlib.sha256((web/name).read_bytes()).hexdigest()==value
        source={'backend_revision':BACKEND_REVISION,'installed_packages_verified':len(wanted),'runtime_sha256':pins,'proof_sha256':own,'fixture_source':result['source'],'attribution':'Executing developer/coordinator controlled HTTP, not native/UI/liveApple/socketloss'}
        (evidence/'source.json').write_text(json.dumps(source,indent=2)+'\n')
        summary={'result':'PASS','first_cycle_http_checks':len(result['checks']),'offer_review_extension_http_checks':len(result['offer_review']['checks']),'final_version':result['offer_review']['final_version'],'balance':499,'registration_grants':1,'evidence_scope':'Actual HTTP/CSRF/engine, controlled signed provider; no native/UI/socket loss'}
        (evidence/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary))
    finally:
        subprocess.Popen=original_popen
        for thread in diagnostic_threads:thread.join(timeout=2)
        (evidence/'memory-diagnostics.json').write_text(json.dumps({'scope':'PHP server stderr memory-fatal metadata only; all other bytes discarded','events':memory_events},indent=2)+'\n')
        journey.smoke_journey=original
        if previous_password is None:os.environ.pop('GAFFER_PROBE_PASSWORD',None)
        else:os.environ['GAFFER_PROBE_PASSWORD']=previous_password


if __name__=='__main__':
    try:main()
    except Exception as error:
        print(json.dumps({'result':'FAIL','code':'controlled_offer_review_http_failed','type':type(error).__name__,'frames':[{'file':Path(f.filename).name,'line':f.lineno} for f in traceback.extract_tb(error.__traceback__)]}));sys.exit(1)
