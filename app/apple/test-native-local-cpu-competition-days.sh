#!/bin/bash
set -euo pipefail
mode="${1:-}"
[[ $# -le 1 && ( -z "$mode" || "$mode" == "--focused-retry" ) ]] || { echo "Only fixed --focused-retry is supported" >&2; exit 2; }
apple="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
fixture="${GAFFER_CPU_ORACLE:-$apple/LocalCPUCompetition020/cpu-competition-days-oracle.json}"
[[ -f "$fixture" ]] || { echo 'Actual CPU oracle absent; source capture requires serial grant.' >&2; exit 2; }
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-cpucompetition020.XXXXXX")"
trap 'rm -rf "$output"' EXIT
python3 "$apple/LocalCPUCompetition020/cpu-competition-frames.py" --extract "$fixture" "$output" --expected-sha256 df127eacc082736be50036cfce2553b690ab3955d88c9416cfca732fb0bb8e8b
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -module-cache-path "$output/modules" -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 "$apple"/LocalGameEngine/*.swift "$apple"/LocalGameEngine/Compatibility/*.swift \
 "$apple/LocalCompetitiveRecord013/LocalCompetitiveRecord.swift" "$apple/LocalCompetitiveRecord013/LocalCompetitiveRecordSupport.swift" \
 "$apple/LocalDomesticCup014/LocalDomesticCupRuntime.swift" "$apple/LocalDomesticCup014/LocalDomesticCupSupport.swift" \
 "$apple/LocalCPUCompetition020/LocalCPUCompetitionDays.swift" "$apple/LocalCPUCompetition020/CPUCompetitionDayTests.swift" -o "$output/cpu-tests"
if [[ "$mode" == "--focused-retry" ]]; then
 "$output/cpu-tests" "$output" --focused-retry
else
 "$output/cpu-tests" "$output"
fi
