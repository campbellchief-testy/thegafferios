#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR}"
if [ "$#" -ne 2 ] || [ "$1" != "--compile-only" ]; then
  echo 'Use --compile-only with an absolute output path in a parent-owned temporary directory.' >&2
  exit 2
fi
case "$2" in /private/tmp/*|/tmp/*|/private/var/folders/*|/var/folders/*) ;; *) exit 2 ;; esac
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/gaffer-pending-compile.XXXXXX")
trap 'rm -rf "$build_dir"' EXIT
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -D DEBUG -D GAFFER_FIXTURE_TEST -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$build_dir/modules" "$apple_dir"/NativeSession/*.swift "$apple_dir"/NativeAppleAuth/*.swift \
 "$apple_dir"/NativeAppleSession/*.swift "$apple_dir"/NativeAppleFixture/*.swift "$apple_dir"/NativeFirstFriendly/*.swift \
 "$apple_dir"/NativeCommandAdmission/*.swift "$apple_dir"/NativeFirstFriendlyBridge/*.swift "$apple_dir"/NativeJourneyContinuation/*.swift \
 "$apple_dir"/NativeClubDecisions/*.swift "$apple_dir"/NativeDecisionBridge/*.swift "$apple_dir"/NativeWeeklyAccounts/*.swift "$apple_dir"/NativeWeeklyBridge/*.swift \
 "$apple_dir"/NativeJournal/*.swift "$apple_dir"/NativeLoadFlow/*.swift "$apple_dir"/NativeLoadPort/*.swift "$apple_dir"/NativeCareerLoadBridge/*.swift \
 "$apple_dir/NativePendingMatchWireTests/PendingMatchWireProbe.swift" -framework Security -o "$2"
