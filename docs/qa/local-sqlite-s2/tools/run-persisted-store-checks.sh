#!/bin/bash
set -euo pipefail
qa="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$qa/../../../.." && pwd)"
apple="$repo/app/apple"
if (( $# != 0 )); then echo "This disposable QA runner accepts no arguments." >&2; exit 2; fi
export DEVELOPER_DIR="${DEVELOPER_DIR:-$(/usr/bin/xcode-select -p)}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
build="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-sqlite-s2-qa-build.XXXXXX")"
trap 'rm -rf "$build"' EXIT
core=("$apple"/LocalGameEngine/*.swift "$apple"/LocalGameEngine/{Compatibility,Spatial,FirstFriendly,Projection,LocalStore}/*.swift "$apple"/LocalController/*.swift "$apple/LocalNextFriendly012/LocalNextFriendly.swift")
sqlite=("$apple/LocalSQLitePersistence016/LocalSQLiteConnection.swift" "$apple/LocalSQLitePersistence016/LocalSQLiteSchema.swift")
store=("$apple/LocalSQLiteStore017/LocalSQLiteGameStore.swift" "$apple/LocalSQLiteStore017/LocalSQLiteStoreTypes.swift" "$apple/LocalSQLiteStore017/LocalSQLiteHeadCodec.swift")
printf 'Independent QA compile: %s core + %s SQLite + %s Store +1 QA Swift, normal production flags/no test seams\n' "${#core[@]}" "${#sqlite[@]}" "${#store[@]}"
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$build/modules" -import-objc-header "$apple/TheGaffer/LocalProtectedOpen.h" "${core[@]}" "${sqlite[@]}" "${store[@]}" "$qa/SQLitePersistedCorruptionQA.swift" -lsqlite3 -o "$build/corruption-qa"
/usr/bin/shasum -a 256 "$build/corruption-qa"
"$build/corruption-qa"
