#!/bin/sh
# platform: host-agnostic
# spec: INGREDIENTS.md
set -eu
. build/msc.sh
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-test.XXXXXX")
trap 'rm -rf "$d"' EXIT
export MAVERGREEN_RELEASES=file://$d MAVERGREEN_TAR_CACHE=$d/cache
v=$(cat components/openssl35/version)
r=$d/Mavergreen/openssl-35/releases/download/$v
a=openssl35-$v-macos-universal.tar.gz
mkdir -p "$r/openssl35-$v"
echo ok >"$r/openssl35-$v/test"
echo missing >"$r/SHA256SUMS"
if sh build/fetch-deps.sh openssl35 "$d/bad"; then exit 1; fi
(cd "$r"; tar czf "$a" "openssl35-$v"; (shasum -a 256 "$a" || sha256sum "$a") > SHA256SUMS)
[ $? -eq 0 ] || exit 1
sh build/fetch-deps.sh openssl35 "$d/good"
grep ok "$d/good/test"
echo bad >> "$d/cache/openssl-35/$v/$a"
if sh build/fetch-deps.sh openssl35 "$d/bad"; then exit 1; fi
test ! -e "$d/bad/test"
