"""Extract public native-test data; never emit the full saved state or secrets."""
import argparse
import copy
import hashlib
import json
from pathlib import Path


def extract(capture, prior):
    x = json.loads(capture.read_bytes())
    f = x['offer_review']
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
        'classification': 'Actual combined review/fourth HTTP003 public outcomes. Preflight is an exact-value saved-state subset, not a raw save. URLProtocol faults are separately simulated.',
        'omissions': 'Earlier full-frame bodies, unrelated world/market models and raw saves omitted. Complete player and prior-report identity lists retained. Complete current raw/public incoming inbox retained. No offer acceptance or sale authority.'},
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
        row = {'player_key': p['player_key'], 'club_key': p['club_key']}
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
        'economy': {'market_tick': world['economy']['market_tick'], 'incoming_offers': [{k: o[k] for k in ('offer_key','player_key','club_key','amount_minor_units','status','reviewed') if k in o} for o in world['economy']['incoming_offers']]},
        'living': {'manager': {'status': world['living']['manager']['status']}, 'youth': {'trialists': [{k: t[k] for k in ('review_pending', 'trial_matches_remaining', 'trial_matches_completed')} for t in world['living']['youth']['trialists']]}},
        'players': players, 'clubs': [{'name': c['name']} for c in world['clubs']],
        'fixtures': [{k: v[k] for k in ('date', 'home_goals', 'away_goals')} for v in world['fixtures']]}}}
    out['preflight']['state']['football']['calendar']['friendly_match_reports'] = reports
    out['stages'] = {v: {'career': f['public_stages'][v]['saved']['career'], 'models': {
        'economy': {k: f['public_stages'][v]['models']['economy'][k] for k in ('finance', 'squad_contracts', 'incoming_offers')},
        'living': {'youth': f['public_stages'][v]['models']['living']['youth']}}, 'credits': f['public_stages'][v]['credits']} for v in ('12', '13', '14', '15')}
    out['review'] = {'receipt': f['review_receipt'], 'canonical': f['review_canonical']}
    def subset(value, shape):
        if isinstance(shape, dict):
            return {k: subset(value[k], child) for k, child in shape.items()}
        if isinstance(shape, list):
            assert len(value) == len(shape)
            return [subset(v, child) for v, child in zip(value, shape)]
        return value
    out['match_preflight'] = subset(f['public_stages']['13']['saved'], out['preflight'])
    out['match_preflight']['state']['football']['economy']['incoming_offers'] = [{k:o[k] for k in ('offer_key','player_key','club_key','amount_minor_units','status','reviewed') if k in o} for o in f['public_stages']['13']['saved']['state']['football']['economy']['incoming_offers']]
    for v in out['stages']:
        source = f['public_stages'][v]['saved']
        raw = source['state']['football']
        out['stages'][v]['saved'] = {'career':source['career'],'state':{'football':{
            'human_club_key':raw['human_club_key'],
            'players':[{k:p[k] for k in ('player_key','club_key')} for p in raw['players']],
            'clubs':[{'name':c['name']} for c in raw['clubs']],
            'economy':{'incoming_offers':[{k:o[k] for k in ('offer_key','player_key','club_key','amount_minor_units','status','reviewed') if k in o} for o in raw['economy']['incoming_offers']]}}}}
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
