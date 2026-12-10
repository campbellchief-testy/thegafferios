#!/bin/bash
# AUTHORED TEST SOURCE ONLY. Do not invoke until the separate execution phase is granted.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
mode="${1:---core}"
[[ "$#" -le 1 ]] || exit 2
case "$mode" in --core|--all|--authority|--legacy|--named-deletion|--origin-bootstrap|--wallet|--access-only|--game-reentry) ;; *) exit 2;; esac
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
swift="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
clang="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-backend-storage053-build.XXXXXX")"
# Retain logs/exit/probes for the future first compiler or value failure; never auto-retry.
printf '%s\n' "$output"
trap 'result=$?; echo "$result" > "$output/runner-exit.txt"; date -u > "$output/runner-end.txt"' EXIT
date -u > "$output/runner-start.txt"
run_phase() {
 local name="$1";shift
 date -u > "$output/$name-start.txt"
 local result
 if "$@" > "$output/$name.stdout" 2> "$output/$name.stderr";then result=0;else result=$?;fi
 echo "$result" > "$output/$name-exit.txt"
 date -u > "$output/$name-end.txt"
 if [[ "$result" != 0 ]];then exit "$result";fi
}
python3 - "$repo" "$output" <<'PY_INPUTS'
import json,sys,hashlib
from pathlib import Path
repo,out=map(Path,sys.argv[1:]);description=json.loads((repo/'app/apple/LocalBackendBootstrap037/backend-source-inputs.json').read_text())
# Test sources are not rule inputs. Generated identity is a compiled dependency, never its own preimage.
paths=[p for p in description['sources'] if p.endswith('.swift')]+['app/apple/LocalBackendBootstrap037/LocalBackendBuildIdentity.swift']
assert len(paths)==len(set(paths))
(out/'production-swift.txt').write_text(''.join(str(repo/p)+'\n' for p in paths))
pins={p:hashlib.sha256((repo/p).read_bytes()).hexdigest() for p in description['sources']}
wrapper=json.loads((repo/'app/apple/LocalBackendBootstrap037/BackendRules-v1.json').read_text())
assert pins==wrapper['payload']['sources'],'Declared accepted source bytes changed; do not silently restamp or run a mixed graph'
for p in ['app/apple/LocalBackendBootstrap037/LocalBackendBuildIdentity.swift','app/apple/LocalBackendBootstrap037/BackendRules-v1.json']+list(description['resources'].values()):pins[p]=hashlib.sha256((repo/p).read_bytes()).hexdigest()
(out/'actual-input-pins.json').write_text(json.dumps(pins,indent=2)+'\n')
PY_INPUTS
production=();while IFS= read -r path;do production+=("$path");done < "$output/production-swift.txt"
tests=("$here/GameReentryTests.swift" "$here/AuthorityStoreTests.swift" "$here/LegacyContinuationTests.swift" "$here/NamedDeletionTests.swift" "$here/OriginAndBootstrapTests.swift" "$here/BackendStorageTestSupport.swift" "$here/BackendStorageTests.swift")
common=(-swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$output/modules" -import-objc-header "$repo/app/apple/TheGaffer/LocalProtectedOpen.h")
run_phase clang "$clang" -isysroot "$sdk" -target arm64-apple-macosx14.0 -c "$repo/app/apple/TheGaffer/LocalProtectedOpen.c" -o "$output/protected-open.o"
run_phase compile "$swift" "${common[@]}" "${production[@]}" "${tests[@]}" "$output/protected-open.o" -lsqlite3 -o "$output/storage053"
# Positive build must pass first; negative probes cannot pass merely because a dependency was missing.
python3 - "$output" <<'PY_ACCESS'
from pathlib import Path
import sys
out=Path(sys.argv[1]);probes={
'SQLitePreparedCommit':('capture:SQLiteStoreCapture,command:LocalPendingCommand,record:LocalCareerRecord','SQLitePreparedCommit(command:command,result:record,capture:capture,candidateBytes:Data(),recovery:false)'),
'SQLiteOwnedBackendOperation':('capture:SQLiteStoreCapture,command:LocalPendingCommand,record:LocalCareerRecord,descriptor:LocalBackendDescriptor,outcome:LocalBackendOutcome,ref:LocalCareerReference','SQLiteOwnedBackendOperation(record:record,descriptor:descriptor,outcome:outcome,command:command,reference:ref,capture:capture)'),
'LocalCopiedSQLiteImportReceipt':('root:URL,format:LocalCopiedStoreFormat,pointer:Data,claims:LocalCopiedClaimData044','LocalCopiedSQLiteImportReceipt(root:root,format:format,pointer:pointer,claims:claims)'),
'LocalSQLiteOriginReadReceipt':('root:URL,format:LocalCopiedStoreFormat,pointer:Data,claims:LocalKeychainAccountClaims,anchor:LocalSQLiteOriginAnchor','LocalSQLiteOriginReadReceipt(root:root,format:format,pointer:pointer,claims:claims,anchor:anchor)'),
'LocalNativeSQLiteOriginReceipt':('root:URL,claim:LocalAccountClaim,claims:LocalKeychainAccountClaims','LocalNativeSQLiteOriginReceipt(root:root,claim:claim,claims:claims,opening:false)')}
for name,(args,body) in probes.items():(out/(name+'.swift')).write_text('import Foundation\nfunc forbidden('+args+') throws { _ = try '+body+' }\n')
(out/'probes.txt').write_text('\n'.join(probes)+'\n')
PY_ACCESS
while IFS= read -r name;do
 if "$swift" "${common[@]}" -typecheck "${production[@]}" "$output/$name.swift" > "$output/$name.stdout" 2> "$output/$name.stderr";then echo 'ERROR: externally constructed private proof' >&2;exit 1;fi
 python3 - "$output/$name.stderr" "$name" <<'PY_REASON'
from pathlib import Path
import sys
text=Path(sys.argv[1]).read_text();assert sys.argv[2] in text and ('private' in text or 'fileprivate' in text),text
PY_REASON
done < "$output/probes.txt"
if [[ "$mode" == --access-only ]];then echo 'Access source controls only; no test runtime';exit 0;fi
run_phase runtime "$output/storage053" "$repo" "$mode"
cat "$output/runtime.stdout"
