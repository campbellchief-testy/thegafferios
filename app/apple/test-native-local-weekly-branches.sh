#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-weekly-branches.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
"$compiler" -module-cache-path "$output_dir/modules" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
  "$apple_dir"/LocalGameEngine/*.swift "$apple_dir/LocalGameEngineTests/WeeklyEconomyBranchTests.swift" -o "$output_dir/weekly-branch-tests"
"$output_dir/weekly-branch-tests" "${GAFFER_WEEKLY_BRANCH_ORACLE:-$repo_dir/fixtures/local-economy006/weekly-branches-v1.json}"
