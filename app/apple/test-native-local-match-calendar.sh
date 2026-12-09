#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-match-calendar024.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
mkdir -p "$output_dir/module-cache"
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$output_dir/module-cache" \
 "$apple_dir/LocalGameEngine/LocalJSONValue.swift" "$apple_dir/LocalGameEngine/LocalPHPNumber.swift" \
 "$apple_dir/LocalGameEngine/LocalWorldState.swift" "$apple_dir/LocalGameEngine/SeededRandom.swift" \
 "$apple_dir/LocalDomesticCup014/LocalDomesticCupRuntime.swift" "$apple_dir/LocalDomesticCup014/LocalDomesticCupSupport.swift" \
 "$apple_dir/LocalMatchCalendar024/LocalMatchCalendar.swift" "$apple_dir/LocalMatchCalendar024/MatchCalendarTests.swift" -o "$output_dir/calendar-tests"
"$output_dir/calendar-tests"
