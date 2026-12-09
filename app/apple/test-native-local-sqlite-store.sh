#!/bin/bash
set -euo pipefail
apple="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-sqlite-s2-build.XXXXXX")"
trap 'rm -rf "$output"' EXIT
mode="${1:---basic}"
[[ "$#" -le 1 ]] || exit 2
case "$mode" in --compile-only|--remaining-runtime|--diagnostic-basic|--basic|--differential|--faults|--wallet|--bounds|--head-limit|--all) ;; *) exit 2;; esac
core=("$apple"/LocalGameEngine/*.swift "$apple"/LocalGameEngine/{Compatibility,Spatial,FirstFriendly,Projection,LocalStore}/*.swift "$apple"/LocalController/*.swift "$apple/LocalNextFriendly012/LocalNextFriendly.swift")
sqlite=("$apple/LocalSQLitePersistence016/LocalSQLiteConnection.swift" "$apple/LocalSQLitePersistence016/LocalSQLiteSchema.swift")
store=("$apple/LocalSQLiteStore017/LocalSQLiteGameStore.swift" "$apple/LocalSQLiteStore017/LocalSQLiteStoreTypes.swift" "$apple/LocalSQLiteStore017/LocalSQLiteHeadCodec.swift")
common=(-swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$output/modules" -import-objc-header "$apple/TheGaffer/LocalProtectedOpen.h")
printf '%s\n' 'STEP compile actual S2 semantic/test graph'
"$compiler" "${common[@]}" -D GAFFER_SQLITE_S1_TESTING -D GAFFER_SQLITE_S2_TESTING "${core[@]}" "${sqlite[@]}" "${store[@]}" "$apple/LocalSQLiteStore017/SQLiteStoreSemanticTests.swift" "$apple/LocalSQLiteStore017/SQLiteStoreDifferentialTests.swift" -lsqlite3 -o "$output/s2-tests"
if [[ "$mode" == --remaining-runtime ]];then
 : "${GAFFER_SQLITE_S2_RUNTIME_EVIDENCE:?Required workspace evidence directory for remaining phases}"
 evidence="$GAFFER_SQLITE_S2_RUNTIME_EVIDENCE"
 mkdir -p "$evidence"
 for phase in differential faults wallet bounds head-limit; do
  date -u '+%Y-%m-%dT%H:%M:%SZ' > "$evidence/$phase-start.txt"
  printf 'START_MODE=%s\n' "$phase"
  if "$output/s2-tests" "$apple/LocalGameEngine/Resources/next-world-v1.json" "--$phase" > "$evidence/$phase-stdout.log" 2> "$evidence/$phase-stderr.log";then result=0;else result=$?;fi
  echo "$result" > "$evidence/$phase-exit.txt"
  date -u '+%Y-%m-%dT%H:%M:%SZ' > "$evidence/$phase-end.txt"
  printf 'EXIT_MODE=%s:%s\n' "$phase" "$result"
  if [[ "$result" != 0 ]];then exit "$result";fi
 done
 exit 0
fi
if [[ "$mode" == --diagnostic-basic ]];then
 GAFFER_SQLITE_S2_DIAGNOSTIC=1 "$output/s2-tests" "$apple/LocalGameEngine/Resources/next-world-v1.json" --basic
 exit 0
fi
printf '%s\n' 'STEP same-module different-file proof construction MUST fail (all four constructors/factories)'
python3 - "$output" <<'PY_NEGATIVE'
from pathlib import Path
import sys
out=Path(sys.argv[1]);bodies={
'SQLiteStoreCapture':'account:capture.account,currentReference:capture.currentReference,currentRecord:capture.currentRecord,stagedRecord:capture.stagedRecord,draftScope:capture.draftScope,accountKey:String(repeating:"a",count:64),genesisID:"10000000-0000-4000-8000-000000000001",headHash:String(repeating:"b",count:64)',
'SQLiteOpeningWitness':'accountKey:String(repeating:"a",count:64),genesisID:"10000000-0000-4000-8000-000000000001",headHash:String(repeating:"b",count:64),revision:1',
'SQLitePreparedCommit':'command:command,result:record,capture:capture,candidateBytes:Data(),recovery:false',
'SQLitePreparedLoad':'capture:capture,careerID:"20000000-0000-4000-8000-000000000001"'}
for suffix in ['', '.native']:
    text='import Foundation\n'
    for i,(name,args) in enumerate(bodies.items()):text+=f'func forbidden{i}(capture:SQLiteStoreCapture,command:LocalPendingCommand,record:LocalCareerRecord) {{ _ = {name}{suffix}({args}) }}\n'
    (out/('forbidden-factory.swift'if suffix else 'forbidden-constructor.swift')).write_text(text)
PY_NEGATIVE
for name in constructor factory; do
 if "$compiler" "${common[@]}" -typecheck "${core[@]}" "${sqlite[@]}" "${store[@]}" "$output/forbidden-$name.swift" > "$output/forbidden-$name.log" 2>&1; then
  echo "ERROR: proof $name was externally constructible" >&2;exit 1
 fi
 python3 - "$output/forbidden-$name.log" "$name" <<'PY_CHECK'
from pathlib import Path
import sys
text=Path(sys.argv[1]).read_text()
for name in ['SQLiteStoreCapture','SQLiteOpeningWitness','SQLitePreparedCommit','SQLitePreparedLoad']:
    lines=[line for line in text.splitlines()if name in line and 'error:'in line]
    assert any(('fileprivate'in line if sys.argv[2]=='constructor'else "no member 'native'"in line)for line in lines),(name,text)
print('PASS negative access',sys.argv[2],': all four proofs rejected for required access reason')
PY_CHECK
 done
printf '%s\n' 'STEP normal non-test backend/probe compilation and seam exclusion'
"$compiler" "${common[@]}" -emit-library "${core[@]}" "${sqlite[@]}" "${store[@]}" -lsqlite3 -o "$output/normal-store.dylib"
nm "$output/normal-store.dylib" > "$output/normal-symbols.txt"
if rg -q 'constrainTemporaryCapacityForTesting|recoveryFaultForTesting|constrainTemporaryDatabaseForFullTest' "$output/normal-symbols.txt"; then echo 'Test-only seam leaked into normal library.' >&2;exit 1;fi
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$output/probe-modules" "${sqlite[@]}" "$apple/LocalSQLitePersistence016/SQLiteProtectionProbe.swift" -lsqlite3 -o "$output/probe"
printf '%s\n' 'STEP affected iOS device / DEBUG Simulator SDK typechecks (no execution)'
for destination in 'iPhoneOS arm64-apple-ios17.0' 'iPhoneSimulator arm64-apple-ios17.0-simulator'; do
 read -r platform target <<< "$destination"
 flags=();if [[ "$platform" == iPhoneSimulator ]];then flags=(-D DEBUG);fi
 ios_sdk="$DEVELOPER_DIR/Platforms/$platform.platform/Developer/SDKs/$platform.sdk"
 "$compiler" -swift-version 5 -parse-as-library -typecheck ${flags[@]+"${flags[@]}"} -sdk "$ios_sdk" -target "$target" -module-cache-path "$output/$platform-modules" -import-objc-header "$apple/TheGaffer/LocalProtectedOpen.h" "${core[@]}" "${sqlite[@]}" "${store[@]}"
 "$compiler" -swift-version 5 -parse-as-library -typecheck ${flags[@]+"${flags[@]}"} -sdk "$ios_sdk" -target "$target" -module-cache-path "$output/$platform-probe-modules" "${sqlite[@]}" "$apple/LocalSQLitePersistence016/SQLiteProtectionProbe.swift"
done
if [[ "$mode" == --compile-only ]];then echo 'PASS S2 compile/access/normal-seam/SDK checks ONLY; no Store runtime/probe/phone claim';exit 0;fi
"$output/probe" --temporary-posix
"$output/s2-tests" "$apple/LocalGameEngine/Resources/next-world-v1.json" "$mode"
