#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR to the Xcode installation being tested}"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
build_dir="$apple_dir/build-native-tests"
mkdir -p "$build_dir"
"$compiler" -D DEBUG -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
  -module-cache-path "$build_dir/modules" "$apple_dir"/NativeSession/*.swift "$apple_dir"/NativeAppleAuth/*.swift \
  "$apple_dir/NativeSessionTests/CoreTests.swift" -framework Security -o "$build_dir/session-core-tests"
"$build_dir/session-core-tests"
