"""Real-CSRF FIX-J02 two-cycle HTTP proof; synthetic Apple provider, no native/UI proof."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import traceback


def digest(prefix, value):
    data = prefix + '\n' + json.dumps(value, ensure_ascii=True, separators=(',', ':')) + '\n'
    return hashlib.sha256(data.encode('ascii')).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--backend', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--port', type=int, default=18812)
    args = parser.parse_args()
    backend = args.backend.resolve()
    evidence = args.evidence.resolve()
    assert 1024 <= args.port <= 65535
    assert backend != Path('/Users/lukecampbell/GitHub/thegafferweb')
    assert not subprocess.check_output(['git', '-C', str(backend), 'status', '--porcelain', '--untracked-files=no'], text=True)
    evidence.mkdir(parents=True, exist_ok=False)
    web = backend / 'web'
    loader = '$loader=require $argv[1]; echo $loader->findFile("App\\\\Application\\\\Careers\\\\NextFriendlyAdmission");'
    resolved = subprocess.check_output(['php', '-r', loader, str(web / 'backend/vendor/autoload.php')], text=True)
    assert Path(resolved).resolve() == web / 'backend/app/Application/Careers/NextFriendlyAdmission.php'
    paths = sorted(set(
        list((web / 'backend/app/Application/Careers').glob('*.php'))
        + list((web / 'backend/app/Domain/Football').rglob('*.php'))
        + list((web / 'backend/app/Infrastructure/Persistence').glob('*.php'))
        + list((web / 'backend/app/Http/Requests').glob('*Match*.php'))
        + list((web / 'backend/app/Http/Controllers/Api/V1').glob('*Match*.php'))
        + [web / 'contracts/next-friendly-intent-vectors.json']))
    hashes = {str(p.relative_to(web)): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    wrapper_hash = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    sys.path.insert(0, str(web / 'tools'))
    import test_real_session as session
    import native_journey_fixture as journey
    original = journey.smoke_journey

    def extended(base, control, client_type, report):
        checks, clients, injected = [], [], set()
        first_body = None

        def check(name, response, status=200):
            assert response[0] == status, name + ': unexpected HTTP status'
            checks.append({'name': name, 'status': status})
            return response[2]['data'] if status in (200, 201) else response[2]

        class Capture(client_type):
            def __init__(self, base):
                super().__init__(base)
                clients.append(self)

            def request(self, path, body=None, token='current'):
                nonlocal first_body
                value = super().request(path, body, token)
                if body is None or value[0] != 200 or not value[2]:
                    return value
                stage = None
                if path.endswith('/matches') and body.get('fixture_index') == -4:
                    first_body = json.loads(json.dumps(body))
                    stage = 3
                elif path.endswith(('/weekly-accounts', '/club-decisions')):
                    stage = value[2]['data']['result_version']
                if stage in (3, 4, 5, 6) and stage not in injected:
                    injected.add(stage)
                    before = control('apple-state')
                    selection = control('journey-selection')
                    assert selection['version'] == stage
                    career_path = f'/api/v1/careers/{selection["career_id"]}'
                    denied = {**selection['selection'], 'operation_id': f'00000000-0000-4000-8000-{19100 + stage:012d}', 'expected_version': stage, 'fixture_index': -3, 'playback_mode': 'full'}
                    payload = check(f'second friendly blocked at stage {stage}', client_type.request(self, career_path + '/matches', denied), 409)
                    assert payload['error']['code'] == 'match_rejected'
                    assert control('apple-state') == before
                return value

        original(base, control, Capture, report)
        assert injected == {3, 4, 5, 6} and first_body is not None and len(clients) == 1
        client = clients[0]
        first_export = report['public_export']
        account, career = first_export['account_id'], first_export['career']['id']
        path = f'/api/v1/careers/{career}'

        def request(endpoint, body=None, token='current'):
            return client_type.request(client, endpoint, body, token)

        def models(version):
            saved = check(f'saved version {version}', request(path))['career']
            assert saved['version'] == version
            values = {name: check(f'version {version} public {name}', request(path + suffix)) for name, suffix in [('club', '/football/club'), ('squad', '/football/squad'), ('fixtures', '/football/fixtures'), ('calendar', '/football/calendar'), ('divisions', '/football/divisions'), ('economy', '/economy'), ('living', '/living-career')]}
            return {'career': saved, 'models': values, 'credits': check(f'version {version} credits499', request('/api/v1/me/credits'))}

        selection = control('journey-selection')
        assert selection['career_id'] == career and selection['version'] == 7
        operation = '00000000-0000-4000-8000-000000019002'
        command = {**selection['selection'], 'operation_id': operation, 'expected_version': 7, 'fixture_index': -3, 'playback_mode': 'full'}
        before = control('apple-state')
        check('second friendly requires real CSRF', request(path + '/matches', command, None), 419)
        assert control('apple-state') == before
        original_second = check('explicit second friendly', request(path + '/matches', command))['match']
        assert original_second['fixture_index'] == -3 and original_second['competition_round'] == 2 and original_second['frames']
        assert original_second['away_club'] == first_export['final_models']['club']['club']['name']
        receipt = check('owned second match receipt', request(path + '/matches/' + operation))
        assert set(receipt) == journey.RECEIPT_KEYS and len(receipt['effect']) == 17
        defaults = json.loads((web / 'contracts/next-friendly-intent-vectors.json').read_text())['vectors'][0]['canonical'][11]
        canonical = ['career-match', 1, account, career, operation, 7, -3, 'full', command['formation'], command['starting'], command['bench'], defaults, [], []]
        assert receipt['account_id'] == account and receipt['career_id'] == career and receipt['operation_id'] == operation
        assert receipt['intent_sha256'] == digest('career-match:v1', canonical) and receipt['expected_version'] == 7 and receipt['result_version'] == 8 and receipt['status'] == 'completed'
        effect = receipt['effect']
        ids = [row['action_id'] for row in original_second['timeline']]
        assert ids == [f'A{index:03d}' for index in range(1, len(ids) + 1)]
        assert effect['action_ids_sha256'] == digest('career-match-actions:v1', ids)
        fields = ['report_version', 'fixture_index', 'fixture_date', 'competition', 'competition_round', 'home_club_key', 'away_club_key', 'home_club', 'away_club', 'home_goals', 'away_goals']
        assert effect['report_version'] == 2
        assert effect['engine_version'] == original_second['engine_version'] == 'spatial_v1'
        assert effect['final_seed'] == original_second['final_seed']
        assert all(effect[k] == original_second[k] for k in fields if k not in ('report_version', 'home_club_key', 'away_club_key'))
        penalties = effect['penalties']
        penalty_tuple = None if penalties is None else [penalties['home'], penalties['away'], penalties['winner']]
        identity = [effect[k] for k in fields] + [penalty_tuple, effect['engine_version'], effect['final_seed'], effect['action_count'], effect['action_ids_sha256']]
        assert effect['action_count'] == len(ids) and effect['report_identity_sha256'] == digest('career-match-report:v1', identity)
        summary = check('owned second compact summary', request(path + '/matches/' + operation + '/summary'))
        assert summary['effect'] == effect and summary['timeline'] == [{k: a[k] for k in ('action_id', 'minute', 'commentary')} for a in original_second['timeline']]
        stages = {'8': models(8)}
        weekly = '00000000-0000-4000-8000-000000019003'
        weekly_path = path + '/matches/' + operation + '/weekly-accounts'
        weekly_body = {'operation_id': weekly, 'expected_version': 8}
        before = control('apple-state')
        check('second weekly requires real CSRF', request(weekly_path, weekly_body, None), 419)
        assert control('apple-state') == before
        accounts = check('explicit second weekly', request(weekly_path, weekly_body))
        assert journey.matching_receipt(accounts, ['career-weekly-accounts', 1, account, career, weekly, 8, operation])
        assert accounts['effect']['opening_market_tick'] == 1 and accounts['effect']['closing_market_tick'] == 2
        balance = accounts['effect']['opening_balance_minor_units']
        assert balance == report['decision_receipts'][1]['effect']['cash_after_minor_units']
        for entry in accounts['effect']['entries']:
            balance += entry['amount_minor_units']
            assert balance == entry['balance_minor_units']
        assert balance == accounts['effect']['closing_balance_minor_units']
        categories = [entry['category'] for entry in accounts['effect']['entries']]
        assert all(categories.count(k) == 1 for k in ('wages', 'gate-and-commercial', 'television-income', 'operating-costs'))
        stages['9'] = models(9)
        trialists = stages['9']['models']['living']['youth']['trialists']
        target = next(t for t in trialists if t['review_pending'])
        assert target['trial_matches_remaining'] == 0
        decision = '00000000-0000-4000-8000-000000019004'
        decision_path = path + '/matches/' + operation + '/club-decisions'
        terms = {'operation_id': decision, 'expected_version': 9, 'weekly_operation_id': weekly, 'action': 'sign-trialist', 'trialist_key': target['trialist_key']}
        choice = check('explicit second-cycle academy signing', request(decision_path, terms))
        assert journey.matching_receipt(choice, ['career-club-decision', 1, account, career, decision, 9, operation, weekly, 'sign-trialist', target['trialist_key'], []])
        assert choice['effect']['academy_outcome'] == 'signed' and choice['effect']['expired_contract_count'] == 0 and choice['effect']['pending_academy_review_count'] == 0
        stages['10'] = models(10)
        before = control('apple-state')
        first_id = first_export['match_receipt']['operation_id']
        assert check('historical first match receipt unchanged', request(path + '/matches/' + first_id)) == first_export['match_receipt']
        assert check('historical first summary unchanged', request(path + '/matches/' + first_id + '/summary')) == first_export['compact_summary']
        first_weekly = report['weekly_receipt']
        assert check('historical first weekly unchanged', request(path + '/matches/' + first_id + '/weekly-accounts/' + first_weekly['operation_id'])) == first_weekly
        for old in report['decision_receipts']:
            assert check('historical first decision unchanged', request(path + '/matches/' + first_id + '/club-decisions/' + old['operation_id'])) == old
        assert check('second match receipt remains unchanged', request(path + '/matches/' + operation)) == receipt
        assert check('second summary remains unchanged', request(path + '/matches/' + operation + '/summary')) == summary
        assert check('second weekly remains unchanged', request(weekly_path + '/' + weekly)) == accounts
        for old_body in (first_body, command):
            duplicate = check('completed original nonce returns receipt conflict without replaying', request(path + '/matches', old_body), 409)
            assert duplicate['error']['code'] == 'match_rejected'
            assert duplicate['error']['details']['reason'] == 'operation_completed'
            assert duplicate['error']['details']['receipt_path'] == path + '/matches/' + old_body['operation_id']
        assert control('apple-state') == before
        assert all(stage['credits']['balance'] == 499 for stage in stages.values())
        report['first_cycle_final_version'] = report['final_version']
        report['final_version'] = 10
        report['next_friendly'] = {'checks': checks, 'canonical': canonical, 'match_receipt': receipt, 'summary': summary, 'weekly_receipt': accounts, 'decision_receipt': choice, 'original_report': original_second, 'stages': stages, 'history_and_duplicate_rows_unchanged': True, 'final_version': 10, 'selection_source': 'Existing read-only controlled SeasonEngine selection helper; not native user selection proof'}

    journey.smoke_journey = extended
    os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
    sys.argv = [sys.argv[0], '--apple-native-smoke', '--journey-fixture', 'FIX-J02-v1', '--port', str(args.port), '--fixture-config', str(evidence / 'public-config.json'), '--fixture-evidence', str(evidence / 'backend.json')]
    session.main()
    result = json.loads((evidence / 'backend.json').read_text())
    assert result['smoke_result'] == 'PASS' and result['backend_effects']['balance'] == 499
    assert result['backend_effects']['grants'] == [{'amount': 500, 'balance_after': 500}]
    assert result['backend_effects']['careers'] == [{'id': result['public_export']['career']['id'], 'version': 10}]
    assert hashes == {str(p.relative_to(web)): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    for name, expected in result['source']['sha256'].items():
        assert hashlib.sha256((web / name).read_bytes()).hexdigest() == expected
    assert wrapper_hash == hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    (evidence / 'source.json').write_text(json.dumps({'wrapper_sha256': wrapper_hash, 'backend_revision': subprocess.check_output(['git', '-C', str(backend), 'rev-parse', 'HEAD'], text=True).strip(), 'runtime_sha256': hashes, 'fixture_source': result['source'], 'attribution': 'Coordinator extended the existing signed FIX-J02 Python smoke in memory; actual HTTP/CSRF/cookies/engine/ledger, no native/UI/socket-loss acceptance'}, indent=2) + '\n')
    print(json.dumps({'result': 'PASS', 'first_cycle_http_checks': len(result['checks']), 'next_cycle_http_checks': len(result['next_friendly']['checks']), 'final_version': 10, 'balance': 499}))


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        frames = [{'file': Path(frame.filename).name, 'line': frame.lineno} for frame in traceback.extract_tb(error.__traceback__)]
        print(json.dumps({'result': 'FAIL', 'code': 'controlled_next_friendly_http_failed', 'type': type(error).__name__, 'frames': frames}))
        sys.exit(1)
