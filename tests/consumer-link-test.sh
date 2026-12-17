#!/bin/sh
# platform: host-agnostic
# spec: docs/BUILD.md
set -eu
. build/msc.sh
. build/output.sh
t=$(cd "${1:-$CURL_OUT/tree}" && pwd -P)
flags=$(sh "$SHIPYARD/cc-env.sh" --sh --arch x86_64 components/clang22)
eval "$flags"
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-test.XXXXXX")
trap 'rm -rf "$d"' EXIT
d=$(cd "$d" && pwd -P)
mkdir -p "$d/app/bin" "$d/app/deps"
p=$d/app/deps/curl
cp -R "$t" "$p"
link() {
  "$CC" $CFLAGS tests/fixtures/consumer.c "$@" $LDFLAGS -Wl,-rpath,@executable_path/../deps/curl/lib -o "$d/app/bin/probe"
  "$OTOOL" -L "$d/app/bin/probe" | grep '@rpath/libcurl\.'
}
link -I"$p/include" -L"$p/lib" -lcurl
if command -v pkg-config >/dev/null; then
  pc=$(PKG_CONFIG_PATH= PKG_CONFIG_LIBDIR="$p/lib/pkgconfig" pkg-config --cflags --libs libcurl)
  link $pc
fi
if [ -n "${2:-}" ]; then cp "$d/app/bin/probe" "$2"; fi
[ "$(uname -s)" = Darwin ] || exit 0
mv "$d/app" "$d/moved app"
p="$d/moved app/deps/curl"
for var in $(env | sed -n 's/^\(DYLD_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$var"; done
images() {
  for image in "$p/lib/libcurl.4.8.0.dylib" "$p/deps/openssl35/lib/libssl.3.dylib" "$p/deps/openssl35/lib/libcrypto.3.dylib"; do
    grep -Fx "$image" "$1" || return 1
  done
}
"$d/moved app/bin/probe" 2>"$d/images"
grep -Fx "libcurl/$(cat UPSTREAM_VERSION)" "$d/images"
images "$d/images"
"$CC" $CFLAGS -I"$p/include" tests/fixtures/consumer.c $LDFLAGS "$SDKROOT/usr/lib/libcurl.dylib" -o "$d/system"
"$d/system" 2>"$d/system-images"
if images "$d/system-images"; then exit 1; fi
DYLD_PRINT_LIBRARIES=1 "$p/bin/curl" -q -V 2>"$d/cli-images"
for image in lib/libcurl.4.dylib deps/openssl35/lib/libssl.3.dylib deps/openssl35/lib/libcrypto.3.dylib; do
  grep -F "$p/" "$d/cli-images" | grep -F "/$image"
done
