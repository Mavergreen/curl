#!/bin/sh
# platform: host-agnostic
# spec: tests/build-test.sh
. "$(dirname "$0")/lib.sh"
o=$1
t=$o/tree
mkdir "$t"
mkdir -p "$t/bin" "$t/lib/pkgconfig" "$t/share/licenses/curl" "$t/deps"
DESTDIR="$o/stage" shipyard-cmake --install "$o/obj"
cp "$o/stage/usr/bin/curl" "$t/bin/"
ln -s curl "$t/bin/mavergreen-curl"
cp -R "$o/stage/usr/include" "$t/"
cp -RP "$o/stage/usr/lib"/libcurl*.dylib "$t/lib/"
cp "$o/src/COPYING" "$t/share/licenses/curl/"
for name in openssl35 ca-certs; do
  cp -R "$o/deps/$name" "$t/deps/"
  rm -f "$t/deps/$name/.mavergreen-tree-verified"
done
cat >"$t/lib/pkgconfig/libcurl.pc" <<PC
prefix=\${pcfiledir}/../..
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: libcurl
Description: HTTP transfer library for Mavericks
Version: $version
Libs: -L\${libdir} -lcurl
Cflags: -I\${includedir}
PC
# spec: INGREDIENTS.md -- standalone trust must not consult installed OpenSSL drop-ins
for config in "$t/deps/openssl35/etc/ssl/openssl.cnf" "$t/deps/openssl35/etc/ssl/openssl.cnf.dist"; do
  awk '
    /^# Mavergreen: this file is replaced/ {drop=1}
    !drop {print}
    $0 == ".include /usr/local/mavergreen/etc/openssl35/openssl.cnf.d" {drop=0}
    END {if (drop) exit 1}
  ' "$config" >"$config.new"
  mv "$config.new" "$config"
done
