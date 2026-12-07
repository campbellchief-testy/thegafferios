"""Meaningful report invariants independent of the PHP generation adapter."""
from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parent
manifest=json.loads((root/'manifest.json').read_text())
features=set()
for entry in manifest['reports']:
    path=root/entry['path']; raw=path.read_bytes()
    assert hashlib.sha256(raw).hexdigest()==entry['sha256'],path
    report=json.loads(raw)
    assert report['engine_version']==entry['engine_version']
    assert [report['home_goals'],report['away_goals']]==entry['score']
    assert len(report['lineups']['home'])==len(report['lineups']['away'])==11
    identities=report['frame_player_identities']
    assert len(identities)>=22
    actions=report['timeline']
    assert len({a['action_id'] for a in actions})==len(actions)
    goals={side:sum(a['outcome'] in {'goal','own-goal'} and a['side']==side for a in actions) for side in ['home','away']}
    assert goals=={'home':report['home_goals'],'away':report['away_goals']}
    for side in ['home','away']:
        assert report['team_colours'][side]['primary'].startswith('#')
    for frame in report['frames']:
        assert frame['ball']['controlling_player_key'] is None
        if frame.get('players_packed'):
            assert len(frame['players'])%5==0
            for index in frame['players'][::5]:
                assert isinstance(index,int) and 0<=index<len(identities)
    for a in actions:
        assert 'player_key' not in a
        assert 'commentary' in a
        if a['outcome']=='injury':features.add('injury-'+a['side'])
        if a.get('penalty_miss_type'):features.add('penalty-'+a['penalty_miss_type'])
    if report['penalties'] is not None:
        assert report['home_goals']==report['away_goals']
        kicks=[a for a in actions if a['outcome'] in {'penalty-kick-scored','penalty-kick-missed'}]
        shootout={side:sum(a['outcome']=='penalty-kick-scored' and a['side']==side for a in kicks) for side in ['home','away']}
        assert shootout['home']==report['penalties']['home']
        assert shootout['away']==report['penalties']['away']
assert {'injury-home','injury-away','penalty-saved','penalty-post','penalty-crossbar','penalty-over','penalty-wide'}<=features
assert manifest['state_effects']=={'career_version':None,'ledger':None,'credits':0,'database_touched':False}
print(f'PASS: {len(manifest["reports"])} authoritative-domain reports, hashes, score/shootout reconciliation, frame identity bounds, public projection and highlight coverage.')
