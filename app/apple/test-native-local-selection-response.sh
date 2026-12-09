#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-selection-response025.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
mkdir -p "$output_dir/module-cache"
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$output_dir/module-cache" "$apple_dir"/LocalGameEngine/*.swift \
 "$apple_dir"/LocalGameEngine/Compatibility/*.swift \
 "$apple_dir/LocalSelectionResponse025/LocalSelectionConfidenceResponse.swift" \
 "$apple_dir/LocalSelectionResponse025/SelectionConfidenceResponseTests.swift" -o "$output_dir/response-tests"
"$output_dir/response-tests"
