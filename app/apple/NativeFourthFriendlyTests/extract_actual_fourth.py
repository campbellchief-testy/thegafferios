"""Extract public native-test data; never emit the full saved state or secrets."""
import argparse
import copy
import hashlib
import json
from pathlib import Path


def extract(capture, prior):
    x = json.loads(capture.read_bytes())
    f = x['fourth_friendly']
    old = json.loads(prior.read_bytes())
    public = x['public_export']
    first = copy.deepcopy(old['first'])
    assert first['receipt']['intent_sha256'] == public['match_receipt']['intent_sha256']
    first.update(receipt=public['match_receipt'], summary=public['compact_summary'], weekly=x['weekly_receipt'])
    for target, receipt in zip(first['decisions'], x['decision_receipts']):
        assert target['receipt']['intent_sha256'] == receipt['intent_sha256']
        target['receipt'] = receipt
    out = {'schema_version': 1, 'provenance': {
        'backend_revision': x['source']['revision'],
        'capture_sha256': hashlib.sha256(capture.read_bytes()).hexdigest(),
        'prior_input_source_sha256': hashlib.sha256(prior.read_bytes()).hexdigest(),
        'classification': 'Actual HTTP002 public outcomes. Preflight is an exact-value saved-state subset, not a raw save. URLProtocol faults are separately simulated.',
        'omissions': 'Earlier full-frame bodies, unrelated world/market models and raw saves omitted. Complete player and prior-report identity lists retained. Actual pending transfer inbox remains outside this native controller proof.'},
        'account_id': public['account_id'], 'career_id': public['career']['id'], 'first': first}
    for name, history in zip(('second', 'third', 'fourth'), f['history']):
        row = copy.deepcopy(history)
        key = row['receipt']['operation_id']
        canonical = [v['canonical'] for v in f['recorded_originals'] if v['canonical'][4] == key]
        assert len(canonical) == 1
        row['canonical'] = canonical[0]
        if name != 'fourth':
            del row['original_full_report']
        out[name] = row
    out['second_decision'] = copy.deepcopy(old['second_decision'])
    assert out['second_decision']['receipt']['intent_sha256'] == f['release_receipt']['intent_sha256']
    out['second_decision']['receipt'] = f['release_receipt']
    saved = f['public_stages']['12']['saved']
    world = saved['state']['football']
    calendar = world['calendar']
    human = world['human_club_key']
    players = []
    for p in world['players']:
        row = {'club_key': p['club_key']}
        if p['club_key'] == human:
            row.update(age=p['age'], contract={'expires_tick': p['contract']['expires_tick']})
        players.append(row)
    reports = []
    for report in calendar['friendly_match_reports']:
        row = {k: report[k] for k in ('fixture_index', 'fixture_date', 'competition', 'competition_round', 'home_club', 'away_club', 'home_goals', 'away_goals', 'final_seed', 'report_version', 'engine_version', 'penalties')}
        row['timeline'] = [{'action_id': a['action_id']} for a in report['timeline']]
        reports.append(row)
    out['preflight'] = {'career': saved['career'], 'state': {'football': {
        'human_club_key': human, 'calendar': {k: calendar[k] for k in ('contract_tick', 'tick', 'season', 'stage', 'friendly_results', 'friendly_opponents')},
        'economy': {'market_tick': world['economy']['market_tick']},
        'living': {'manager': {'status': world['living']['manager']['status']}, 'youth': {'trialists': [{k: t[k] for k in ('review_pending', 'trial_matches_remaining', 'trial_matches_completed')} for t in world['living']['youth']['trialists']]}},
        'players': players, 'clubs': [{'name': c['name']} for c in world['clubs']],
        'fixtures': [{k: v[k] for k in ('date', 'home_goals', 'away_goals')} for v in world['fixtures']]}}}
    out['preflight']['state']['football']['calendar']['friendly_match_reports'] = reports
    out['stages'] = {v: {'career': f['public_stages'][v]['saved']['career'], 'models': {
        'economy': {k: f['public_stages'][v]['models']['economy'][k] for k in ('finance', 'squad_contracts')},
        'living': {'youth': f['public_stages'][v]['models']['living']['youth']}}, 'credits': f['public_stages'][v]['credits']} for v in ('12', '13', '14')}
    assert out['fourth']['receipt']['effect']['fixture_index'] == -1
    assert len(out['fourth']['original_full_report']['frames']) == 479
    return out


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('capture', type=Path)
    parser.add_argument('prior', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.write_text(json.dumps(extract(args.capture, args.prior), indent=2) + '\n')
