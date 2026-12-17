# platform: host-agnostic
# spec: INGREDIENTS.md
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/build/msc.sh"
version=$(cat "$ROOT/UPSTREAM_VERSION")
