#!/bin/sh
# platform: host-agnostic
# spec: docs/BUILD.md
set -eu
. build/msc.sh
. build/output.sh
t=${1:-$CURL_OUT/tree}
flags=$(sh "$SHIPYARD/cc-env.sh" --sh --arch x86_64 components/clang22)
eval "$flags"
lib=$t/lib/libcurl.4.dylib
test -f "$lib"
test "$(readlink "$lib")" = libcurl.4.8.0.dylib
test "$(readlink "$t/lib/libcurl.dylib")" = libcurl.4.dylib
test ! -L "$t/lib/libcurl.4.8.0.dylib"
"$OTOOL" -L "$lib" | grep -F '@rpath/libcurl.4.dylib (compatibility version 4.0.0, current version 4.8.0)'
test "$("$OTOOL" -D "$lib" | tail -1)" = '@rpath/libcurl.4.dylib'
"$OTOOL" -L "$t/bin/curl" | grep '@rpath/libcurl.4.dylib'
for name in ssl crypto; do "$OTOOL" -L "$lib" | grep "@rpath/lib$name.3.dylib"; done
rpaths() { "$OTOOL" -l "$1" | awk '/cmd LC_RPATH/{getline;getline;print $2}'; }
test "$(rpaths "$lib")" = '@loader_path/../deps/openssl35/lib'
test "$(rpaths "$t/bin/curl")" = '@executable_path/../lib'
set -- "$t/bin/curl" "$lib" "$t/deps/openssl35/lib/libssl.3.dylib" "$t/deps/openssl35/lib/libcrypto.3.dylib"
for f do
  case $f in
    */libssl.3.dylib|*/libcrypto.3.dylib) test -z "$(rpaths "$f")";;
  esac
  loads=$("$OTOOL" -L "$f")
  echo "$loads" | sed 1d | awk -v file="$f" '
    $1 == "/usr/lib/libSystem.B.dylib" {next}
    file ~ /libcurl[.]4[.]dylib$/ && ($1 == "/usr/lib/libz.1.dylib" ||
      $1 == "/System/Library/Frameworks/SystemConfiguration.framework/Versions/A/SystemConfiguration" ||
      $1 == "/System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices") {next}
    file ~ /(bin\/curl|libcurl[.]4[.]dylib)$/ && ($1 == "@rpath/libcurl.4.dylib" ||
      $1 == "/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation") {next}
    file ~ /lib(curl[.]4|ssl[.]3)[.]dylib$/ && $1 == "@rpath/libssl.3.dylib" {next}
    file ~ /[.]dylib$/ && $1 == "@rpath/libcrypto.3.dylib" {next}
    {print "unexpected load:", file, $1;exit 1}'
done
MAVERICKS_ALLOW_ARCHS=x86_64 sh "$SHIPYARD/assert_binary_compatible.sh" "$@"
