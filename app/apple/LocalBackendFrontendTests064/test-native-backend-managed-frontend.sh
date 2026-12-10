#!/bin/bash
# Future dedicated independent native run; source authoring does not execute this file.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
[[ "$#" == 0 || ( "$#" == 2 && "$1" == --export-public ) ]] || exit 2
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
swift="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
clang="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-backend-managed064-build.XXXXXX")"
output="$(cd "$output" && pwd -P)"
printf '%s\n' "$output"
trap 'result=$?; echo "$result" > "$output/runner-exit.txt"; date -u > "$output/runner-end.txt"' EXIT
date -u > "$output/runner-start.txt"
run_phase() {
 local name="$1";shift
 date -u > "$output/$name-start.txt"
 printf '%q ' "$@" > "$output/$name-command.txt";printf '\n' >> "$output/$name-command.txt"
 "$@" > "$output/$name.stdout" 2> "$output/$name.stderr" &
 local pid=$!;echo "$pid" > "$output/$name-pid.txt"
 local result=0;wait "$pid" || result=$?
 echo "$result" > "$output/$name-exit.txt";date -u > "$output/$name-end.txt"
 if [[ "$result" != 0 ]];then cat "$output/$name.stderr" >&2;exit "$result";fi
}
python3 - "$repo" "$output" <<'PY_INPUTS'
import json,sys,hashlib
from pathlib import Path
repo,out=map(Path,sys.argv[1:]);sha=lambda p:hashlib.sha256((repo/p).read_bytes()).hexdigest()
description=json.loads((repo/'app/apple/LocalBackendBootstrap037/backend-source-inputs.json').read_text())
manifest=json.loads((repo/'app/apple/LocalBackendBootstrap037/BackendRules-v1.json').read_text())
assert {p:sha(p) for p in description['sources']}==manifest['payload']['sources'],'Accepted source identity refresh required; never stamp from tests'
extra=[
'app/apple/LocalBackendBootstrap037/LocalBackendBuildIdentity.swift',
'app/apple/LocalBackendFrontend061/LocalBackendFrontendController.swift','app/apple/LocalBackendFrontend061/LocalBackendFrontendProjection.swift',
'app/apple/LocalBackendFrontend061/LocalBackendFrontendRequest.swift','app/apple/LocalBackendFrontend061/LocalBackendWebBridge.swift',
'app/apple/LocalController/LocalGameController.swift','app/apple/LocalController/LocalSnapshotAssembler.swift',
'app/apple/TheGaffer/LocalAppleAuthorization.swift','app/apple/TheGaffer/LocalBridgeRequest.swift','app/apple/TheGaffer/LocalGameStoragePolicy.swift',
'app/apple/TheGaffer/LocalGameWebBridge.swift','app/apple/TheGaffer/LocalNativeConnection.swift','app/apple/TheGaffer/LocalNativeIdentity.swift','app/apple/TheGaffer/LocalRuleManifest.swift']
production=[p for p in description['sources'] if p.endswith('.swift')]+extra
assert len(production)==len(set(production))==137
(out/'production-swift.txt').write_text(''.join(str(repo/p)+'\n' for p in production))
tests=['app/apple/LocalBackendStorageTests053/BackendStorageTestSupport.swift','app/apple/LocalBackendFrontendTests064/BackendManagedFrontendTests.swift']
inputs=set(description['sources'])|set(production)|set(tests)|set(description['resources'].values())|{'app/apple/LocalBackendBootstrap037/BackendRules-v1.json','app/apple/TheGaffer/LocalProtectedOpen.h','app/apple/TheGaffer/LocalProtectedOpen.c'}
(out/'actual-input-pins.json').write_text(json.dumps({p:sha(p) for p in sorted(inputs)},indent=2)+'\n')
PY_INPUTS
production=();while IFS= read -r path;do production+=("$path");done < "$output/production-swift.txt"
common=(-swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$output/modules" -import-objc-header "$repo/app/apple/TheGaffer/LocalProtectedOpen.h")
run_phase clang "$clang" -isysroot "$sdk" -target arm64-apple-macosx14.0 -c "$repo/app/apple/TheGaffer/LocalProtectedOpen.c" -o "$output/protected-open.o"
run_phase compile "$swift" "${common[@]}" "${production[@]}" "$repo/app/apple/LocalBackendStorageTests053/BackendStorageTestSupport.swift" "$here/BackendManagedFrontendTests.swift" "$output/protected-open.o" -lsqlite3 -o "$output/managed064"
run_phase runtime "$output/managed064" "$repo" "$@"
python3 - "$repo" "$output" <<'PY_POST'
import json,sys,hashlib
from pathlib import Path
repo,out=map(Path,sys.argv[1:]);pins=json.loads((out/'actual-input-pins.json').read_text())
assert all(hashlib.sha256((repo/p).read_bytes()).hexdigest()==v for p,v in pins.items()),'Executed source/resource mutation'
(out/'postpins-exact.txt').write_text('ALL EXACT\n')
PY_POST
cat "$output/runtime.stdout"
