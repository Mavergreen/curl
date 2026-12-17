#!/bin/sh
# platform: host-agnostic
# spec: packaging/curl.standalone-bundled
set -eu
. build/msc.sh
. build/output.sh
set -- "${1:-$CURL_OUT/dist}"/curl-*-macos-x86_64.tar.gz
[ "$#" = 1 ] && test -f "$1" || exit 1
flags=$(sh "$SHIPYARD/cc-env.sh" --sh components/clang22)
eval "$flags"
sh "$SHIPYARD/check-standalone-archive.sh" --repo . --bundled-list packaging/curl.standalone-bundled "$1"
tar tzf "$1" | grep '/deps/ca-certs/var/trust/system/current$'
