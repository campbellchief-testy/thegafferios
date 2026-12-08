#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-local-friendly.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 "$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/Compatibility/*.swift "$apple_dir"/LocalGameEngine/Spatial/*.swift "$apple_dir"/LocalGameEngine/FirstFriendly/*.swift \
 "$apple_dir/LocalGameEngineTests/FirstFriendlyTests.swift" -o "$output_dir/friendly-tests"
"$output_dir/friendly-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json" "$apple_dir/LocalGameEngine/Resources/countries-v1.json" \
 "${GAFFER_AFTERMATH_ORACLE:-$repo_dir/fixtures/local-aftermath004/aftermath-weekly-v1.json}" "${GAFFER_MATCH_ORACLE:-$repo_dir/fixtures/local-match003/match-kernel-v1.json}" "$@"
