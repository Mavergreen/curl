#!/bin/sh
# platform: macOS-only -- canonical image paths from dyld in consumer.c
# spec: docs/BUILD.md
set -eu
lib=$(cd "$1/lib" && pwd -P)
tls=$(cd "$1/deps/openssl35/lib" && pwd -P)
for path in "$lib/libcurl.4.8.0.dylib" "$tls/libssl.3.dylib" "$tls/libcrypto.3.dylib"; do
  grep -Fx "$path" "$2"
done
