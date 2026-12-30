#!/bin/sh
# platform: host-agnostic
# spec: docs/BUILD.md
set -eu
. build/msc.sh
. build/output.sh
set -- "${1:-$CURL_OUT/dist}"/curl-*.pkg
[ "$#" = 1 ] && test -f "$1" || exit 1
pkg=$1
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-upgrade.XXXXXX")
trap 'rm -rf "$d"' EXIT
r=$d/root
m=$r/usr/local/mavergreen
id=dev.mavergreen.curl
STEVEDORE=$(sh "$SHIPYARD/fetch_stevedore.sh")
export STEVEDORE
readpkg() { sh "$SHIPYARD/pkg_read.sh" "$@"; }
readpkg expand "$pkg" "$d/x"
readpkg payload "$d/x" dev.mavergreen.base "$r"
scripts=
for file in "$d/x"/*/PackageInfo; do
if grep -q "identifier=.dev.mavergreen.base." "$file"; then sh "${file%/*}/Scripts/postinstall" "$pkg" "$r" "$r"; fi
  if grep -q "identifier=.$id[\"']" "$file"; then scripts=${file%/*}/Scripts; fi
done
test -f "$scripts/preinstall"
test -x "$r/usr/local/bin/mavergreen"
pre() { sh "$scripts/preinstall" "$pkg" "$r" "$r"; }
helper() { "$r/usr/local/bin/mavergreen" --root "$r" "$@"; }
if pre; then exit 1; fi
archive=${pkg%.pkg}-macos-x86_64.tar.gz
tar xzf "$archive" -C "$d"
prefix=$d/$(basename "$pkg" .pkg)
mkdir -p "$m/bin"
echo existing >"$m/bin/curl"
for name in ca-certs openssl35; do
  mv "$prefix/deps/$name" "$m/"
  printf '<plist version="1.0"><dict><key>product</key><string>%s</string><key>version</key><string>%s</string></dict></plist>\n' "$name" "0.0.0-mavericks.0" >"$m/$name/mavergreen.plist"
done
if pre; then exit 1; fi
for name in ca-certs openssl35; do
  pin=$(cat "components/$name/version")
  sed "s/0.0.0-mavericks.0/$pin/" "$m/$name/mavergreen.plist" >"$d/new"
  mv "$d/new" "$m/$name/mavergreen.plist"
done
flags=$(sh "$SHIPYARD/cc-env.sh" --sh components/clang22)
eval "$flags"
mkdir -p "$d/app/bin" "$d/app/deps"
ln -s "$m/curl" "$d/app/deps/curl"
for pass in install upgrade; do
  pre
  readpkg payload "$d/x" "$id" "$r"
  sh "$scripts/postinstall" "$pkg" "$r" "$r"
  test -L "$m/bin/mavergreen-curl"
  grep -qx existing "$m/bin/curl"
  if [ "$pass" = install ]; then
    "$CC" $CFLAGS -I"$m/curl/include" tests/fixtures/consumer.c $LDFLAGS -L"$m/curl/lib" -lcurl \
      -Wl,-rpath,@executable_path/../deps/curl/lib -o "$d/app/bin/probe"
  fi
  if [ "$(uname -s)" = Darwin ]; then
    "$m/curl/bin/curl" -q -V
    "$d/app/bin/probe" 2>"$d/images"
    sh tests/lib/check-images.sh "$m/curl" "$d/images"
    if [ "$pass" = upgrade ]; then
      CURL_PROBE="$d/app/bin/probe" sh tests/layout-test.sh "$m/curl"
    fi
  fi
done
mkdir "$m/client"
ln -s ../curl "$m/client/curl"
cat >"$m/client/mavergreen.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>product</key><string>client</string>
<key>requires</key><array><string>curl</string></array>
</dict></plist>
PLIST
if helper uninstall curl 2>"$d/refusal"; then exit 1; fi
grep -F "client links into curl" "$d/refusal"
test -x "$m/curl/bin/curl"
unlink "$m/client/curl"
if helper uninstall curl 2>"$d/refusal"; then exit 1; fi
grep -F "client requires curl" "$d/refusal"
test -x "$m/curl/bin/curl"
helper uninstall client
helper uninstall curl
test ! -L "$m/bin/mavergreen-curl"
test ! -e "$m/curl"
grep -qx existing "$m/bin/curl"
