#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
: "${GAFFER_PROJECTION_ORACLE_SHA:?Set the reviewed actual capture SHA256; no fabricated/default positive fixture.}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-local-views.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 "$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/Projection/*.swift \
 "$apple_dir/LocalGameEngineTests/PublicProjectionTests.swift" -o "$output_dir/public-tests"
"$output_dir/public-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json" "$apple_dir/LocalGameEngine/Resources/countries-v1.json" \
 "${GAFFER_PROJECTION_ORACLE:-$repo_dir/fixtures/local-projection009/ui-projections-v1.json}" "$GAFFER_PROJECTION_ORACLE_SHA"
