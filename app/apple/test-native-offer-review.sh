#!/bin/sh
set -eu
apple_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${DEVELOPER_DIR:?Set DEVELOPER_DIR}"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/gaffer-offer-review.XXXXXX")
trap 'rm -rf "$build_dir"' EXIT
"$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" -D DEBUG -swift-version 5 -parse-as-library \
 -sdk "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" -target arm64-apple-macosx14.0 \
 -module-cache-path "$build_dir/modules" "$apple_dir"/NativeJournal/*.swift "$apple_dir"/NativeFirstFriendly/*.swift \
 "$apple_dir"/NativeWeeklyAccounts/*.swift "$apple_dir"/NativeOfferReview/*.swift "$apple_dir"/NativeOfferReviewTests/*.swift \
 -framework Security -o "$build_dir/offer-tests"
"$build_dir/offer-tests" "$apple_dir"
