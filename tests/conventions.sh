#!/bin/sh
# platform: host-agnostic
# spec: INGREDIENTS.md
set -eu
. build/msc.sh
exec sh "$SHIPYARD/check-family-conventions.sh"
