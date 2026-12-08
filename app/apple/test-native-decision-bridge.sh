#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR}"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/gaffer-decision-host.XXXXXX")
trap 'rm -rf "$build_dir"' EXIT
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -D DEBUG -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$build_dir/modules" "$apple_dir"/NativeSession/*.swift "$apple_dir"/NativeAppleAuth/*.swift \
 "$apple_dir"/NativeJournal/*.swift "$apple_dir"/NativeFirstFriendly/*.swift "$apple_dir"/NativeOfferReview/*.swift "$apple_dir"/NativeWeeklyAccounts/*.swift "$apple_dir"/NativeClubDecisions/*.swift \
 "$apple_dir"/NativeCommandAdmission/*.swift "$apple_dir"/NativeJourneyContinuation/*.swift "$apple_dir"/NativeLoadFlow/*.swift \
 "$apple_dir"/NativeLoadPort/*.swift "$apple_dir"/NativeCareerLoadBridge/*.swift "$apple_dir"/NativeFirstFriendlyBridge/*.swift \
 "$apple_dir"/NativeWeeklyBridge/*.swift "$apple_dir"/NativeDecisionBridge/*.swift "$apple_dir/NativeDecisionBridgeTests/DecisionBridgeTests.swift" \
 -framework Security -o "$build_dir/decision-host-tests"
"$build_dir/decision-host-tests" "$apple_dir/NativeDecisionBridgeTests/fix-j02-public.json"
