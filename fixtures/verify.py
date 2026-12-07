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
    identities=report.get('frame_player_identities',[])
    if entry['generation_kind']!='derived-compatibility-report':assert len(identities)>=22
    actions=report['timeline']
    assert len({a['action_id'] for a in actions})==len(actions)
    goals={side:sum(a['outcome'] in {'goal','own-goal'} and a['side']==side for a in actions) for side in ['home','away']}
    assert goals=={'home':report['home_goals'],'away':report['away_goals']}
    for side in ['home','away']:
        assert report['team_colours'][side]['primary'].startswith('#')
    for frame in report.get('frames',[]):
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
reports={e['fixture_id']:json.loads((root/e['path']).read_text()) for e in manifest['reports']}
assert {r['stadium']['size'] for r in reports.values()}=={'small','medium','large'}
assert {(r['stadium']['size'],r['stadium']['night']) for r in reports.values()}=={(size,night) for size in ['small','medium','large'] for night in [False,True]}
assert {r['stadium']['variant'] for r in reports.values()}=={1,2,3}
clash=reports['RENDERER-large-day-clash']
assert clash['team_colours']['home']['strip']=='home'
assert clash['team_colours']['away']['strip'] in {'away','third','generated'}
assert clash['team_colours']['home']['primary']!=clash['team_colours']['away']['primary']
original=reports['REPLAY-36896']
legacy=reports['DERIVED-compact-legacy']
assert 'frames' not in legacy and 'frame_player_identities' not in legacy
assert legacy['report_version']==2
for before,after in zip(original['timeline'],legacy['timeline'],strict=True):
    assert before['action_id']==after['action_id'] and before['outcome']==after['outcome']
    assert before['commentary']==after['commentary']
    assert not {'player_positions','actor_position','ball_from','ball_to','frame_start','play_frame_start','frame_end','tactical_context'}&after.keys()
fallback=reports['DERIVED-generated-kit-fallback']
assert fallback['team_colours']['away']['strip']=='generated'
assert fallback['team_colours']['away']['source']=='generated'
assert fallback['team_colours']['home']['primary']!=fallback['team_colours']['away']['primary']
assert {k:v for k,v in fallback.items() if k!='team_colours'}=={k:v for k,v in original.items() if k!='team_colours'}
for entry in manifest['reports']:
    if entry['generation_kind'].startswith('derived-'):assert entry['derivation']['source_fixture_id']=='REPLAY-36896'
print(f'PASS: {len(manifest["reports"])} versioned reports (12 engine +2 derived), hashes, scores/shootouts, identities, stadium sizes/day/night, source clash/fallback and legacy compatibility invariants.')
