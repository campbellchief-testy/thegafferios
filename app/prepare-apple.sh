#!/bin/sh
set -eu
app_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
npm --prefix "$app_dir/client" run build
mkdir -p "$app_dir/apple/Web"
# Replace only this generated bundle, never source or saved careers.
find "$app_dir/apple/Web" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
cp -R "$app_dir/client/dist/." "$app_dir/apple/Web/"
