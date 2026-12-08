#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR to the Xcode installation being tested}"
build_dir="$apple_dir/build-native-tests"
mkdir -p "$build_dir"
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -D DEBUG -D GAFFER_FIXTURE_TEST -swift-version 5 -parse-as-library \
  -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
  -module-cache-path "$build_dir/modules" "$apple_dir"/NativeSession/*.swift "$apple_dir"/NativeAppleAuth/*.swift \
  "$apple_dir"/NativeAppleSession/*.swift "$apple_dir"/NativeAppleFixture/*.swift \
  "$apple_dir"/NativeFirstFriendly/*.swift "$apple_dir"/NativeCommandAdmission/*.swift "$apple_dir"/NativeFirstFriendlyBridge/*.swift \
  "$apple_dir"/NativeJourneyContinuation/*.swift \
  "$apple_dir"/NativeClubDecisions/*.swift "$apple_dir"/NativeDecisionBridge/*.swift \
  "$apple_dir"/NativeWeeklyAccounts/*.swift "$apple_dir"/NativeWeeklyBridge/*.swift \
  "$apple_dir"/NativeOfferReview/*.swift "$apple_dir"/NativeOfferReviewBridge/*.swift \
  "$apple_dir"/NativeJournal/*.swift "$apple_dir"/NativeLoadFlow/*.swift "$apple_dir"/NativeLoadPort/*.swift "$apple_dir"/NativeCareerLoadBridge/*.swift \
  "$apple_dir/NativeAppleWireTests/SignedAppleWireProbe.swift" -framework Security -o "$build_dir/apple-wire-probe"
if [ "${1:-}" = "--compile-only" ]; then exit 0; fi
if [ "$#" -ne 0 ]; then echo 'Only --compile-only is accepted; use the private fixture parent to run.' >&2; exit 2; fi
exec "$build_dir/apple-wire-probe"
