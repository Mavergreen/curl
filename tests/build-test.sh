#!/bin/sh
# platform: host-agnostic
# spec: INGREDIENTS.md
set -eu
. build/output.sh
o=${1:-$CURL_OUT}
t=$o/tree
test -x "$t/bin/curl"
test -f "$t/include/curl/curl.h"
test -f "$t/lib/libcurl.dylib"
test ! -e "$t/lib/libcurl.a"
h=$o/obj/lib/curl_config.h
for flag in USE_OPENSSL CURL_CA_FALLBACK CURL_HAVE_ZLIB USE_IPV6; do
  grep "^#define $flag " "$h"
done
if grep -E '^#define (USE_APPLE_SECTRUST|CURL_CA_BUNDLE|CURL_CA_PATH|CURL_DISABLE_HTTP|USE_GNUTLS|USE_MBEDTLS) ' "$h"; then exit 1; fi
grep '^BUILD_SHARED_LIBS:BOOL=ON' "$o/obj/CMakeCache.txt"
test -s "$o/obj/lib/CMakeFiles/libcurl_shared.dir/link.txt"
if grep -E '/opt/(pkg|homebrew)|/usr/local/(lib|include)/' "$o/obj/lib/CMakeFiles/libcurl_shared.dir/link.txt"; then exit 1; fi
