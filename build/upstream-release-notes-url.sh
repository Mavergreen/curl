#!/bin/sh
# platform: host-agnostic
# spec: Shipyard scripts/upstream-notes.sh
set -eu
printf 'https://curl.se/ch/%s.html\n' "$(echo "$1" | tr . _)"
