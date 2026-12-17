#!/bin/sh
# platform: host-agnostic
# spec: packaging/curl.standalone-bundled
set -eu
. build/msc.sh
. build/output.sh
set -- "${1:-$CURL_OUT/dist}"/curl-*.pkg
[ "$#" = 1 ] && test -f "$1" || exit 1
pkg=$1
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-test.XXXXXX")
trap 'rm -rf "$d"' EXIT
sh "$SHIPYARD/pkg_read.sh" payload "$pkg" dev.mavergreen.curl "$d/root"
p=$d/root/usr/local/mavergreen/curl
for dep in openssl35 ca-certs; do test "$(readlink "$p/deps/$dep")" = "../../$dep"; done
test "$(readlink "$p/bin/mavergreen-curl")" = curl
test ! -e "$p/bin/curl-config"
tar xzf "${pkg%.pkg}-macos-x86_64.tar.gz" -C "$d"
for f in bin/curl lib/libcurl.dylib; do cmp "$p/$f" "$d/$(basename "$pkg" .pkg)/$f"; done
