#!/bin/bash
set -euo pipefail
apple="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$apple/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
fixture="${GAFFER_DOMESTIC_ORACLE:-$apple/LocalDomesticCup014/domestic-cup-oracle.json}"
[[ -f "$fixture" ]] || { echo 'Actual PHP fixture absent; capture requires a separate serial grant.' >&2; exit 2; }
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-domestic014.XXXXXX")"
trap 'rm -rf "$output"' EXIT
# Purpose-specific fixture extraction, not a production codec cap increase. No world/expected-field trimming.
python3 - "$fixture" "$output" <<'PY_EXTRACT'
from pathlib import Path
import copy,json,hashlib,sys
fixture=Path(sys.argv[1]);out=Path(sys.argv[2]);assert fixture.stat().st_size<=100_000_000
raw=fixture.read_bytes();assert hashlib.sha256(raw).hexdigest()=='7dcd90984185c5ee7530da774d521333d321468d74a6e549fd06e1510b8447e3','Actual frozen fixture SHA mismatch'
root=json.loads(raw);assert root['schema_version']==1
assert root['oracle']['php_revision']=='3bb0dc5576841afe3cd68cf4910514b552dc1c67'
assert root['oracle']['input_world_fixture_sha256']=='c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123'
contexts={c['id']:c for c in root['contexts']}
def write(name,value):
    data=json.dumps(value,ensure_ascii=False,separators=(',',':')).encode();assert len(data)<=16_777_216,'Extracted complete case exceeds existing local value limit; partition case steps with explicit review, do not raise codec cap.'
    (out/name).write_bytes(data)
write('contexts.json',root['contexts']);write('reads.json',{'predicates':root['predicates'],'reserved':root['reserved']})
for i,row in enumerate(root['cases']):
    world=copy.deepcopy(contexts[row['context_id']]['world'])
    for patch in row['declared_patches']:
        path=patch['path'];target=world
        for key in path[:-1]:target=target[key]
        if patch.get('remove'):
            assert isinstance(target,dict),'No list-hole normalization in extraction'
            target.pop(path[-1],None)
        else:target[path[-1]]=patch['value']
    write(f'case-{i:03d}.json',{**row,'input_world':world})
print(json.dumps({'fixture_sha256':hashlib.sha256(raw).hexdigest(),'fixture_bytes':len(raw),'cases':len(root['cases']),'steps':sum(len(c['steps'])for c in root['cases']),'complete_input_and_expected_fields':True}))
PY_EXTRACT
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -module-cache-path "$output/modules" -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 "$apple/LocalGameEngine/LocalJSONValue.swift" "$apple/LocalGameEngine/LocalPHPNumber.swift" \
 "$apple/LocalGameEngine/LocalWorldState.swift" "$apple/LocalGameEngine/SeededRandom.swift" \
 "$apple/LocalDomesticCup014/LocalDomesticCupRuntime.swift" "$apple/LocalDomesticCup014/LocalDomesticCupSupport.swift" \
 "$apple/LocalDomesticCup014/DomesticCupTests.swift" -o "$output/domestic-tests"
"$output/domestic-tests" "$output"
