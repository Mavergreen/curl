#!/bin/sh
# platform: host-agnostic
# spec: tests/source-test.sh
. "$(dirname "$0")/lib.sh"
. "$SHIPYARD/mavericks_fetch.sh"
archive=curl-$version.tar.xz
cache=${CURL_CACHE:-$ROOT/out/cache}
shipyard_fetch_verified "${CURL_SOURCE_BASE:-https://curl.se/download}/$archive" "$(cat "$ROOT/UPSTREAM_SHA256")" "$cache" "$archive" || exit 1
mkdir "$1"
tar xf "$cache/$archive" --strip-components 1 -C "$1"
