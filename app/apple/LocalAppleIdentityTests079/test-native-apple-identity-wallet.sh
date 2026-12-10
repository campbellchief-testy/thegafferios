#!/bin/bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
[[ "$#" -eq 0 ]] || exit 2
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
swift="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
clang="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-apple-identity079.XXXXXX")"
printf '%s\n' "$output"
trap 'result=$?; echo "$result" > "$output/runner-exit.txt"; date -u > "$output/runner-end.txt"' EXIT
date -u > "$output/runner-start.txt"
python3 - "$repo" "$output" <<'PY_INPUTS'
import json,sys,hashlib
from pathlib import Path
repo,out=map(Path,sys.argv[1:]);description=json.loads((repo/'app/apple/LocalBackendBootstrap037/backend-source-inputs.json').read_text())
paths=[p for p in description['sources'] if p.endswith('.swift')]+['app/apple/LocalBackendBootstrap037/LocalBackendBuildIdentity.swift']
assert len(paths)==len(set(paths))
(out/'production-swift.txt').write_text(''.join(str(repo/p)+'\n' for p in paths))
pins={p:hashlib.sha256((repo/p).read_bytes()).hexdigest() for p in description['sources']}
wrapper=json.loads((repo/'app/apple/LocalBackendBootstrap037/BackendRules-v1.json').read_text())
assert pins==wrapper['payload']['sources'],'Declared accepted source bytes changed; do not run a mixed backend graph'
PY_INPUTS
production=();while IFS= read -r path;do production+=("$path");done < "$output/production-swift.txt"
common=(-swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$output/modules" -import-objc-header "$repo/app/apple/TheGaffer/LocalProtectedOpen.h")
"$clang" -isysroot "$sdk" -target arm64-apple-macosx14.0 -c "$repo/app/apple/TheGaffer/LocalProtectedOpen.c" -o "$output/protected-open.o"
"$swift" "${common[@]}" "${production[@]}" "$repo/app/apple/LocalBackendStorageTests053/BackendStorageTestSupport.swift" "$here/AppleIdentityWalletTests.swift" "$output/protected-open.o" -lsqlite3 -o "$output/apple-identity079"
"$output/apple-identity079" "$repo"
