#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-season-movement026.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
mkdir -p "$output_dir/module-cache"
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$output_dir/module-cache" "$apple_dir"/LocalGameEngine/*.swift \
 "$apple_dir/LocalSeasonMovement026/LocalSeasonMovement.swift" \
 "$apple_dir/LocalSeasonMovement026/SeasonMovementTests.swift" -o "$output_dir/movement-tests"
"$output_dir/movement-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json"
