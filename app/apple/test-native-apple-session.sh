#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR to the Xcode installation being tested}"
build_dir="$apple_dir/build-native-tests"
mkdir -p "$build_dir"
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -swift-version 5 -parse-as-library \
  -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
  -module-cache-path "$build_dir/modules" "$apple_dir"/NativeSession/*.swift "$apple_dir"/NativeAppleAuth/*.swift "$apple_dir"/NativeAppleSession/*.swift \
  "$apple_dir/NativeAppleSessionTests/AppleSessionTests.swift" -framework Security -o "$build_dir/apple-session-tests"
exec "$build_dir/apple-session-tests"
