#!/bin/bash
set -euo pipefail
apple="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
fixture="${GAFFER_EUROPEAN_ORACLE:-$apple/LocalEuropeanCup015/european-competition-oracle.json}"
[[ -f "$fixture" ]] || { echo 'Actual European oracle is absent; capture requires explicit grant.' >&2; exit 2; }
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-european015.XXXXXX")"
trap 'rm -rf "$output"' EXIT
python3 - "$fixture" "$output" <<'PY_EXTRACT'
from pathlib import Path
import copy,json,hashlib,sys
p=Path(sys.argv[1]);out=Path(sys.argv[2]);assert p.stat().st_size<=100_000_000
raw=p.read_bytes();assert hashlib.sha256(raw).hexdigest()=='1be432a6c70d8a4b91b095c8bf1b9d1f61375d0ec60bf444bb2bb7aa25801027','Observed actual fixture SHA required'
f=json.loads(raw);assert f['schema_version']==1 and f['oracle']['php_revision']=='3bb0dc5576841afe3cd68cf4910514b552dc1c67'
assert f['oracle']['accepted_world_sha256']=='c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123'
def write(name,value):
    data=json.dumps(value,ensure_ascii=False,separators=(',',':')).encode();assert len(data)<=16_777_216,'Complete case exceeds existing16MiB; stop for partition review, never raise cap or trim'
    (out/name).write_bytes(data)
contexts={c['id']:c for c in f['contexts']};write('contexts.json',f['contexts'])
for i,row in enumerate(f['cases']):
    world=copy.deepcopy(contexts[row['context_id']]['world'])
    for patch in row['declared_patches']:
        path=patch['path'];target=world
        for key in path[:-1]:target=target[key]
        if patch.get('remove'):assert isinstance(target,dict);target.pop(path[-1],None)
        else:target[path[-1]]=patch['value']
    write(f'case-{i:03d}.json',{**row,'input_world':world})
write('reads.json',{k:f[k]for k in ['qualification_reads','fixture_reads','tie_states']}|{'ordering_pair':f['oracle']['ordering_pair'],'observed_tie_coverage':f['oracle']['observed_tie_coverage']})
print(json.dumps({'fixture_sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw),'cases':len(f['cases']),'steps':sum(len(c['steps'])for c in f['cases']),'complete_values_and_semantic_order_retained':True}),flush=True)
PY_EXTRACT
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -module-cache-path "$output/modules" -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 "$apple"/LocalGameEngine/*.swift "$apple"/LocalGameEngine/Compatibility/*.swift \
 "$apple/LocalEuropeanCup015/LocalEuropeanCompetitionRuntime.swift" "$apple/LocalEuropeanCup015/LocalEuropeanCompetitionSupport.swift" \
 "$apple/LocalEuropeanCup015/EuropeanCompetitionTests.swift" -o "$output/european-tests"
"$output/european-tests" "$output"
