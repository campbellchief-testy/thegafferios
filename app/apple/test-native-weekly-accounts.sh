#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR to the Xcode installation being tested}"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/gaffer-weekly018.XXXXXX")
trap 'rm -rf "$build_dir"' EXIT
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -D DEBUG -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$build_dir/modules" "$apple_dir"/NativeJournal/*.swift "$apple_dir"/NativeFirstFriendly/*.swift \
 "$apple_dir"/NativeWeeklyAccounts/*.swift "$apple_dir/NativeWeeklyAccountsTests/WeeklyTests.swift" -o "$build_dir/weekly-tests"
"$build_dir/weekly-tests" "$apple_dir/NativeWeeklyAccountsTests"
