#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-club-choices.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
"$compiler" -module-cache-path "$output_dir/modules" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
  "$apple_dir"/LocalGameEngine/*.swift "$apple_dir/LocalGameEngineTests/ClubChoiceTests.swift" -o "$output_dir/choice-tests"
"$output_dir/choice-tests" "${GAFFER_CHOICE_ORACLE:-$repo_dir/fixtures/local-choices007/club-choices-v1.json}" "$apple_dir/LocalGameEngine/Resources/countries-v1.json"
