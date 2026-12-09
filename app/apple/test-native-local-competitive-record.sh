#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
fixture="${GAFFER_COMPETITIVE_RECORD_ORACLE:-$apple_dir/LocalCompetitiveRecord013/competitive-record-oracle.json}"
[ -f "$fixture" ] || { echo 'Actual competitive-record oracle has not been captured.' >&2; exit 1; }
if [ "${1:-}" = "--injury-probe-only" ]; then
  [ "$#" -eq 2 ] && [ -f "$2" ] || { echo 'Focused mode requires the actual PHP probe JSON path.' >&2; exit 1; }
fi
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-competitive-record.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
"$compiler" -module-cache-path "$output_dir/modules" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
  "$apple_dir"/LocalGameEngine/*.swift \
  "$apple_dir/LocalCompetitiveRecord013/LocalCompetitiveRecord.swift" \
  "$apple_dir/LocalCompetitiveRecord013/LocalCompetitiveRecordSupport.swift" \
  "$apple_dir/LocalCompetitiveRecord013/CompetitiveRecordTests.swift" -o "$output_dir/competitive-record-tests"
"$output_dir/competitive-record-tests" "$fixture" "$@"
