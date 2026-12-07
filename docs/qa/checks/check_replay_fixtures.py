"""Independent acceptance checks for source-generated, read-only replay fixtures."""
import hashlib
import json
import sys
from collections import Counter
from pathlib import Path

root = Path(sys.argv[1]).resolve()
manifest = json.loads((root / 'manifest.json').read_text())
assert manifest['source_head'] == '3b755533297da1ef0e521a8fcea5e05cf6e9a49c'
assert manifest['state_effects']['database_touched'] is False
assert manifest['state_effects']['career_version'] is None
assert manifest['state_effects']['ledger'] is None
observed = {'outcomes': set(), 'penalty_miss_types': set(), 'injury_sides': set(), 'stadiums': set()}
results = []
for entry in manifest['reports']:
    p = root / entry['path']
    fingerprint = hashlib.sha256(p.read_bytes()).hexdigest()
    assert fingerprint == entry['sha256'], p
    report = json.loads(p.read_text())
    timeline = report['timeline']
    action_ids = [a['action_id'] for a in timeline]
    assert len(action_ids) == len(set(action_ids)), p
    assert all(len(report['lineups'][side]) == 11 for side in ('home', 'away')), p
    goals = Counter(a['side'] for a in timeline if a['outcome'] in ('goal', 'own-goal'))
    assert [goals['home'], goals['away']] == entry['score'] == [report['home_goals'], report['away_goals']], p
    injuries = [a for a in timeline if a['outcome'] == 'injury']
    assert len(injuries) <= 3, p
    frames = report.get('frames', [])
    identities = report.get('frame_player_identities', [])
    if not frames:
        assert entry.get('generation_kind') == 'derived-compatibility-report', p
        assert 'frames' not in report and 'frame_player_identities' not in report, p
    for frame in frames:
        assert frame['players_packed'] is True, p
        packed = frame['players']
        assert len(packed) % 5 == 0 and 0 < len(packed) // 5 <= 22, p
        indices = packed[::5]
        assert len(indices) == len(set(indices)), p
        assert all(isinstance(i, int) and 0 <= i < len(identities) for i in indices), p
        assert all(0 <= v <= 100 for v in packed[1::5] + packed[2::5]), p
        assert 0 <= frame['ball']['x'] <= 100 and 0 <= frame['ball']['y'] <= 100, p
        assert frame['ball']['z'] >= 0, p
    for action in timeline:
        for field in ('frame_start', 'play_frame_start', 'frame_end'):
            if action.get(field) is not None:
                assert frames, (p, 'frame reference without frames')
                assert 0 <= action[field] < len(frames), (p, action['action_id'], field)
        observed['outcomes'].add(action['outcome'])
        if action.get('penalty_miss_type'):
            observed['penalty_miss_types'].add(action['penalty_miss_type'])
        if action['outcome'] == 'injury':
            observed['injury_sides'].add(action['side'])
    assert report['penalties'] == entry['penalties'], p
    if report['penalties']:
        shootout = Counter(a['side'] for a in timeline if a['outcome'] == 'penalty-kick-scored')
        assert shootout['home'] == report['penalties']['home'], p
        assert shootout['away'] == report['penalties']['away'], p
    for side in ('home', 'away'):
        kit = report['team_colours'][side]
        assert all(field in kit for field in ('primary', 'secondary', 'accent', 'goalkeeper', 'pattern', 'source')), p
    stadium = report['stadium']
    observed['stadiums'].add((stadium['size'], stadium['variant'], stadium['night']))
    results.append({'fixture_id': entry['fixture_id'], 'sha256': fingerprint, 'actions': len(timeline), 'frames': len(frames), 'score': entry['score'], 'injuries': len(injuries), 'status': 'pass'})
assert {'goal', 'save', 'penalty-kick-scored', 'penalty-kick-missed'} <= observed['outcomes']
assert {'saved', 'post', 'crossbar', 'over', 'wide'} <= observed['penalty_miss_types']
assert observed['injury_sides'] == {'home', 'away'}
print(json.dumps({'check': 'QA-API-001 replay-fixture structural/score invariants', 'authority_scope': 'read-only domain-generated renderer reports; not saved career/API transaction', 'reports': results, 'observed_coverage': {key: sorted(values) for key, values in observed.items()}, 'not_verified': ['native rendering', 'visual parity', 'timings', 'audio/lifecycle', 'saved-career settlement', 'load credits', 'runtime legacy report fallback']}, indent=2))
