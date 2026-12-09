#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
device_sdk="$DEVELOPER_DIR/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
simulator_sdk="$DEVELOPER_DIR/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-sqlite-build.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
source_dir="$apple_dir/LocalSQLitePersistence016"
sources=("$source_dir/LocalSQLiteConnection.swift" "$source_dir/LocalSQLiteSchema.swift")
"$compiler" --version
/usr/bin/xcrun --sdk macosx --show-sdk-version
/usr/bin/xcrun --sdk iphoneos --show-sdk-version
/usr/bin/xcrun --sdk iphonesimulator --show-sdk-version
/usr/bin/shasum -a 256 "$compiler" "$sdk/usr/include/sqlite3.h" "$device_sdk/usr/include/sqlite3.h" "$simulator_sdk/usr/include/sqlite3.h"
"$compiler" -module-cache-path "$output_dir/modules" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -D GAFFER_SQLITE_S1_TESTING "${sources[@]}" "$source_dir/SQLitePrimitiveTests.swift" -lsqlite3 -o "$output_dir/sqlite-tests"
"$output_dir/sqlite-tests"
"$compiler" -module-cache-path "$output_dir/modules" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 "${sources[@]}" "$source_dir/SQLiteProtectionProbe.swift" -lsqlite3 -o "$output_dir/sqlite-probe"
nm "$output_dir/sqlite-tests" > "$output_dir/test-symbols.txt"
nm "$output_dir/sqlite-probe" > "$output_dir/probe-symbols.txt"
/usr/bin/grep -q 'constrainTemporaryDatabaseForFullTest' "$output_dir/test-symbols.txt"
if /usr/bin/grep -q 'constrainTemporaryDatabaseForFullTest' "$output_dir/probe-symbols.txt"; then
  echo 'Test-only capacity seam leaked into normal probe binary.' >&2
  exit 1
fi
/usr/bin/shasum -a 256 "$output_dir/sqlite-tests" "$output_dir/sqlite-probe" "$output_dir/test-symbols.txt" "$output_dir/probe-symbols.txt"
"$output_dir/sqlite-probe" --temporary-posix
"$compiler" -module-cache-path "$output_dir/ios-modules" -swift-version 5 -parse-as-library -typecheck -sdk "$device_sdk" -target arm64-apple-ios17.0 "${sources[@]}" "$source_dir/SQLiteProtectionProbe.swift"
"$compiler" -module-cache-path "$output_dir/sim-modules" -swift-version 5 -parse-as-library -typecheck -D DEBUG -sdk "$simulator_sdk" -target arm64-apple-ios17.0-simulator "${sources[@]}" "$source_dir/SQLiteProtectionProbe.swift"
echo 'PASS SQLite S1 macOS semantics / probe-seam exclusion / iOS device and Debug Simulator SDK typechecks. No iOS executable installed or run.'
