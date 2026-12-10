#!/bin/bash
set -euo pipefail
here="$(cd "$(dirname "$0")"&&pwd)";repo="$(cd "$here/../../.."&&pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
swift="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc";sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
out="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-apple-identity079.XXXXXX")";echo "$out"
"$swift" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 "$repo/app/apple/LocalAppleIdentity079/LocalAppleIdentityAdmission.swift" "$here/AppleIdentityAdmissionTests.swift" -o "$out/admission"
"$out/admission"
