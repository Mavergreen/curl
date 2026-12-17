#!/bin/sh
# platform: host-agnostic
# spec: INGREDIENTS.md
set -eu
. build/msc.sh
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-test.XXXXXX")
trap 'rm -rf "$d"' EXIT
mkdir "$d/curl-1"
echo verified > "$d/curl-1/file"
tar czf "$d/curl-1.tar.xz" -C "$d" curl-1
export CURL_SOURCE_BASE=file://$d CURL_CACHE=$d/cache
cp -R build "$d/"
cd "$d"
echo 1 >UPSTREAM_VERSION
(shasum -a 256 curl-1.tar.xz || sha256sum curl-1.tar.xz) | cut -d' ' -f1 >UPSTREAM_SHA256
sh build/fetch-source.sh good
grep verified good/file
echo bad >>cache/curl-1.tar.xz
if sh build/fetch-source.sh bad; then exit 1; fi
test ! -e bad/file
