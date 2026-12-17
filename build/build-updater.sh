#!/bin/sh
# platform: host-agnostic
# spec: tests/package-test.sh
. "$(dirname "$0")/lib.sh"
exec sh "$SHIPYARD/build_updater.sh" --product curl --display-name "Mavericks curl" \
  --confirm-title "Mavericks curl updated" --confirm-body "curl and libcurl have been updated." \
  --pubkey "$ROOT/updater/ed25519_key.pub" --version "$1" --clang22-pin "$ROOT/components/clang22" \
  --arch x86_64 --generic-icon --out-dir "$2"
