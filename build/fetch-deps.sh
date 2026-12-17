#!/bin/sh
# platform: host-agnostic
# spec: tests/pins-test.sh
. "$(dirname "$0")/lib.sh"
case $1 in openssl35|ca-certs) ;; *) exit 2;; esac
pin=$ROOT/components/$1/version
[ -s "$pin" ] || { echo "Missing standalone release pin for $1" >&2; exit 1; }
exec sh "$SHIPYARD/fetch_product_tar.sh" --platform macos-universal --thin x86_64 "$1" "$(cat "$pin")" "$2"
