#!/bin/sh
# platform: macOS-only -- runs the Darwin CLI
# spec: docs/BUILD.md
set -eu
c=${1:-out/x86_64/product/tree}/bin/curl
v=$(cat UPSTREAM_VERSION)
ssl=$(cut -d- -f1 components/openssl35/version)
info=$("$c" -q -V)
echo "$info"
echo "$info" | grep -F "curl $v " | grep -F "libcurl/$v " | grep -F "OpenSSL/$ssl"
echo "$info" | grep '^Protocols: http https$'
echo "$info" | grep '^Features:.*IPv6' | grep libz
python3 tests/fixtures/transfers.py "$c"
