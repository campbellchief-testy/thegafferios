#!/bin/bash
set -euo pipefail
apple="$(cd "$(dirname "$0")" && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
fixture="${GAFFER_DEVELOPMENT_ORACLE:-$apple/LocalDevelopmentPlans018/player-development-plans-oracle.json}"
[[ -f "$fixture" ]] || { echo 'Actual development oracle absent; capture requires explicit grant.' >&2; exit 2; }
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-development018.XXXXXX")"
trap 'rm -rf "$output"' EXIT
# Measured actual fixture gate is deliberately independent of PHP helper/producer metadata.
python3 "$apple/LocalDevelopmentPlans018/development-plan-frames.py" --extract "$fixture" "$output" --expected-sha256 4e236d316a443b0c383aad9a932d4d43760615991627dc1abcd211d2c54aec31
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -module-cache-path "$output/modules" -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 "$apple/LocalGameEngine/LocalJSONValue.swift" "$apple/LocalGameEngine/LocalWorldState.swift" \
 "$apple/LocalGameEngine/LocalPHPNumber.swift" "$apple/LocalGameEngine/SeededRandom.swift" \
 "$apple/LocalGameEngine/LocalWorldPlayers.swift" \
 "$apple/LocalDevelopmentPlans018/LocalPlayerDevelopmentPlans.swift" \
 "$apple/LocalDevelopmentPlans018/PlayerDevelopmentPlanTests.swift" -o "$output/development-tests"
"$output/development-tests" "$output"
