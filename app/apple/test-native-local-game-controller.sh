#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-local-controller.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 "$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/{Compatibility,Spatial,FirstFriendly,Projection,LocalStore}/*.swift \
 "$apple_dir"/LocalController/*.swift "$apple_dir/LocalNextFriendly012/LocalNextFriendly.swift" "$apple_dir/LocalControllerTests/LocalGameControllerTests.swift" -o "$output_dir/controller-tests"
"$output_dir/controller-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json" "$apple_dir/LocalGameEngine/Resources/countries-v1.json" \
 "${GAFFER_CHOICE_ORACLE:-$repo_dir/fixtures/local-choices007/club-choices-v1.json}" "${GAFFER_AFTERMATH_ORACLE:-$repo_dir/fixtures/local-aftermath004/aftermath-weekly-v1.json}" "$repo_dir" "$@"
