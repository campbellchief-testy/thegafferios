#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
compiler="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output_dir="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-next-friendly.XXXXXX")"
trap 'rm -rf "$output_dir"' EXIT
[[ "$#" == 0 || ( "$#" == 1 && "${1:-}" == --focused ) ]] || exit 2
oracle="${GAFFER_NEXT_FRIENDLY_ORACLE:-$apple_dir/LocalNextFriendly012/next-friendly-oracle.json}"
# Split actual capture per career only to bound test-process lifetime; preserve every expected value.
python3 - "$oracle" "$output_dir" <<'PY'
import pathlib,sys,json,hashlib
raw=pathlib.Path(sys.argv[1]).read_bytes();sha=hashlib.sha256(raw).hexdigest()
assert sha=='a3ff5f6b1a94eafde85ad182c5cc19947cb2b1f624e4db752cc95de6ee8067f1'
d=json.loads(raw);assert d['schema_version']==1 and len(d['cases'])==2
for i,c in enumerate(d['cases']):
 assert len(c['rounds'])==4
 pathlib.Path(sys.argv[2],str(i)+'.json').write_text(json.dumps({'source_fixture_sha256':sha,'case':c},ensure_ascii=False,separators=(',',':')))
PY
"$compiler" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 \
 "$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/Compatibility/*.swift "$apple_dir"/LocalGameEngine/Spatial/*.swift "$apple_dir"/LocalGameEngine/FirstFriendly/*.swift \
 "$apple_dir/LocalNextFriendly012/LocalNextFriendly.swift" "$apple_dir/LocalNextFriendly012/NextFriendlyTests.swift" -o "$output_dir/next-friendly-tests"
for c in 0 1; do
 "$output_dir/next-friendly-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json" "$apple_dir/LocalGameEngine/Resources/countries-v1.json" "$output_dir/$c.json" "$@"
done
